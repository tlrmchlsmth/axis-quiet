#!/bin/bash
# On a running axis-tunnel, check AppKit event dispatch through to a GTK password field.
set -eu
cd "$(dirname "$0")/.."
guest() {
    podman --connection axis-pod-root exec -i --user axis -e DISPLAY=:91 axis-tunnel "$@"
}
guest sh -c 'test ! -e /tmp/.X11-unix/X91 && test ! -e /tmp/.X91-lock'
guest bash -c '
    set -e
    Xvfb :91 -screen 0 640x400x24 -nolisten tcp >/dev/null 2>&1 &
    pid=$!
    trap "kill $pid 2>/dev/null || true" EXIT
    sleep 1
    kill -0 "$pid"
    python3 -
' <<'PY' &
import ctypes as c
from time import monotonic, sleep

g = c.CDLL("libgtk-3.so.0")
g.gtk_init(None, None)
g.gtk_window_new.restype = g.gtk_entry_new.restype = c.c_void_p
window = c.c_void_p(g.gtk_window_new(0))
entry = c.c_void_p(g.gtk_entry_new())
g.gtk_entry_set_visibility(entry, False)
g.gtk_container_add(window, entry)
g.gtk_widget_show_all(window)
g.gtk_widget_grab_focus(entry)
g.gtk_widget_get_window.restype = c.c_void_p
g.gdk_window_focus(c.c_void_p(g.gtk_widget_get_window(window)), 0)
g.gtk_entry_get_text.restype = c.c_char_p
end = monotonic() + 15
while monotonic() < end:
    while g.gtk_events_pending():
        g.gtk_main_iteration()
    if g.gtk_entry_get_text(entry) == b"AxisPasteCheck42":
        print("Command-V reached the password field")
        exit(0)
    sleep(.01)
exit("Command-V did not reach the password field")
PY
check=$!
sleep 2
.build/axis-viewer --check-viewer
wait "$check"
