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

WORKDIR = "/workdir"
# init.xsh writes the selected target here, so build.xsh knows what is synced
TARGET_FILE = f"{WORKDIR}/.torizon-target"

# targets (manifests, distro, machines) are defined in targets.json
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "targets.json")) as f:
    TARGETS = json.load(f)

# usage: ./init.xsh [target]
if len(sys.argv) > 1:
    _name = sys.argv[1]
    if _name not in TARGETS:
        print(f"Unknown target '{_name}'. Valid: {', '.join(TARGETS)}")
        sys.exit(1)
else:
    _name = questionary.select(
        "Select the target to initialize:",
        choices=[
            questionary.Choice(f"{k:8} {v['description']}", value=k)
            for k, v in TARGETS.items()
        ]
    ).ask()
    if _name is None:
        sys.exit(1)

_target = TARGETS[_name]

cd @(WORKDIR)

# the toradex-manifest based targets do not use layers/, so if a previous
# repo sync of another target created it, remove it
if _target["clean_layers"]:
    rm -rf layers

repo init \
    -u @(_target["url"]) -b @(_target["branch"]) \
    -m @(_target["manifest"])

repo sync -j @(os.cpu_count())

with open(TARGET_FILE, "w") as f:
    f.write(_name + "\n")

print(f"\nInitialized '{_name}'. Build it with ./build.xsh")
