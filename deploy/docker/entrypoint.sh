#!/usr/bin/env bash
# Starts the X server the app draws on, the VNC server that reads that screen,
# the web socket that serves it to a browser, and the app itself.
#
# The app is the last process, so this script's exit status is the app's, and
# `docker stop` reaches it because tini forwards the signal.
set -euo pipefail

geometry="${GEOMETRY:-1600x1000x24}"
workspace="${GRIMOIRE_WORKSPACE:-/workspace}"
data_home="${XDG_DATA_HOME:-/data/appdata}"
runtime_dir="${XDG_RUNTIME_DIR:-/tmp/grimoire-runtime}"
log_file="$data_home/grimoire/logs/noura.log"

mkdir -p "$workspace" "$data_home" "${XDG_CACHE_HOME:-/data/cache}" \
    "${XDG_CONFIG_HOME:-/data/config}" "$runtime_dir"
chmod 0700 "$runtime_dir"
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99

# 1. The virtual screen. `-nolisten tcp` keeps X off every network socket.
Xvfb :99 -screen 0 "$geometry" -nolisten tcp >/dev/null 2>&1 &
xvfb_pid=$!

for _ in $(seq 1 100); do
    [ -S /tmp/.X11-unix/X99 ] && break
    sleep 0.1
done
if [ ! -S /tmp/.X11-unix/X99 ]; then
    echo "grimoire: the virtual screen never came up" >&2
    kill "$xvfb_pid" 2>/dev/null || true
    exit 1
fi

# 2. VNC reads that screen. It listens on loopback only; only the web socket
#    below publishes anything, and docker-compose publishes that on the host's
#    loopback. Set GRIMOIRE_VNC_PASSWORD to require a password.
vnc_auth=(-nopw)
if [ -n "${GRIMOIRE_VNC_PASSWORD:-}" ]; then
    install -m 0600 /dev/null "$runtime_dir/vnc.pass"
    x11vnc -storepasswd "$GRIMOIRE_VNC_PASSWORD" "$runtime_dir/vnc.pass" >/dev/null
    vnc_auth=(-rfbauth "$runtime_dir/vnc.pass")
fi
x11vnc -display :99 -forever -shared -localhost -rfbport 5900 -noxdamage -repeat \
    "${vnc_auth[@]}" >/dev/null 2>&1 &

# 3. noVNC over websockets on 6080, serving the client from the package.
websockify --web=/usr/share/novnc 0.0.0.0:6080 127.0.0.1:5900 >/dev/null 2>&1 &

# 4. A release build logs to a file, not the terminal, so stream that file into
#    the container log where `docker logs` can see it.
mkdir -p "$(dirname "$log_file")"
touch "$log_file"
tail -n 0 -F "$log_file" &

echo "grimoire: screen $geometry, workspace $workspace, browser on port 6080" >&2

# 5. The app opens the workspace named on the command line, since a container
#    has no file dialog.
exec grimoire --workspace "$workspace"
