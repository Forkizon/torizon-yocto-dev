---
name: torizon-yocto
description: Building and changing Torizon OS with Yocto/BitBake in this dev container, with init.xsh and build.xsh. Use it for init/sync of a target, bitbake builds, MACHINE/image choice, finding recipes, layers and variables, reading build logs and fixing build failures, build output, and the repo manifests.
---

# Torizon OS Yocto workspace

Two scripts in `/torizon/torizon-yocto-dev` do the work. Always use them:
never run `repo init`/`repo sync`, `setup-environment` or `bitbake` by hand.

## init.xsh: sync a target

```
/torizon/torizon-yocto-dev/init.xsh            # pick the target from a list
/torizon/torizon-yocto-dev/init.xsh <target>   # the keys of targets.json
```

It runs `repo init` + `repo sync` of the target's manifest into `/workdir` and
records the target in `/workdir/.torizon-target`. Targets (manifest, DISTRO,
machines) are defined in `/torizon/torizon-yocto-dev/targets.json`; a new
vendor/BSP is a new entry there.

The container syncs `$TORIZON_TARGET` (default `tdx-wry`, Toradex wrynose
integration) on first creation, unless `/workdir/.repo` already exists.

Syncing another target replaces the checkout in `/workdir` (build dirs,
downloads and sstate stay): ask the user first.

## build.xsh: run anything in the build environment

```
/torizon/torizon-yocto-dev/build.xsh                      # bitbake torizon-docker
/torizon/torizon-yocto-dev/build.xsh <command...>         # any command instead
```

It uses the target last synced by `init.xsh`, asks the user for the `MACHINE`
(from the target's list in `targets.json`, or typed), sets `MACHINE` and
`DISTRO`, sources `setup-environment` into `/workdir/build-<MACHINE>` and runs
the command there. Every BitBake command goes through it:

| To | Run |
|---|---|
| build the default image | `build.xsh` |
| build another image | `build.xsh bitbake torizon-minimal` |
| build one recipe | `build.xsh bitbake <recipe>` |
| rerun one task | `build.xsh bitbake -c <task> -f <recipe>` |
| a variable | `build.xsh bitbake-getvar -r <recipe> <VAR>` |
| where a variable was set | `build.xsh "bitbake -e <recipe> \| grep -B20 '^<VAR>='"` |
| layers | `build.xsh bitbake-layers show-layers` |
| who provides a recipe | `build.xsh bitbake-layers show-recipes <name>` |
| bbappends of a recipe | `build.xsh bitbake-layers show-appends` |
| kernel menuconfig | `build.xsh bitbake -c menuconfig virtual/kernel` |
| devtool | `build.xsh devtool modify <recipe>` |

Images (`meta-torizon/recipes-images/images`): `torizon-docker`,
`torizon-docker-dev`, `torizon-podman`, `torizon-podman-dev`, `torizon-minimal`,
`torizon-minimal-dev`.

## Machines and distros

`init.xsh` comes first: the machine and distro lists come from the synced layers.

- `build.xsh --list`: without a synced target it says to run `init.xsh` and
  lists the targets of `targets.json` with their DISTRO and machines; with one,
  it prints the synced target, then every distro and machine of the checkout
  (`setup-environment -h`). It does not prompt.
- The same data as files, after init:
  `/workdir/layers/meta-torizon-bsp/scripts/lib/machines.conf` (MACHINE, vendor,
  BSP layer, DISTRO policy) and `.../scripts/lib/distros.conf`.

A machine not in the target's `targets.json` list is typed at the `build.xsh`
prompt ("other (type it)").

## Pipes

A pipe or `&&` must be inside one quoted argument, so it runs in the build
environment: `build.xsh "bitbake-layers show-appends | grep -A5 <recipe>"`.

If `build.xsh` says no target is initialized, run `init.xsh` first.

## Where things are

| Path | What it is |
|---|---|
| `/torizon/manifest` | the repo manifests (git checkout) |
| `/workdir/layers` | the synced meta-layers |
| `/workdir/build-<MACHINE>` | the build dir: `conf/local.conf`, `conf/bblayers.conf`, `tmp/` |
| `/workdir/build-<MACHINE>/tmp/deploy/images/<MACHINE>/` | built images |
| `<WORKDIR of a recipe>/temp/log.do_<task>` | task logs (`build.xsh bitbake-getvar -r <recipe> WORKDIR`) |

Search the layers, the manifests and their git history with the `local-search`
MCP tools rather than grepping `/workdir`. Use the `toradexdev` MCP tools for
Toradex and Torizon product questions.

## Do not

- Do not edit files under `/workdir/layers` to make a fix stick: `repo sync`
  overwrites them. Use a bbappend or a layer the user owns, or commit in the
  layer's git repo, as the user asks.
- Do not delete `/workdir/downloads`, `sstate-cache` or a `build-*` directory
  unless the user asks.
- Do not run the scripts or `bitbake` as root or with `sudo`.
