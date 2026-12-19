#!/bin/bash
# Run on the host once before building the local image.
set -eu
umask 077
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir/empty" "$HOME/.ssh" "$HOME/Library/LaunchAgents"
chmod 700 "$dir"
if [ ! -e "$HOME/.ssh/axis_vm" ]; then
    ssh-keygen -q -t ed25519 -N '' -C axis-vm-only -f "$HOME/.ssh/axis_vm"
fi
export CONTAINERS_CONF_OVERRIDE="$dir/containers.conf"
printf '[machine]\nrosetta=true\n' > "$CONTAINERS_CONF_OVERRIDE"
podman machine init --provider applehv --cpus 3 --memory 4096 --disk-size 14 \
    --volume "$dir/empty:/mnt/empty:ro" axis-pod
podman machine start --no-info axis-pod
podman machine ssh axis-pod 'grep -q /mnt/rosetta /proc/sys/fs/binfmt_misc/rosetta'
