#!/bin/bash
# Test the guest session logic without touching the signed-in X display.
set -eu
cd "$(dirname "$0")"
podman --connection axis-pod-root exec -i --user axis -e DISPLAY=:92 axis-tunnel bash -s -- "$(cat display-session)" <<'GUEST'
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
export PATH="$work:$PATH"
export DISPLAY=":test-$$"
cat > xdotool <<'MOCK'
#!/bin/bash
case "$1" in
    getdisplaygeometry) echo "2560 1600" ;;
    getwindowname) echo "Atmos Agent" ;;
    getwindowgeometry)
        if [[ -e moving ]]; then
            rm moving
            printf 'X=1003\nY=457\nWIDTH=654\nHEIGHT=1414\n'
            exit 0
        fi
        printf 'X=953\nY=110\nWIDTH=654\nHEIGHT=1414\n' ;;
    search)
        if [[ "$3" = --maxdepth && -e restoring ]]; then rm restoring; exit 1; fi
        if [[ "$3" = --maxdepth && -e browser ]]; then echo 43; fi
        if [[ "$2" != --onlyvisible || ! -f minimized ]]; then echo 42; fi ;;
    windowmap) [[ "$2" = 42 ]] && rm minimized ;;
    windowminimize) [[ "$2" = 42 ]] && touch minimized ;;
esac
MOCK
cat > socat <<'MOCK'
#!/bin/bash
echo connected
cat >/dev/null
MOCK
chmod +x xdotool socat
touch restoring moving
mkfifo input
exec 3<>input
bash -c "$1" display-session --layout <input 3>&- >first 2>events &
pid=$!
for i in {1..50}; do [[ -s first ]] && break; sleep .1; done
[[ -s first ]]
expect_layout() {
    for i in {1..50}; do
        if [[ "$(tail -1 events)" == "axis-layout $1" ]]; then return; fi
        sleep .1
    done
    cat events >&2
    exit 1
}
expect_layout "953 110 654 1414 2560 1600"
[[ "$(cat events)" == "axis-layout 953 110 654 1414 2560 1600" ]]
touch browser
expect_layout desktop
rm browser
expect_layout "953 110 654 1414 2560 1600"
[[ "$(cat first)" == connected ]]
bash -c "$1" display-session --minimize </dev/null 3>&-
[[ ! -e minimized ]]
bash -c "$1" </dev/null 3>&- >second
[[ ! -e minimized ]]
exec 3>&-
wait "$pid"
[[ -e minimized ]]
sed -i '2i test ! -e minimized || exit 1' socat
bash -c "$1" </dev/null >third
[[ -e minimized ]]
echo 'Display session checks passed'
GUEST
