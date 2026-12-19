#!/bin/sh
set -eu
umask 077
cd "$(dirname "$0")/.."
dir="$HOME/Library/Application Support/AxisVM"
plist="$HOME/Library/LaunchAgents/local.axis-menu.plist"
[ ! -e "$plist" ]
Container/deploy.sh
plutil -create xml1 "$plist"
plutil -insert Label -string local.axis-menu "$plist"
plutil -insert RunAtLoad -bool true "$plist"
plutil -insert ProgramArguments -json '[]' "$plist"
plutil -insert ProgramArguments.0 -string "$dir/axis-menu" "$plist"
plutil -insert StandardErrorPath -string "$dir/menu-error.log" "$plist"
plutil -insert StandardOutPath -string "$dir/menu.log" "$plist"
plutil -lint "$plist"
