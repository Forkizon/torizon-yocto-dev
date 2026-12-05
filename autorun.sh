#!/bin/bash
# autorun.sh — spin up the Torizon dev container from plain `docker`, no VS Code.
# Mirrors the mounts, env and flags defined in .devcontainer/devcontainer.json.
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- prerequisite checks ----------------------------------------------------------
command -v docker >/dev/null 2>&1 || {
    echo "docker CLI not found on PATH. Install docker and try again." >&2
    exit 1
}
echo "docker CLI found."

docker compose version >/dev/null 2>&1 || {
    echo "docker compose plugin not found. Install docker-compose-plugin and try again." >&2
    exit 1
}
echo "docker compose plugin found."

docker info >/dev/null 2>&1 || {
    echo "docker daemon not reachable. Start dockerd (or have sudo rights) and try again." >&2
    exit 1
}
echo "docker daemon reachable."

# --- host layout ---------------------------------------------------------------
# Same as `initializeCommand` / `onCreateCommand` in devcontainer.json.
mkdir -p "$SCRIPT_DIR/../workdir"

if [ -d "$SCRIPT_DIR/../manifest/.git" ]; then
    echo "manifest/ already present, skipping clone."
else
    git clone -b wrynose-8.x.y https://github.com/Forkizon/manifest.git "$SCRIPT_DIR/../manifest"
fi

# --- build args ---------------------------------------------------------------
USER_UID=$(id -u)
USER_GID=$(id -g)
DOCKER_GID=$(stat -c %g /var/run/docker.sock)

echo "Building torizon-yocto-dev image (uid=$USER_UID, gid=$USER_GID, docker gid=$DOCKER_GID)..."
docker build \
    --file "$SCRIPT_DIR/.devcontainer/Dockerfile" \
    --build-arg USER_UID="$USER_UID" \
    --build-arg USER_GID="$USER_GID" \
    --build-arg DOCKER_GID="$DOCKER_GID" \
    -t torizon-yocto-dev "$SCRIPT_DIR"

# --- run ---------------------------------------------------------------
echo "Starting container 'torizon-dev' interactively..."
docker run -it --name torizon-dev \
    --network=host --privileged \
    -v "$SCRIPT_DIR/../workdir":/workdir \
    -v "$SCRIPT_DIR/..":/torizon \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v /dev:/dev \
    -e EULA=1 \
    -e ACCEPT_FSL_EULA=1 \
    -e MACHINE=raspberrypi4-64 \
    -e DISTRO=torizon \
    -e IMAGE=torizon-core-common-docker-dev \
    -w /torizon/torizon-yocto-dev \
    torizon-yocto-dev
