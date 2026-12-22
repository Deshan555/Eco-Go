"""The computer's side of the screenshot run (tool/screens.sh): integration_test/screens_test.dart asks for each
picture over a socket (adb reverse) and waits for the answer, so a shot is never taken too early or late.

    python3 tool/screens_capture.py <adb> <device id> <out dir>

Each request is one line, "<kind> <name> <HHMM>": SHOT the screen as it is, SHADE with the notification shade
pulled down, LOCK the lock screen. The status bar's clock shows the app's own time (Android's demo mode).
"""
import socket
import subprocess
import sys
import time
from pathlib import Path

adb, device, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)


def sh(*cmd):
    try:
        return subprocess.run([adb, "-s", device, *cmd], capture_output=True, timeout=25).stdout
    except subprocess.TimeoutExpired:
        return b""


def demo(command, *extras):
    args = [x for k, v in extras for x in ("-e", k, v)]
    sh("shell", "am", "broadcast", "-a", "com.android.systemui.demo", "-e", "command", command, *args)


def picture(name):
    png = sh("exec-out", "screencap", "-p")
    if png[:4] != b"\x89PNG":
        print("no picture", name, flush=True)
        return False
    (out / f"{name}.png").write_bytes(png)
    return True


server = socket.create_server(("127.0.0.1", 9911))
clock, count = None, 0
while True:
    conn, _ = server.accept()
    with conn:
        try:
            kind, name, hhmm = conn.makefile().readline().split()
        except (OSError, ValueError):
            continue
        if hhmm != clock:
            demo("clock", ("hhmm", hhmm))
            clock = hhmm
            time.sleep(0.15)
        if kind == "SHADE":
            sh("shell", "cmd", "statusbar", "expand-notifications")
            time.sleep(2)
            done = picture(name)
            sh("shell", "cmd", "statusbar", "collapse")
        elif kind == "LOCK":
            sh("shell", "input", "keyevent", "KEYCODE_SLEEP")
            time.sleep(2)
            sh("shell", "input", "keyevent", "KEYCODE_WAKEUP")
            time.sleep(2)
            done = picture(name)
            sh("shell", "wm", "dismiss-keyguard")
            time.sleep(1.5)
        else:
            done = picture(name)
        # Without a picture (the cable dropped), the run asks again.
        if done:
            count += 1
            print(count, name, flush=True)
        try:
            conn.sendall(b"ok\n" if done else b"no\n")
        except OSError:
            pass
