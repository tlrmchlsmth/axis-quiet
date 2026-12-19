#!/bin/bash
set -eu
umask 077
cd "$(dirname "$0")"
dir="$HOME/Library/Application Support/AxisVM"
axis_container() { podman --connection axis-pod-root "$@"; }
axis_container create --name axis-tunnel --platform linux/amd64 --device /dev/net/tun \
    --tmpfs /run --tmpfs /tmp:mode=1777 --cap-add NET_ADMIN --shm-size 256m --log-opt max-size=5mb localhost/axis-tunnel:local
axis_container cp "$HOME/.ssh/axis_vm.pub" axis-tunnel:/etc/ssh/axis.pub
axis_container start axis-tunnel
for i in {1..20}; do
    if axis_container exec axis-tunnel test -s /etc/ssh/ssh_host_ed25519_key.pub; then break; fi
    sleep 1
done
test ! -e "$HOME/.ssh/axis_pod_known_hosts"
axis_container exec axis-tunnel cat /etc/ssh/ssh_host_ed25519_key.pub |
    awk '$1=="ssh-ed25519" {print "axis-pod",$1,$2}' > "$HOME/.ssh/axis_pod_known_hosts"
test -s "$HOME/.ssh/axis_pod_known_hosts"
install -m 600 ssh.conf "$HOME/.ssh/axis_pod.conf"
install -m 700 control "$dir/control"
