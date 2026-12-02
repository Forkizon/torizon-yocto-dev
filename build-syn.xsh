#!/usr/bin/env xonsh

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# Get the full log of error
$XONSH_SHOW_TRACEBACK = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True


import os
import sys
import questionary
import shutil
import subprocess


# select the machine to build for
_machine = questionary.select(
    "Select the machine to build for:",
    choices=[
        "luna-sl1680",
        "sl1680"
    ]
).ask()

$MACHINE = _machine
os.environ["MACHINE"] = _machine

# The x86 manifest is based on common-torizon, not torizon.
$DISTRO = "common-torizon"
os.environ["DISTRO"] = "common-torizon"

_default_cmd = "bitbake torizon-docker"

if len(sys.argv) > 1:
    _default_cmd = " ".join(sys.argv[1:])

_cmds = [
    "cd /workdir",
    f". setup-environment build-{_machine}",
    f"cd /workdir/build-{_machine}",
    _default_cmd
]

# Run all commands in one shell so `source`/`.` environment changes persist.
_bash_script = "set -e\n" + "\n".join(_cmds)

subprocess.run(
    ["/bin/bash", "-lc", _bash_script],
    check=True,
    env=os.environ
)
