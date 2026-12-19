#!/bin/bash
# Exercise ProxyCommand with a private HOME and no real network or viewer.
set -eu
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir"
sed -e 's|/opt/homebrew/bin|$HOME|g' -e 's|/usr/bin/ssh|"$HOME/ssh"|g' Container/axis > "$HOME/axis"
cat > "$HOME/podman" <<'MOCK'
#!/bin/bash
case "$5" in
    ip) echo "192.0.2.1 dev $DEVICE src 192.0.2.2" ;;
    python3) echo probe >> "$HOME/log"; exit "$PROBE" ;;
    *) exit 2 ;;
esac
MOCK
cat > "$dir/control" <<'MOCK'
#!/bin/bash
echo "$1" >> "$HOME/log"
echo 'Tunnel present'
MOCK
cat > "$HOME/ssh" <<'MOCK'
#!/bin/bash
echo "$*"
cat
MOCK
chmod +x "$HOME/ssh" "$HOME/podman" "$dir/control"
bridge() { echo payload | bash "$HOME/axis" bridge 192.0.2.1 22; }
expected=$(printf '%s\n' '-W 192.0.2.1:22 axis-pod' payload)
export DEVICE=atmos PROBE=1
[[ "$(bridge)" = "$expected" && ! -e "$HOME/log" ]]
export DEVICE=eth0 PROBE=0
[[ "$(bridge)" = "$expected" ]]
[[ "$(cat "$HOME/log")" = $'status\nprobe' ]]
export PROBE=1
if bridge 2>/dev/null; then exit 1; fi
if bash "$HOME/axis" bridge -bad 22; then exit 1; fi
echo 'Bridge checks passed'
