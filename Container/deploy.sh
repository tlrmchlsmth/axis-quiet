#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir" "$HOME/.local/bin" "$dir/licenses"
install -m 700 Container/axis "$HOME/.local/bin/axis"
install -m 700 Container/control .build/axis-menu .build/axis-viewer "$dir/"
install -m 600 .build/viewer.js Container/paste.py Container/display-session "$dir/"
install -m 600 Container/node_modules/@novnc/novnc/docs/LICENSE* "$dir/licenses/"
