#!/usr/bin/env python3
import os
import signal
import socket
import subprocess
import time

my_pid = os.getpid()
existing = subprocess.run(
    ["pgrep", "-f", "waybar/autohide.py"], capture_output=True, text=True
).stdout
for line in existing.splitlines():
    pid = int(line.strip())
    if pid != my_pid:
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass

subprocess.run(["pkill", "-x", "waybar"], stderr=subprocess.DEVNULL)
time.sleep(0.1)

subprocess.run(
    ["hyprctl", "keyword", "animation", "layers,1,2,default,slide top"],
    stderr=subprocess.DEVNULL,
)

waybar = subprocess.Popen(["waybar"])
time.sleep(0.3)

sock_path = (
    f"{os.environ['XDG_RUNTIME_DIR']}/hypr/"
    f"{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket.sock"
)

visible = False

def get_cursor_y() -> int:
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(sock_path)
        s.sendall(b"cursorpos")
        data = s.recv(64).decode("utf-8", errors="ignore").strip()
    parts = data.split(",")
    return int(parts[1].strip()) if len(parts) == 2 else -1

def dropdown_open() -> bool:
    return (
        subprocess.run(["pgrep", "-x", "fuzzel"], stdout=subprocess.DEVNULL).returncode
        == 0
    )

while waybar.poll() is None:
    try:
        y = get_cursor_y()
        if not visible and 0 <= y <= 5:
            os.kill(waybar.pid, signal.SIGUSR1)
            visible = True
        elif visible and y > 48 and not dropdown_open():
            os.kill(waybar.pid, signal.SIGUSR1)
            visible = False
    except Exception:
        pass
    time.sleep(0.016)
