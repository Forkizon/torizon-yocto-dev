# torizon-yocto-dev

A ready-to-use VS Code **dev container** for building and hacking on
**Torizon OS** with Yocto/OpenEmbedded.

## Goal

Building Torizon OS from source needs a specific host distro, a long list of
packages, the `repo` tool, the right manifest, and a lot of disk space. Each
developer used to set all of that up by hand. This repo puts the whole setup
into one container, so that:

- every developer builds in the **same environment**, the official
  `torizon/crops` Yocto build image plus the usual dev tools;
- the **manifest** is checked out next to this repo and opened in the same
  VS Code workspace, so you can edit it and test it right away;
- the **build output** (`/workdir`) lives on the host, outside the container,
  so rebuilding or deleting the container doesn't lose downloads, sstate or
  build directories;
- multiple vendor/BSP setups (Toradex, TI, Synaptics, x86…) can be **initialized
  and built** with the same two `xonsh` scripts.

It is a **development** environment. It is not meant for production or CI. It
runs privileged, with host networking, with the host Docker socket and `/dev`
mounted, and with passwordless `sudo`.

## How it is laid out

The container mounts the **parent directory** of this repo at `/torizon`, so
the expected host layout is:

```
<parent>/
├── torizon-yocto-dev/   # this repo        -> /torizon/torizon-yocto-dev
├── manifest/            # repo manifests   -> /torizon/manifest
└── workdir/             # Yocto workspace  -> /workdir
```

- `workdir/` is created automatically by `initializeCommand` on the host.
- `manifest/` is cloned automatically on first container creation
  (`onCreateCommand`) from `Forkizon/manifest`, branch `wrynose-8.x.y`, unless
  it already exists.
- [torizon-yocto-dev.code-workspace](torizon-yocto-dev.code-workspace) opens
  this repo and the manifest side by side.

## What's in the container

Defined in [.devcontainer/Dockerfile](.devcontainer/Dockerfile) and
[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json):

- Base image: `torizon/crops:wrynose-8.x.y` (Yocto host deps + `repo`).
- Extra tools: Docker CE + compose plugin, `gdb-multiarch`, the aarch64 cross
  GCC, `bmap-tools`, `universal-ctags`, `sshpass`, Python tooling, and others.
- `kochlos` as the login shell, driving `bash`. `xonsh` (with `questionary`,
  `torizon-templates-utils` and other plugins) is installed as the interpreter
  of `init.xsh`/`build.xsh`, which run as `./init.xsh`/`./build.xsh` from
  bash through their shebang.
- A `usersetup` user whose UID/GID and docker GID can be set through the
  `USER_UID`, `USER_GID` and `DOCKER_GID` build args. Set them to match the
  host user that owns the workspace and the group of `/var/run/docker.sock`.
- VS Code extensions for BitBake, the kernel, xonsh, C/C++, Python, GitLens,
  `repo`, and Claude Code.
- Default env: `MACHINE=raspberrypi4-64`, `DISTRO=torizon`,
  `IMAGE=torizon-core-common-docker-dev`, with the NXP/Toradex EULAs accepted.
- [local-search-mcp](https://github.com/gaiaBuildSystem/local-search-mcp), a
  read-only code and git-history search MCP server, registered for Claude Code
  in [.mcp.json](.mcp.json) and installed from its latest GitHub release. Its
  wrapper,
  [local-search-mcp-repo](.devcontainer/local-search-mcp-repo), builds the
  repository list on every start from `/workdir/.repo/project.list` (all the
  projects `repo sync` checked out) and the git repos under `/torizon`. After
  `./init.xsh` syncs another target, restart the MCP server (or start a new
  Claude session) to index the new projects. To see what it found, run
  `local-search-mcp-repo -check`.

## Usage

### With VS Code

1. Open this folder in VS Code and choose **Reopen in Container**. You can
   also open `torizon-yocto-dev.code-workspace` from inside the container to
   see the manifest as well.
2. **Initialize** a Yocto workspace in `/workdir` with `init.xsh`. It runs
   `repo init` + `repo sync` for the target you pick (or pass it as an
   argument). The first time the container is created it already syncs
   `$TORIZON_TARGET` (default `tdx-wry`), unless `/workdir/.repo` exists:

   | Target    | Manifest |
   |-----------|---|
   | `tdx-wry` | Toradex (`torizon/tdx/integration.xml`, wrynose), the default |
   | `tdx`     | Toradex (`torizon/default.xml`, scarthgap) |
   | `tdx-nxt` | Toradex next (`torizon/integration.xml`, walnascar) |
   | `ti`      | TI (`common-torizon/ti/integration.xml`) |
   | `syn`     | Synaptics (`torizon/syn/next.xml`, wrynose) |
   | `x86`     | x86 (`common-torizon/x86/default.xml`) |

   ```sh
   ./init.xsh          # choose from a list
   ./init.xsh x86
   ```

3. **Build** with `build.xsh`. It uses the target last initialized, asks you
   to choose a `MACHINE` from that target's list (or type one), sources
   `setup-environment` into `/workdir/build-<machine>`, and runs
   `bitbake torizon-docker` by default. Any arguments replace that command;
   `-m <machine>` sets the `MACHINE` without the prompt, and `-d <distro>`
   overrides the target's `DISTRO`:

   ```sh
   ./build.xsh                                  # bitbake torizon-docker
   ./build.xsh bitbake -c menuconfig virtual/kernel
   ./build.xsh -m verdin-imx8mp                 # no prompt
   ./build.xsh -m verdin-imx8mp bitbake torizon-minimal
   ./build.xsh -m intel-corei7-64 -d common-torizon-xenomai4
   ./build.xsh --list                           # machines and distros, no prompt
   ```

   `--list` needs a target synced by `init.xsh` (without one it lists the
   targets). It prints the synced target and every machine and distro the
   checkout's `setup-environment -h` knows.

   Targets, their manifests, `DISTRO` and machine lists are all defined in
   [targets.json](targets.json). To add a vendor/BSP, add an entry there.

## CLI, without VS Code

Use [autorun.sh](autorun.sh) to spin up the container without VS Code — a run,
one command:

```sh
./autorun.sh    # checks docker + compose + daemon, lays out the host dirs, builds the image, starts the container
```

It takes care of everything for you: it checks that the `docker` CLI, the
`docker compose` plugin and the docker daemon are available on the host,
prepares the host layout (`../workdir` + the `manifest/` clone), builds the
`.devcontainer/Dockerfile` image with `USER_UID`/`USER_GID`/`DOCKER_GID` build
args matching your host user, and runs the `torizon-dev` container with the
same mounts, env and privileged flags as
[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json). You end up
in an interactive shell, working directory `/torizon/torizon-yocto-dev`.

Inside the container shell, `./init.xsh` and `./build.xsh` work the same as in
VS Code.

The container can always be removed and recreated; because `../workdir` and
`../manifest` live on the host, the downloaded sstate and the build directories
survive:

```sh
docker rm torizon-dev
```

- The shell inside the container for `usersetup` is `kochlos` driving `bash`;
  `./init.xsh`/`./build.xsh` run through their `xonsh` shebang.
- `--privileged` and host networking mean this is still a **development**
  environment, not something to run in production or CI.

## Notes / known gaps

- The container targets **wrynose (8.x.y)**, but most targets in `targets.json` still
  point at `Forkizon/toradex-manifest` on the scarthgap/walnascar branches.
  They have not yet been moved to the new `manifest` repo layout
  (`torizon/<vendor>/{next,integration,release}.xml`).
- `.devcontainer/profile.sh` (installed as `bitbakes.sh` / `startup-tdx.sh`) is
  a legacy helper that still defaults to scarthgap and the old Toradex
  manifest.
