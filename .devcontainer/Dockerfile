FROM torizon/crops:wrynose-8.x.y

USER root

ENV DEBIAN_FRONTEND=noninteractive

# Install prerequisites for adding repositories
RUN apt-get -q -y update && \
    apt-get -q -y install \
    ca-certificates \
    curl \
    gnupg \
    lsb-release && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Add Docker's official GPG key and repository
RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
    chmod a+r /etc/apt/keyrings/docker.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install all packages
RUN apt-get -q -y update && \
    apt-get -q -y install \
    htop \
    universal-ctags \
    sudo \
    sshpass \
    netcat-traditional \
    telnet \
    gcc-aarch64-linux-gnu \
    gdb-multiarch \
    libssl-dev \
    bc \
    bmap-tools \
    docker-ce \
    docker-ce-cli \
    containerd.io \
    docker-compose-plugin \
    zip \
    p7zip-full \
    libgtk-3-dev \
    python3-gi \
    python3 \
    python3-pip \
    python3-build \
    python3-setuptools \
    pipx \
    twine && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# install xonsh
RUN pipx install xonsh && \
    pipx inject xonsh distro && \
    pipx inject xonsh shtab && \
    pipx inject xonsh pyyaml && \
    pipx inject xonsh psutil && \
    pipx inject xonsh GitPython && \
    pipx inject xonsh xontrib-powerline2 && \
    pipx inject xonsh python-lsp-server && \
    pipx inject xonsh pylsp-rope && \
    pipx inject xonsh torizon-templates-utils && \
    pipx inject xonsh questionary && \
    # set permissions for all
    chmod -R 777 /root && \
    # set it for all users
    ln -s /root/.local/bin/xonsh /usr/local/bin/xonsh

# the wrynose crops image no longer ships a "usersetup" user, so create it here
# USER_UID/USER_GID should match the host user that owns the workspace
# DOCKER_GID should match the group of the host /var/run/docker.sock
ARG USER_UID=1000
ARG USER_GID=1000
ARG DOCKER_GID=996
RUN groupadd --non-unique --gid ${USER_GID} usersetup && \
    useradd --non-unique --uid ${USER_UID} --gid ${USER_GID} -m -s /bin/bash usersetup

# this works on debian
RUN groupadd -f docker && groupmod --non-unique --gid ${DOCKER_GID} docker && usermod -aG docker usersetup

COPY .devcontainer/profile.sh /usr/bin/bitbakes.sh
COPY .devcontainer/profile.sh /usr/bin/startup-tdx.sh

## ⚠️⚠️ WARNING: This is a security risk ⚠️⚠️
## This is only for development purposes and should never be used in production!
RUN echo "usersetup ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# set the default shell to xonsh
RUN usermod -s /usr/local/bin/xonsh usersetup

USER usersetup

# configure a dummy git user
RUN git config --global user.email "build@gaia" && \
    git config --global user.name "Torizon" && \
    git config --global color.ui true

CMD ["/bin/bash"]
