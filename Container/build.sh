#!/bin/sh
set -eu
cd "$(dirname "$0")"
test -f "$1"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$1" "$work/agent.rpm"
cp Containerfile entrypoint axis-session axis.conf "$work/"
podman --connection axis-pod-root build --platform linux/amd64 -t localhost/axis-tunnel:local "$work"
