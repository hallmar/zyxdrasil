#!/bin/bash
# builds the Go helpers (auto slices, cpu meter, live reload, oscconnect) for this computer, a
# desktop norns such as Skuld or Verdandi: lib/<name>/<name>.<uname -m>, next to the norns'
# builds (lib/<name>/<name>), which zyxdrasil uses on a norns. needs Go (golang.org)
set -e
cd "$(dirname "$0")"
ARCH="$(uname -m)"
for h in aubiogo osccpu oscnotify oscconnect; do
    echo "building $h/$h.$ARCH"
    (cd "$h" && CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o "$h.$ARCH")
done
