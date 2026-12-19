#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir" "$HOME/.local/bin" "$dir/licenses"
install -m 700 Container/axis "$HOME/.local/bin/axis"
install -m 700 Container/control .build/axis-menu .build/axis-viewer "$dir/"
install -m 600 .build/viewer.js Container/paste.py Container/display-session "$dir/"
install -m 600 Container/node_modules/@novnc/novnc/docs/LICENSE* "$dir/licenses/"

# Upgrade only an unmodified jump config from the previous installer.
config="$HOME/.ssh/axis_pod.conf"
if [[ -f "$config" ]] && sed 's|^    ProxyCommand .*|    ProxyCommand /opt/homebrew/bin/podman --connection axis-pod-root exec -i axis-tunnel /usr/bin/socat STDIO TCP:127.0.0.1:22|' Container/ssh.conf | cmp -s - "$config"; then
    install -m 600 Container/ssh.conf "$config"
fi
