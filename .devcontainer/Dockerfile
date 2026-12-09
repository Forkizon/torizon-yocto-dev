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
    ripgrep \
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
    ln -s /root/.local/bin/xonsh /usr/local/bin/xonsh && \
    # register it as a valid login shell
    echo /usr/local/bin/xonsh >> /etc/shells

# install kochlos (AI shell harness) and use xonsh as the shell it drives
# https://github.com/gaiaBuildSystem/kochlos-release
# TARGETARCH (amd64, arm64, riscv64) matches the release asset names
# ADD (not RUN curl): BuildKit checks the URL on every build, so a new release
# invalidates the cache; a RUN line that never changes would stay cached forever
ARG TARGETARCH
ADD --chmod=755 https://github.com/gaiaBuildSystem/kochlos-release/releases/latest/download/kochlos.${TARGETARCH:-amd64} /usr/local/bin/kochlos
RUN /usr/local/bin/kochlos --version && \
    echo /usr/local/bin/kochlos >> /etc/shells

ENV KOCHLOS_SHELL=/usr/local/bin/xonsh
# run the commands the AI proposes without asking (toggle in the shell with :auto on|off)
ENV KOCHLOS_AUTO_RUN=1

# install local-search-mcp (read-only code search MCP server over the local repos)
# https://github.com/gaiaBuildSystem/local-search-mcp
# plus the wrapper that indexes the repo sync projects of /workdir and the git
# repos of /torizon
ADD --chmod=755 https://github.com/gaiaBuildSystem/local-search-mcp/releases/latest/download/local-search-mcp-linux-${TARGETARCH:-amd64} /usr/local/bin/local-search-mcp
RUN /usr/local/bin/local-search-mcp -version
COPY --chmod=755 .devcontainer/local-search-mcp-repo /usr/local/bin/local-search-mcp-repo
# register it as a system MCP server of kochlos, for every user
# (create the folder first: COPY --chmod would give it the file's 644 mode,
# which leaves it unreadable for the users)
RUN install -d -m 755 /usr/share/kochlos
COPY --chmod=644 .devcontainer/kochlos-mcp.json /usr/share/kochlos/mcp.json
# system skills of kochlos, for every user (<name>/SKILL.md in this folder)
# (no COPY --chmod: it would give the folders the files' mode; fix modes after)
COPY .devcontainer/kochlos-skills/torizon-yocto/SKILL.md /usr/share/kochlos/skills/torizon-yocto/SKILL.md
RUN chmod -R u=rwX,go=rX /usr/share/kochlos/skills

# the wrynose crops image no longer ships a "usersetup" user, so create it here
# USER_UID/USER_GID should match the host user that owns the workspace
# DOCKER_GID should match the group of the host /var/run/docker.sock
ARG USER_UID=1000
ARG USER_GID=1000
ARG DOCKER_GID=996
RUN groupadd --non-unique --gid ${USER_GID} usersetup && \
    useradd --non-unique --uid ${USER_UID} --gid ${USER_GID} -m -s /usr/local/bin/kochlos usersetup

# this works on debian
RUN groupadd -f docker && groupmod --non-unique --gid ${DOCKER_GID} docker && usermod -aG docker usersetup

COPY .devcontainer/profile.sh /usr/bin/bitbakes.sh
COPY .devcontainer/profile.sh /usr/bin/startup-tdx.sh

## ⚠️⚠️ WARNING: This is a security risk ⚠️⚠️
## This is only for development purposes and should never be used in production!
RUN echo "usersetup ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

USER usersetup

# configure a dummy git user
RUN git config --global user.email "build@gaia" && \
    git config --global user.name "Torizon" && \
    git config --global color.ui true

# kochlos settings (~/.config/kochlos/config, read as the user, mode 0600)
# create the folders as the user first: COPY would create them owned by root
RUN install -d -m 700 /home/usersetup/.config/kochlos
COPY --chown=usersetup:usersetup --chmod=600 .devcontainer/custom-config /home/usersetup/.config/kochlos/config

CMD ["/usr/local/bin/kochlos", "--login"]
