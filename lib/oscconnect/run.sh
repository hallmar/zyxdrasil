#!/bin/bash
ps -ef | grep 'oscconnect' | grep -v grep | grep -v run | awk '{print $2}' | xargs -r kill -9
cd "$(dirname "$0")"
# the norns' build, or this computer's (lib/build-pc.sh)
B=./oscconnect; [ -x "./oscconnect.$(uname -m)" ] && B="./oscconnect.$(uname -m)"
nohup "$B" >/dev/null 2>&1 &
