#!/bin/bash
set -euo pipefail
umask 077
if [[ $(uname -s) != Darwin || $(uname -m) != arm64 || $EUID == 0 ]]; then
    echo 'Run as your logged-in user in a native Apple silicon terminal.' >&2
    exit 1
fi
if (( $# > 1 )) || [[ $# == 1 && ! -f "$1" ]]; then
    echo 'Usage: ./install.sh [path-to-tenant.rpm]' >&2
    exit 2
fi
rpm=${1:-}
if [[ -n "$rpm" && "$rpm" != /* ]]; then rpm="$PWD/$rpm"; fi
cd "$(dirname "$0")"
cli="$HOME/.local/bin/axis"
if [[ -L "$cli" ]] || { [[ -e "$cli" ]] && ! grep -Fq 'Library/Application Support/AxisVM' "$cli"; }; then
    echo "An unrelated command already exists at $cli." >&2
    exit 1
fi
if [[ -z "$rpm" && ! -s "$HOME/.ssh/axis_pod_known_hosts" ]]; then
    echo 'Pass your tenant RPM to provision the guest on first install.' >&2
    exit 1
fi
test -x /opt/homebrew/bin/podman || { echo 'Install Homebrew Podman first.' >&2; exit 1; }
make check
if [[ -n "$rpm" ]]; then
    Container/prepare.sh
    Container/build.sh "$rpm"
    Container/create.sh
fi
mkdir -p "$HOME/Library/LaunchAgents"
domain="gui/$UID"
if launchctl print "$domain/local.axis-menu" >/dev/null 2>&1; then
    launchctl bootout "$domain/local.axis-menu"
fi
Container/install-menu.sh
launchctl bootstrap "$domain" "$HOME/Library/LaunchAgents/local.axis-menu.plist"
echo 'Axis menu installed. See README.md for SSH configuration.'
