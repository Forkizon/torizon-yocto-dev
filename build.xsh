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
        print("\nTargets (./init.xsh <target>)")
        _w = max(len(k) for k in TARGETS)
        for _k, _v in TARGETS.items():
            print(f"\n    {_k:{_w}}  {_v['description']}")
            print(f"    {'':{_w}}  DISTRO {_v['distro']}")
            for _m in _v["machines"] or ["(no machines listed)"]:
                print(f"    {'':{_w}}    {_m}")
    sys.exit(1)

with open(TARGET_FILE) as f:
    _name = f.read().strip()

if _name not in TARGETS:
    print(f"{TARGET_FILE} names unknown target '{_name}'. Run ./init.xsh again.")
    sys.exit(1)

_target = TARGETS[_name]

def _table(header, rows, indent="    "):
    # print rows as left-aligned columns under a header line
    _w = [max([1] + [len(str(r[i])) for r in [header] + rows]) for i in range(len(header))]
    _fmt = lambda r: indent + "  ".join(str(c).ljust(_w[i]) for i, c in enumerate(r)).rstrip()
    print(_fmt(header))
    print(_fmt(["-" * w if h else "" for h, w in zip(header, _w)]))
    for _r in rows:
        print(_fmt(_r))

def _conf(path):
    # non-comment, non-blank lines of a scripts/lib/*.conf, split on whitespace
    with open(path) as f:
        return [l.split() for l in f if l.strip() and not l.lstrip().startswith("#")]

if _list:
    print(f"Target   {_name}")
    print(f"Source   {_target['description']}")
    print(f"DISTRO   {_target['distro']}")

    # the synced meta-torizon-bsp knows every machine and distro
    # (scripts/lib/{machines,distros}.conf, what setup-environment -h prints)
    _lib = f"{WORKDIR}/layers/meta-torizon-bsp/scripts/lib"
    _known = set()
    if os.path.exists(f"{_lib}/machines.conf"):
        _mark = lambda m: "*" if m in _target["machines"] else ""
        _machines = _conf(f"{_lib}/machines.conf")
        _known = {m[0] for m in _machines}

        print("\nDistros")
        _table(["DISTRO", "DESCRIPTION"],
               [[d[0], " ".join(d[1:]).strip("()")] for d in _conf(f"{_lib}/distros.conf")])

        print("\nToradex machines")
        _table(["", "MACHINE", "BSP LAYER"],
               [[_mark(m[0]), m[0], m[2]] for m in _machines if m[1] == "toradex"])

        print("\nCommon Torizon machines")
        _table(["", "MACHINE", "VENDOR", "BSP LAYER", "DISTRO"],
               [[_mark(m[0]), m[0], m[1], m[2], m[3].lstrip("=?") if m[3] != "-" else ""]
                for m in _machines if m[1] != "toradex"])

        print(f"\n    * in targets.json for '{_name}' (offered by the build menu)")

    _extra = [m for m in _target["machines"] if m not in _known]
    if _extra:
        print(f"\nMachines in targets.json{' not in machines.conf' if _known else ''}")
        for _m in _extra:
            print(f"    {_m}")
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
