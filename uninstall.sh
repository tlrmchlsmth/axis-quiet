#!/bin/sh
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
if [ "$(id -u)" = 0 ]; then
    echo 'Run this uninstaller as your logged-in user, without sudo.' >&2
    exit 1
fi
if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != --legacy ]; }; then
    echo 'Usage: ./uninstall.sh [--legacy]' >&2
    exit 2
fi

unload() {
    service="gui/$(id -u)/$1"
    if launchctl print "$service" >/dev/null 2>&1; then
        launchctl bootout "$service"
    fi
    rm -f "$HOME/Library/LaunchAgents/$1.plist"
}

if [ "${1:-}" = --legacy ]; then
    unload local.axis-quiet
    dir="$HOME/Library/Application Support/AxisQuiet"
    rm -f "$HOME/.local/bin/axis-quiet" "$dir/axis-quietd" \
        "$dir/AxisTrust.swift" "$dir/ClosePolicy.swift" "$dir/QuietIcon.swift" \
        "$dir/QuietMode.swift" "$dir/StatusMenu.swift" "$dir/main.swift"
    echo 'Legacy helper removed. Revoke its Accessibility permission in System Settings.'
    exit 0
fi

unload local.axis-menu
dir="$HOME/Library/Application Support/AxisVM"
cli="$HOME/.local/bin/axis"
if [ -f "$cli" ] && grep -Fq 'Library/Application Support/AxisVM' "$cli"; then
    rm -f "$cli"
fi
rm -f "$dir/axis-menu" "$dir/axis-viewer" "$dir/control" "$dir/paste.py" \
    "$dir/display-session" "$dir/viewer.js"
echo 'Removed the menu and CLI. Guest, enrollment, SSH configuration and logs retained.'
