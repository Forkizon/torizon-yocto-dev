#!/usr/bin/env xonsh

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# Get the full log of error
$XONSH_SHOW_TRACEBACK = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True


import json
import os
import sys
import questionary
import subprocess

WORKDIR = "/workdir"
# init.xsh writes the selected target here, so build.xsh knows what is synced
TARGET_FILE = f"{WORKDIR}/.torizon-target"

# targets (manifests, distro, machines) are defined in targets.json
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "targets.json")) as f:
    TARGETS = json.load(f)

# usage: ./build.xsh --list   (the machines and distros of the synced target)
_list = len(sys.argv) == 2 and sys.argv[1] == "--list"

# the target is the one last synced by init.xsh
if not os.path.exists(TARGET_FILE):
    print(f"No target initialized in {WORKDIR}. Run ./init.xsh first.")
    if _list:
        print("\nTargets (./init.xsh <target>):")
        for _k, _v in TARGETS.items():
            print(f"  {_k:8} {_v['description']}")
            print(f"           DISTRO {_v['distro']}, machines: {', '.join(_v['machines']) or '(none listed)'}")
    sys.exit(1)

with open(TARGET_FILE) as f:
    _name = f.read().strip()

if _name not in TARGETS:
    print(f"{TARGET_FILE} names unknown target '{_name}'. Run ./init.xsh again.")
    sys.exit(1)

_target = TARGETS[_name]

if _list:
    print(f"Target '{_name}': {_target['description']}")
    print(f"  DISTRO {_target['distro']}, machines in targets.json: {', '.join(_target['machines']) or '(none listed)'}")
    # the synced meta-torizon-bsp knows every machine and distro: its
    # setup-environment -h prints them (from scripts/lib/{machines,distros}.conf)
    if os.path.exists(f"{WORKDIR}/layers/meta-torizon-bsp/scripts/lib/machines.conf"):
        print("\nAll machines and distros of this checkout (setup-environment -h):")
        subprocess.run(
            ["/bin/bash", "-c", f"cd {WORKDIR} && . ./setup-environment -h 2>&1 | sed -n '/^Distros/,$p'"],
            env=os.environ
        )
    sys.exit(0)

# select the machine to build for
_other = "other (type it)"
_machine = None

if _target["machines"]:
    _machine = questionary.select(
        f"Select the machine to build for ({_name}):",
        choices=_target["machines"] + [_other]
    ).ask()
    if _machine is None:
        sys.exit(1)

if _machine is None or _machine == _other:
    _machine = questionary.text(f"MACHINE to build for ({_name}):").ask()
    if not _machine:
        sys.exit(1)

os.environ["MACHINE"] = _machine
os.environ["DISTRO"] = _target["distro"]

# usage: ./build.xsh [command...]   (default: bitbake torizon-docker)
_default_cmd = "bitbake torizon-docker"

if len(sys.argv) > 1:
    _default_cmd = " ".join(sys.argv[1:])

_cmds = [
    f"cd {WORKDIR}",
    f". setup-environment build-{_machine}",
    f"cd {WORKDIR}/build-{_machine}",
    _default_cmd
]

# Run all commands in one shell so `source`/`.` environment changes persist.
_bash_script = "set -e\n" + "\n".join(_cmds)

subprocess.run(
    ["/bin/bash", "-lc", _bash_script],
    check=True,
    env=os.environ
)
