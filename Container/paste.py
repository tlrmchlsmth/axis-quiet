"""One explicit paste. Own the guest clipboard only until the recipient reads it."""
import ctypes as c
import subprocess
import sys
import time

gtk = c.CDLL("libgtk-3.so.0")
gtk.gtk_init(None, None)
gtk.gdk_atom_intern.restype = c.c_void_p
gtk.gtk_clipboard_get.restype = c.c_void_p
atom = c.c_void_p(gtk.gdk_atom_intern(b"CLIPBOARD", 0))
clipboard = c.c_void_p(gtk.gtk_clipboard_get(atom))
text = sys.stdin.buffer.read()
if not text or b"\x00" in text:
    sys.exit(1)
gtk.gtk_clipboard_set_text(clipboard, text, len(text))
subprocess.run(["xdotool", "key", "--clearmodifiers", "ctrl+v"], check=True)
until = time.monotonic() + 1
while time.monotonic() < until:
    while gtk.gtk_events_pending():
        gtk.gtk_main_iteration()
    time.sleep(.005)
gtk.gtk_clipboard_clear(clipboard)
