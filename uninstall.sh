#!/bin/sh
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
if [ "$(id -u)" = 0 ]; then
    echo 'Run this uninstaller as your logged-in user, without sudo.' >&2
    exit 1
fi
agent_domain="gui/$(id -u)"
if launchctl print "$agent_domain/local.axis-quiet" >/dev/null 2>&1; then
    launchctl bootout "$agent_domain/local.axis-quiet"
fi
rm -f "$HOME/Library/LaunchAgents/local.axis-quiet.plist" \
    "$HOME/.local/bin/axis-quiet" \
    "$HOME/Library/Application Support/AxisQuiet/axis-quietd" \
    "$HOME/Library/Application Support/AxisQuiet/AxisTrust.swift" \
    "$HOME/Library/Application Support/AxisQuiet/ClosePolicy.swift" \
    "$HOME/Library/Application Support/AxisQuiet/QuietIcon.swift" \
    "$HOME/Library/Application Support/AxisQuiet/QuietMode.swift" \
    "$HOME/Library/Application Support/AxisQuiet/StatusMenu.swift" \
    "$HOME/Library/Application Support/AxisQuiet/main.swift"
echo 'Axis Quiet uninstalled. Logs and backups were retained.'
