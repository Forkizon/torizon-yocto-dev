#!/usr/bin/env xonsh

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# Get the full log of error
$XONSH_SHOW_TRACEBACK = True
# always return if a cmd fails
$RAISE_SUBPROC_ERROR = True


import os
import sys
import questionary

cd /workdir

# if for some reason some other repo sync create a layers dir, remove it
rm -rf layers

repo init \
    -u https://github.com/Forkizon/toradex-manifest.git -b scarthgap-7.x.y \
    -m common-torizon/x86/default.xml

repo sync -j 20
