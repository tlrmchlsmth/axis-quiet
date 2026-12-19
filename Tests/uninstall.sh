#!/bin/bash
# Exercise both uninstall modes without access to the real login services.
set -euo pipefail
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/.local/bin"
cat > "$HOME/launchctl" <<'MOCK'
#!/bin/sh
echo "$*" >> "$HOME/calls"
MOCK
chmod +x "$HOME/launchctl"
sed 's|^PATH=|PATH="$HOME":|' uninstall.sh > "$HOME/uninstall.sh"
old="$HOME/Library/Application Support/AxisQuiet"
new="$HOME/Library/Application Support/AxisVM"
mkdir -p "$old"
touch "$old/axis-quietd" "$old/log" "$HOME/.local/bin/axis-quiet" "$HOME/Library/LaunchAgents/local.axis-quiet.plist"
Container/install-menu.sh
Container/install-menu.sh
touch "$new/ssh-host"
if sh "$HOME/uninstall.sh" --typo 2>/dev/null; then exit 1; fi
[[ ! -e "$HOME/calls" ]]
sh "$HOME/uninstall.sh" --legacy
[[ ! -e "$old/axis-quietd" && -e "$old/log" && ! -e "$HOME/.local/bin/axis-quiet" ]]
[[ ! -e "$HOME/Library/LaunchAgents/local.axis-quiet.plist" ]]
[[ -x "$new/axis-menu" && -x "$HOME/.local/bin/axis" && -f "$HOME/Library/LaunchAgents/local.axis-menu.plist" ]]
grep -Fxq "bootout gui/$UID/local.axis-quiet" "$HOME/calls"
! grep -q 'axis-menu' "$HOME/calls" || exit 1
touch "$old/axis-quietd"
sh "$HOME/uninstall.sh"
[[ -e "$old/axis-quietd" && -e "$new/ssh-host" && ! -e "$new/axis-menu" && ! -e "$HOME/.local/bin/axis" ]]
[[ ! -e "$HOME/Library/LaunchAgents/local.axis-menu.plist" ]]
grep -Fxq "bootout gui/$UID/local.axis-menu" "$HOME/calls"
echo 'Uninstall checks passed'
