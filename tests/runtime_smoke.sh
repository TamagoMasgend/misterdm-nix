#!/usr/bin/env bash
# Run MDM runtime checks without access to the user's desktop or data.
set -euo pipefail

app=${1:?usage: runtime_smoke.sh APP ARTIFACTS}
artifacts=${2:?usage: runtime_smoke.sh APP ARTIFACTS}
mkdir -p -- "$artifacts"

tmp=$(mktemp -d)
app_pid=
watchdog_pid=
xvfb_pid=
cleanup() {
  local pid
  for pid in "$app_pid" "$watchdog_pid" "$xvfb_pid"; do
    if [ -n "$pid" ]; then
      kill "$pid" 2>/dev/null || true
    fi
  done
  for pid in "$app_pid" "$watchdog_pid" "$xvfb_pid"; do
    if [ -n "$pid" ]; then
      wait "$pid" 2>/dev/null || true
    fi
  done
  rm -rf -- "$tmp"
}
trap cleanup EXIT

unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET DBUS_SESSION_BUS_ADDRESS PULSE_SERVER
unset SWAYSOCK I3SOCK NIRI_SOCKET UMBRIEL_SOCKET
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_CACHE_HOME="$tmp/cache"
export XDG_DATA_HOME="$tmp/xdg-data"
export XDG_STATE_HOME="$tmp/state"
export XDG_RUNTIME_DIR="$tmp/run"
export MDM_REMOTE=off
mkdir -p -- "$HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" \
  "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR" "$tmp/data" "$tmp/downloads"
chmod 700 "$XDG_RUNTIME_DIR"

printf '%s\n' '== self-check =='
if ! "$app" --self-check >"$artifacts/self-check.log" 2>&1; then
  cat "$artifacts/self-check.log"
  exit 1
fi
cat "$artifacts/self-check.log"
grep -F 'mdm-self-check/1 code=0' "$artifacts/self-check.log" >/dev/null

printf '%s\n' '== headless start and SIGTERM =='
status=0
timeout --preserve-status --signal=TERM --kill-after=5s 10s \
  "$app" --headless --data "$tmp/data" --downloads "$tmp/downloads" \
  >"$artifacts/headless.log" 2>&1 || status=$?
cat "$artifacts/headless.log"
if [ "$status" -ne 0 ]; then
  printf 'headless exit=%s\n' "$status" >&2
  exit "$status"
fi
grep -F 'The remote control is off (MDM_REMOTE=off).' "$artifacts/headless.log" >/dev/null
grep -F 'Stopping: the list is saved.' "$artifacts/headless.log" >/dev/null

printf '%s\n' '== private Xvfb window =='
: "${LIBGL_DRIVERS_PATH:?the Nix check must supply the Mesa DRI directory}"
: "${__EGL_VENDOR_LIBRARY_FILENAMES:?the Nix check must supply the Mesa EGL vendor JSON}"
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe
export WINIT_UNIX_BACKEND=x11
export EGL_PLATFORM=x11

display_file="$tmp/display-number"
# Access control is disabled only on this private, Unix-socket-only Xvfb display.
Xvfb -displayfd 3 -screen 0 1280x800x24 -nolisten tcp -ac \
  3>"$display_file" >"$artifacts/xvfb.log" 2>&1 &
xvfb_pid=$!
display_number=
for ((i = 0; i < 50; i++)); do
  if [ -s "$display_file" ]; then
    read -r display_number <"$display_file"
    break
  fi
  if ! kill -0 "$xvfb_pid" 2>/dev/null; then
    break
  fi
  sleep 0.1
done
if [ -z "$display_number" ]; then
  cat "$artifacts/xvfb.log"
  exit 1
fi
export DISPLAY=":$display_number"

mkdir -p -- "$tmp/gui-data" "$tmp/gui-downloads"
MDM_DATA_DIR="$tmp/gui-data" MDM_DOWNLOADS="$tmp/gui-downloads" \
  "$app" >"$artifacts/gui.log" 2>&1 &
app_pid=$!
window_id=
for ((i = 0; i < 100; i++)); do
  xdotool search --name 'Mister Download Manager' >"$tmp/window-ids" 2>/dev/null || true
  if [ -s "$tmp/window-ids" ]; then
    read -r window_id <"$tmp/window-ids"
    break
  fi
  if ! kill -0 "$app_pid" 2>/dev/null; then
    break
  fi
  sleep 0.2
done
if [ -z "$window_id" ]; then
  cat "$artifacts/gui.log"
  exit 1
fi
sleep 2
window_title=$(xdotool getwindowname "$window_id")
printf 'window id=%s title=%s\n' "$window_id" "$window_title"
xwininfo -root -tree >"$artifacts/gui-windows.txt"
import -window root "$artifacts/gui.png"

kill -TERM "$app_pid" 2>/dev/null || true
watchdog_app_pid=$app_pid
(
  sleep 10
  kill -KILL "$watchdog_app_pid" 2>/dev/null || true
) &
watchdog_pid=$!
status=0
wait "$app_pid" || status=$?
kill "$watchdog_pid" 2>/dev/null || true
wait "$watchdog_pid" 2>/dev/null || true
watchdog_pid=
app_pid=
if [ "$status" -ne 0 ]; then
  cat "$artifacts/gui.log"
  printf 'GUI exit=%s\n' "$status" >&2
  exit "$status"
fi
cat "$artifacts/gui.log"
printf 'runtime smoke passed; screenshot=%s\n' "$artifacts/gui.png"
