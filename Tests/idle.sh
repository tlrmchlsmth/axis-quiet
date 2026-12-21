#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
dir="$HOME/Library/Application Support/AxisVM"
mkdir -p "$dir"
idle="$dir/idle-since"
standby="$dir/standby-since"
sed 's|^PATH=.*|PATH=$HOME:/usr/bin:/bin|' Container/control > "$dir/control"
cat > "$HOME/podman" <<'MOCK'
#!/bin/bash
set -eu
case "$1 $2" in
    'machine inspect') [[ "$MODE" != unavailable ]] || exit 1; echo "${MACHINE:-running}" ;;
    'machine stop') echo vm >> "$HOME/stopped" ;;
    '--connection axis-pod-root')
        case "$3" in
            inspect)
                if [[ "$5" = '{{.State.Running}}' ]]; then echo false; exit 0; fi
                [[ "$5" = '{{.State.Status}}' && "$MODE" != inspect_error ]] || exit 1
                if [[ -e "$HOME/exited" ]]; then
                    echo exited
                    if [[ "$MODE" = restart_race ]]; then rm "$HOME/exited"; fi
                else echo running; fi ;;
            start) [[ "$MODE" != failed ]] || exit 1; rm -f "$HOME/exited" ;;
            exec)
                [[ ! -e "$HOME/exited" ]] || exit 1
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
            stop)
                [[ "$MODE" != stop_error && ! -e "$HOME/exited" ]] || exit 1
                touch "$HOME/exited"
                echo guest >> "$HOME/stopped" ;;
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
rm "$HOME/stopped" "$HOME/exited"
# Use a controlled clock for both thresholds, including a delayed first check.
cat > "$HOME/date" <<'MOCK'
#!/bin/bash
echo "$NOW"
MOCK
chmod +x "$HOME/date"
touch "$idle"
origin=$(stat -f %m "$idle")
export NOW=$((origin + 899))
[[ "$(control monitor)" = 'Tunnel present' && ! -e "$HOME/stopped" ]]
NOW=$((origin + 900))
if MODE=stop_error control monitor; then exit 1; fi
[[ ! -f "$standby" && -f "$idle" ]]
[[ "$(control monitor)" = Standby && ! -f "$idle" ]]
[[ "$(stat -f %m "$standby")" = "$origin" && "$(control status)" = Standby ]]
NOW=$((origin + 3599))
[[ "$(control monitor)" = Standby && "$(cat "$HOME/stopped")" = guest ]]
NOW=$((origin + 3600))
[[ "$(MODE=inspect_error control monitor)" = 'Agent offline' ]]
[[ "$(cat "$HOME/stopped")" = guest && -f "$standby" ]]
[[ "$(control monitor)" = Stopped && ! -e "$standby" ]]
[[ "$(cat "$HOME/stopped")" = $'guest\nvm' ]]

# A standby wake must reuse the running machine and clear the old timer.
rm "$HOME/stopped"
expire
mv "$idle" "$standby"
control activity
NOW=$origin
[[ "$(control monitor)" = Standby ]]
control start
[[ ! -e "$standby" && ! -e "$idle" && "$(control status)" = 'Tunnel present' ]]
[[ ! -e "$HOME/stopped" ]]
# A container restarted during the locked recheck must keep the VM up.
expire
mv "$idle" "$standby"
touch "$HOME/exited"
[[ "$(MODE=restart_race control monitor)" = 'Tunnel present' ]]
[[ ! -e "$HOME/stopped" && ! -e "$standby" ]]
# Explicit shutdown in standby skips the already stopped container.
touch "$standby" "$HOME/exited"
control stop
[[ "$(cat "$HOME/stopped")" = vm && ! -e "$standby" ]]
# Exercise the installed CLI path, with time and Podman still isolated.
chmod +x "$dir/control"
policy() { bash Container/axis idle "$@"; }
rm "$HOME/stopped" "$HOME/exited"
defaults=$(policy)
[[ "$defaults" = *'VPN: 15, VM: 60' ]]
policy 2 5 >/dev/null
[[ "$(policy)" = *'VPN: 2, VM: 5' ]]
for invalid in 0 -1 1.5 06 6 '2+1' 1234567890; do
    if policy "$invalid" 5 2>/dev/null; then exit 1; fi
done
if policy 2 2>/dev/null; then exit 1; fi
if policy 2 5 extra 2>/dev/null; then exit 1; fi
[[ "$(policy)" = *'VPN: 2, VM: 5' ]]
touch "$idle"
origin=$(stat -f %m "$idle")
NOW=$((origin + 119))
[[ "$(control monitor)" = 'Tunnel present' ]]
NOW=$((origin + 120))
[[ "$(control monitor)" = Standby ]]
NOW=$((origin + 299))
[[ "$(control monitor)" = Standby ]]
NOW=$((origin + 300))
[[ "$(control monitor)" = Stopped ]]
[[ "$(cat "$HOME/stopped")" = $'guest\nvm' ]]
rm "$HOME/stopped" "$HOME/exited"
expire
policy off off >/dev/null
[[ "$(control monitor)" = 'Tunnel present' && ! -e "$HOME/stopped" ]]
policy 15 off >/dev/null
[[ "$(control monitor)" = Standby && "$(control monitor)" = Standby ]]
[[ "$(cat "$HOME/stopped")" = guest ]]
policy off 60 >/dev/null
[[ "$(control monitor)" = Stopped ]]
for vpn in off 5; do
    rm "$HOME/stopped" "$HOME/exited"
    expire
    policy "$vpn" 5 >/dev/null
    [[ "$(control monitor)" = Stopped && "$(cat "$HOME/stopped")" = $'guest\nvm' ]]
done
rm "$HOME/stopped" "$HOME/exited"
expire
echo 'bad input' > "$dir/idle-minutes"
if control monitor 2>/dev/null; then exit 1; fi
[[ ! -e "$HOME/stopped" && "$(control status)" = 'Tunnel present' ]]
[[ "$(policy reset)" = "$defaults" && ! -e "$dir/idle-minutes" ]]
echo 'Idle shutdown checks passed'
