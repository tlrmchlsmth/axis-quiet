#!/bin/sh
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ "$(uname -s)" != Darwin ]; then
    echo 'Axis Quiet requires macOS.' >&2
    exit 1
fi
if [ "$(id -u)" = 0 ]; then
    echo 'Run this installer as your logged-in user, without sudo.' >&2
    exit 1
fi
make -C "$project_dir" check
install_dir="$HOME/Library/Application Support/AxisQuiet"
agent_plist="$HOME/Library/LaunchAgents/local.axis-quiet.plist"
agent_domain="gui/$(id -u)"
# Stage the complete replacement before touching a running installation.
staging_dir=$(mktemp -d "${TMPDIR:-/tmp}/axis-quiet-install.XXXXXX")
trap 'rm -rf "$staging_dir"' EXIT HUP INT TERM
install -m 755 "$project_dir/.build/axis-quietd" "$staging_dir/axis-quietd"
keychain=$(/usr/bin/security default-keychain -d user | sed 's/^[[:space:]]*"//;s/"$//')
[ -f "$keychain" ] || { echo "No default user keychain found." >&2; exit 1; }
sh "$project_dir/scripts/sign-helper.sh" "$staging_dir/axis-quietd" "$install_dir/axis-quietd" "$keychain"
swift -module-cache-path "$project_dir/.build/module-cache" \
    "$project_dir/scripts/write-launchagent.swift" "$install_dir" "$staging_dir/agent.plist"
plutil -lint "$staging_dir/agent.plist"
if launchctl print "$agent_domain/local.axis-quiet" >/dev/null 2>&1; then
    launchctl bootout "$agent_domain/local.axis-quiet"
fi
mkdir -p "$install_dir" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
install -m 755 "$staging_dir/axis-quietd" "$install_dir/axis-quietd"
install -m 644 "$project_dir"/Sources/*.swift "$install_dir/"
install -m 755 "$project_dir/bin/axis-quiet" "$HOME/.local/bin/axis-quiet"
install -m 644 "$staging_dir/agent.plist" "$agent_plist"
launchctl bootstrap "$agent_domain" "$agent_plist"
echo 'Axis Quiet installed and enabled. Use ~/.local/bin/axis-quiet pause when you need the Axis window.'
