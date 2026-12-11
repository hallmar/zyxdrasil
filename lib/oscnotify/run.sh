#!/bin/bash
ps -ef | grep 'oscnotify' | grep -v grep | grep -v run | awk '{print $2}' | xargs -r kill -9
cd "$(dirname "$0")"
# the script and pages folders: given by zyxdrasil.lua (norns' _path), the norns' by default
CODE="${1:-/home/we/dust/code/zyxdrasil/}"
PAGES="${2:-/home/we/dust/data/zyxdrasil/pages/}"
nohup ./oscnotify -path "$CODE" >/dev/null 2>&1 &
nohup ./oscnotify -path "$PAGES" -addr "/oscpage" >/dev/null 2>&1 &
