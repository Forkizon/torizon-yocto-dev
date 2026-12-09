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
# ../ workdir and ../ manifest live next to this repo; parent dir may be
# root-owned, so use sudo to create them and chown back to current UID/GID so
# the container (usersetup) can write.
sudo mkdir -p "$SCRIPT_DIR/../workdir" || {
    echo "Cannot create ../ workdir without sudo. Rerun ./autorun.sh with sudo." >&2
    exit 1
}
sudo chown "$(id -u):$(id -g)" "$SCRIPT_DIR/../workdir"

if [ -d "$SCRIPT_DIR/../manifest/.git" ]; then
    echo "manifest/ already present, skipping clone."
else
    sudo mkdir -p "$SCRIPT_DIR/../manifest"
    sudo git clone -b wrynose-8.x.y https://github.com/Forkizon/manifest.git "$SCRIPT_DIR/../manifest" || {
        echo "git clone failed; create ../ manifest manually." >&2
        exit 1
    }
    sudo chown -R "$(id -u):$(id -g)" "$SCRIPT_DIR/../manifest"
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
CONTAINER_NAME=torizon-dev
CONTAINER_SHELL=/usr/local/bin/kochlos
CONTAINER_WORKDIR=/torizon/torizon-yocto-dev

# Reuse an existing container instead of failing on the name conflict.
if docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    # Containers created before the entrypoint override still carry the crops
    # entrypoint (setpriv --init-groups) and cannot start as usersetup.
    if [ "$(docker container inspect -f '{{json .Config.Entrypoint}}' "$CONTAINER_NAME")" != "null" ]; then
        echo "WARNING: container '$CONTAINER_NAME' exists but was created with the crops image" >&2
        echo "entrypoint, which fails with 'setpriv: initgroups failed'. It cannot be reused." >&2
        echo "Remove it and rerun this script:  docker rm $CONTAINER_NAME" >&2
        exit 1
    fi

    if [ "$(docker container inspect -f '{{.State.Running}}' "$CONTAINER_NAME")" = "true" ]; then
        echo "WARNING: container '$CONTAINER_NAME' is already running; opening a new shell in it."
        exec docker exec -it -w "$CONTAINER_WORKDIR" "$CONTAINER_NAME" "$CONTAINER_SHELL" --login
    fi

    echo "WARNING: container '$CONTAINER_NAME' already exists (stopped); starting and attaching to it."
    echo "Note: it keeps the settings it was created with; 'docker rm $CONTAINER_NAME' to recreate."
    exec docker start -ai "$CONTAINER_NAME"
fi

echo "Starting container '$CONTAINER_NAME' interactively..."
# Bypass the crops image entrypoint (like devcontainer.sh / VS Code overrideCommand):
# it runs `setpriv --init-groups`, which needs root, but the image runs as
# usersetup (already matching the host UID/GID). --init handles PID 1 duties.
docker run -it --name "$CONTAINER_NAME" \
    --init \
    --entrypoint "" \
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
    -e TORIZON_TARGET="${TORIZON_TARGET:-tdx-wry}" \
    -w "$CONTAINER_WORKDIR" \
    torizon-yocto-dev /bin/bash -c \
    '[ -d /workdir/.repo ] || /torizon/torizon-yocto-dev/init.xsh "$TORIZON_TARGET"; exec '"$CONTAINER_SHELL"' --login'
