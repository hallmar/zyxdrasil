#!/bin/bash
ps -ef | grep 'oscnotify' | grep -v grep | grep -v run | awk '{print $2}' | xargs -r kill -9
cd "$(dirname "$0")"
# the norns' build, or this computer's (lib/build-pc.sh)
B=./oscnotify; [ -x "./oscnotify.$(uname -m)" ] && B="./oscnotify.$(uname -m)"
# the script and pages folders: given by zyxdrasil.lua (norns' _path), the norns' by default
CODE="${1:-/home/we/dust/code/zyxdrasil/}"
PAGES="${2:-/home/we/dust/data/zyxdrasil/pages/}"
nohup "$B" -path "$CODE" >/dev/null 2>&1 &
nohup "$B" -path "$PAGES" -addr "/oscpage" >/dev/null 2>&1 &
