#!/usr/bin/env bash
#
# Spin up the same container that .devcontainer/devcontainer.json describes,
# without VS Code, and drop into its shell.
#
# Usage:
#   .vscode/devcontainer.sh            # build (if needed), start (if needed), open a shell
#   .vscode/devcontainer.sh -- <cmd>   # run <cmd> inside the container instead of a shell
#   .vscode/devcontainer.sh --rebuild  # force rebuild the image and recreate the container
#   .vscode/devcontainer.sh --stop     # stop and remove the container
#
# The container is kept running in the background, so calling this script
# again (from any terminal) attaches a new shell to the same container.
#
# Keep this in sync with .devcontainer/devcontainer.json (env, mounts, runArgs).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORKSPACE_NAME="$(basename "${WORKSPACE}")"
PARENT="$(cd "${WORKSPACE}/.." && pwd)"
DEVCONTAINER_DIR="${WORKSPACE}/.devcontainer"

IMAGE_NAME="${IMAGE_NAME:-crops-devcontainer:${WORKSPACE_NAME}}"
CONTAINER_NAME="${CONTAINER_NAME:-crops-devcontainer-${WORKSPACE_NAME}}"
CONTAINER_USER="usersetup"
CONTAINER_WORKDIR="/workspaces/${WORKSPACE_NAME}"
CONTAINER_SHELL="${CONTAINER_SHELL:-/usr/local/bin/xonsh}"

# same as "containerEnv" in devcontainer.json (overridable from the host env)
MACHINE="${MACHINE:-raspberrypi4-64}"
DISTRO="${DISTRO:-torizon}"
IMAGE="${IMAGE:-torizon-core-common-docker-dev}"
TORIZON_TARGET="${TORIZON_TARGET:-tdx-wry}"

REBUILD=0
STOP=0
CMD=()

while [ $# -gt 0 ]; do
    case "$1" in
        --rebuild) REBUILD=1 ;;
        --stop)    STOP=1 ;;
        --)        shift; CMD=("$@"); break ;;
        -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
    shift
done

container_exists()  { docker container inspect "${CONTAINER_NAME}" >/dev/null 2>&1; }
container_running() { [ "$(docker container inspect -f '{{.State.Running}}' "${CONTAINER_NAME}" 2>/dev/null)" = "true" ]; }

if [ "${STOP}" = 1 ] || [ "${REBUILD}" = 1 ]; then
    if container_exists; then
        echo ">> Removing container ${CONTAINER_NAME}"
        docker rm -f "${CONTAINER_NAME}" >/dev/null
    fi
    [ "${STOP}" = 1 ] && exit 0
fi

# initializeCommand
mkdir -p "${PARENT}/workdir"

# build the image (match the host user/docker group so bind mounts and the
# docker socket keep working, like the devcontainer UID update does)
if [ "${REBUILD}" = 1 ] || ! docker image inspect "${IMAGE_NAME}" >/dev/null 2>&1; then
    DOCKER_GID="$(stat -c '%g' /var/run/docker.sock 2>/dev/null || echo 996)"
    echo ">> Building image ${IMAGE_NAME}"
    docker build \
        --build-arg BUILDKIT_INLINE_CACHE=0 \
        --build-arg USER_UID="$(id -u)" \
        --build-arg USER_GID="$(id -g)" \
        --build-arg DOCKER_GID="${DOCKER_GID}" \
        -t "${IMAGE_NAME}" \
        -f "${DEVCONTAINER_DIR}/Dockerfile" \
        "${DEVCONTAINER_DIR}"
fi

# start the container (kept alive in the background)
if ! container_running; then
    if container_exists; then
        echo ">> Starting container ${CONTAINER_NAME}"
        docker start "${CONTAINER_NAME}" >/dev/null
    else
        echo ">> Creating container ${CONTAINER_NAME}"
        # Like VS Code (overrideCommand), bypass the crops image entrypoint:
        # it uses setpriv --init-groups, which needs root, and we run as
        # usersetup. --init reaps zombies and handles signals for PID 1.
        docker run -d \
            --name "${CONTAINER_NAME}" \
            --init \
            --entrypoint sleep \
            --hostname "${WORKSPACE_NAME}" \
            --network=host \
            --privileged \
            --user "${CONTAINER_USER}" \
            -e EULA=1 \
            -e ACCEPT_FSL_EULA=1 \
            -e MACHINE="${MACHINE}" \
            -e DISTRO="${DISTRO}" \
            -e IMAGE="${IMAGE}" \
            -e TORIZON_TARGET="${TORIZON_TARGET}" \
            -v "${WORKSPACE}:${CONTAINER_WORKDIR}" \
            -v "${PARENT}/workdir:/workdir" \
            -v "${PARENT}:/torizon" \
            -v /var/run/docker.sock:/var/run/docker.sock \
            -v /dev:/dev \
            -w "${CONTAINER_WORKDIR}" \
            "${IMAGE_NAME}" \
            infinity >/dev/null

        # onCreateCommand
        docker exec -u "${CONTAINER_USER}" "${CONTAINER_NAME}" bash -c \
            '[ -d /torizon/manifest/.git ] || git clone -b wrynose-8.x.y https://github.com/Forkizon/manifest.git /torizon/manifest'

        # postCreateCommand: first sync of the default target
        docker exec -it -u "${CONTAINER_USER}" "${CONTAINER_NAME}" bash -c \
            '[ -d /workdir/.repo ] || /torizon/torizon-yocto-dev/init.xsh "$TORIZON_TARGET"'
    fi
fi

if ! container_running; then
    echo ">> Container ${CONTAINER_NAME} is not running. Last logs:" >&2
    docker logs --tail 20 "${CONTAINER_NAME}" >&2 || true
    echo ">> Try: $0 --rebuild" >&2
    exit 1
fi

TTY_FLAGS=(-i)
[ -t 0 ] && [ -t 1 ] && TTY_FLAGS=(-it)

if [ "${#CMD[@]}" -gt 0 ]; then
    exec docker exec "${TTY_FLAGS[@]}" -u "${CONTAINER_USER}" -w "${CONTAINER_WORKDIR}" \
        "${CONTAINER_NAME}" "${CMD[@]}"
fi

exec docker exec "${TTY_FLAGS[@]}" -u "${CONTAINER_USER}" -w "${CONTAINER_WORKDIR}" \
    "${CONTAINER_NAME}" "${CONTAINER_SHELL}" -l
