#!/usr/bin/env xonsh

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# Get the full log of error
$XONSH_SHOW_TRACEBACK = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True


import os
import sys

cd /workdir
repo init \
    -u https://github.com/Forkizon/manifest.git -b wrynose-8.x.y \
    -m torizon/syn/next.xml

repo sync -j @(os.cpu_count())
