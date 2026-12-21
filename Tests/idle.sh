#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir"
idle="$dir/idle-since"
sed 's|^PATH=.*|PATH=$HOME:/usr/bin:/bin|' Container/control > "$dir/control"
cat > "$HOME/podman" <<'MOCK'
#!/bin/bash
set -eu
case "$1 $2" in
    'machine inspect') [[ "$MODE" != unavailable ]] || exit 1; echo "${MACHINE:-running}" ;;
    'machine stop') echo vm >> "$HOME/stopped" ;;
    '--connection axis-pod-root')
        case "$3" in
            inspect) echo false ;;
            start) [[ "$MODE" != failed ]] ;;
            exec)
                if [[ "$MODE" = waking ]]; then
                    if [[ ! -e "$HOME/probed" ]]; then touch "$HOME/probed"; exit 1; fi
                    echo 'Agent running'
                    exit 0
                fi
                [[ "$MODE" != error ]] || exit 1
                echo 'Tunnel present'
                if [[ "$MODE" = busy || -e "$HOME/new-connection" ]]; then echo busy; fi
                if [[ "$MODE" = race ]]; then touch "$HOME/new-connection"; fi
                ;;
            stop) echo guest >> "$HOME/stopped" ;;
            *) exit 2 ;;
        esac ;;
    *) exit 2 ;;
esac
MOCK
chmod +x "$HOME/podman"
control() { bash "$dir/control" "$1"; }
expire() { touch -t 202001010000 "$idle"; }
# Startup waits through a missing agent, but does not wait for VPN sign-in.
printf '#!/bin/bash\necho retry >> "$HOME/retries"\n' > "$HOME/sleep"
chmod +x "$HOME/sleep"
export MODE=waking
control start
[[ "$(cat "$HOME/retries")" = retry && "$(control status)" = 'Agent running' ]]
MODE=failed
if control start; then exit 1; fi
[[ "$(cat "$HOME/retries")" = retry ]]
MODE=error
if control start 2>/dev/null; then exit 1; fi
[[ "$(control status)" = 'Agent offline' ]]
MODE=unavailable
touch "$idle"
[[ "$(control monitor)" = "Status unavailable" && ! -e "$idle" ]]
[[ "$(control status)" = "Status unavailable" ]]
MODE=idle
[[ "$(MACHINE=stopped control status)" = Stopped ]]
[[ "$(MACHINE=starting control status)" = 'Starting…' ]]
[[ "$(MACHINE=stopping control status)" = 'Stopping…' ]]
[[ "$(control monitor)" = 'Tunnel present' && -f "$idle" ]]
control monitor >/dev/null
[[ ! -e "$HOME/stopped" ]]
expire
control activity
[[ ! -e "$idle" ]]
for MODE in busy error race; do
    expire
    control monitor >/dev/null
    [[ ! -e "$idle" && ! -e "$HOME/stopped" ]]
done
rm "$HOME/new-connection"
MODE=idle
expire
[[ "$(control status)" = 'Tunnel present' && ! -e "$HOME/stopped" ]]
[[ "$(control monitor)" = Stopped && ! -e "$idle" ]]
[[ "$(cat "$HOME/stopped")" = $'guest\nvm' ]]
echo 'Idle shutdown checks passed'
