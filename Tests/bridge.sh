#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir"
sed -e 's|/opt/homebrew/bin|$HOME|g' -e 's|/usr/bin/ssh|"$HOME/ssh"|g' \
    -e 's|/bin/launchctl|"$HOME/launchctl"|' Container/axis > "$HOME/axis"
cat > "$HOME/podman" <<'MOCK'
#!/bin/bash
shift 4
exec "$@"
MOCK
printf '#!/bin/bash\necho "192.0.2.1 STREAM work.example"\n' > "$HOME/getent"
cat > "$HOME/ip" <<'MOCK'
#!/bin/bash
if [[ -e "$HOME/waking" ]]; then
    rm "$HOME/waking"
    touch "$HOME/ready"
    echo '192.0.2.1 dev eth0'
elif [[ -f "$HOME/ready" ]]; then
    echo '192.0.2.1 dev atmos'
else
    echo '192.0.2.1 dev eth0'
fi
MOCK
cat > "$dir/control" <<'MOCK'
#!/bin/bash
echo "$1" >> "$HOME/log"
if [[ "$1" = status ]]; then
    if [[ -f "$HOME/stopped" ]]; then cat "$HOME/stopped"
    elif [[ -f "$HOME/login" ]]; then echo 'Agent running'
    else echo 'Tunnel present'; fi
fi
MOCK
cat > "$HOME/launchctl" <<'MOCK'
#!/bin/bash
set -e
rm "$HOME/Library/Application Support/AxisVM/StartContainerOnce" "$HOME/stopped"
touch "$HOME/waking"
MOCK
cat > "$HOME/ssh" <<'MOCK'
#!/bin/bash
test -f "$HOME/ready" || exit 1
echo "$*"
cat
MOCK
printf '#!/bin/bash\nexit 0\n' > "$HOME/sleep"
chmod +x "$HOME"/{ssh,ip,getent,podman,launchctl,sleep} "$dir/control"
bridge() { echo payload | bash "$HOME/axis" bridge 192.0.2.1 22; }
expected=$(printf '%s\n' '-W 192.0.2.1:22 axis-pod' payload)
touch "$HOME/ready"
[[ "$(bridge)" = "$expected" && "$(cat "$HOME/log")" = activity ]]
[[ "$(echo payload | bash "$HOME/axis" bridge work.example 22)" = "$expected" ]]
for state in Stopped Standby; do
    rm "$HOME/ready"
    echo "$state" > "$HOME/stopped"
    : > "$HOME/log"
    [[ "$(bridge)" = "$expected" ]]
    grep -qx minimize "$HOME/log"
done
rm "$HOME/ready"
if bridge 2>/dev/null; then exit 1; fi
if bash "$HOME/axis" bridge -bad 22; then exit 1; fi
# A sign-in viewer belongs to the bridge only until the route is ready.
cat > "$dir/axis-viewer" <<'MOCK'
#!/bin/bash
trap 'touch "$HOME/dismissed"; exit 0' TERM
touch "$HOME/ready"
while true; do /bin/sleep .1; done
MOCK
chmod +x "$dir/axis-viewer"
touch "$HOME/login"
[[ "$(bridge)" = "$expected" ]]
for i in {1..30}; do [[ -e "$HOME/dismissed" ]] && break; /bin/sleep .1; done
[[ -e "$HOME/dismissed" ]]
echo 'Bridge checks passed'
