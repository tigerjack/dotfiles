#!/usr/bin/env bash
# tablet-mirror — show an Android tablet's screen fullscreen on an external
# monitor under sway, using scrcpy over USB.
#
# Usage: tablet-mirror [-o OUTPUT] [-n] [-k] [-- extra scrcpy args]
#   -o OUTPUT  sway output to use (default: first non-internal output)
#   -n         view only (laptop mouse/keyboard do not control the tablet);
#              implies -k, since scrcpy needs control to turn the screen off
#   -k         keep the tablet's own screen on (default: turn it off)
#   -h         show this help
#
# While mirroring (mirror window focused; use Alt, NOT Super: Super+Shift+z
# locks the session in this sway config):
#   Alt+z        freeze the projected image (tablet keeps working privately)
#   Alt+Shift+z  back to live
#   Alt+Shift+o  turn the tablet's own screen on    (needs control, not -n)
#   Alt+o        turn the tablet's own screen off   (needs control, not -n)
#
# Examples:
#   tablet-mirror
#   tablet-mirror -o HDMI-A-1 -n
#   tablet-mirror -- --max-size=1920 --video-bit-rate=16M --no-audio

set -euo pipefail

TITLE="tablet-mirror"
OUTPUT=""
CONTROL=1
SCREEN_OFF=1

die() { echo "tablet-mirror: $*" >&2; exit 1; }
usage() { awk 'NR==1{next} /^#/{sub(/^# ?/,""); print; next} {exit}' "$0"; exit 0; }

while getopts ":o:nkh" opt; do
  case "$opt" in
    o) OUTPUT="$OPTARG" ;;
    n) CONTROL=0 ;;
    k) SCREEN_OFF=0 ;;
    h) usage ;;
    :) die "option -$OPTARG needs a value" ;;
    \?) die "unknown option -$OPTARG (try -h)" ;;
  esac
done
shift $((OPTIND - 1))
[[ "${1:-}" == "--" ]] && shift

# --- checks -----------------------------------------------------------------
for cmd in scrcpy adb swaymsg jq; do
  command -v "$cmd" >/dev/null || die "'$cmd' not found — please install it"
done
[[ -n "${SWAYSOCK:-}" ]] || die "not running inside a sway session"

# --- pick the monitor -------------------------------------------------------
# swaymsg prints JSON (not the human-readable "Output ..." lines) when its
# output is piped, so parse it with jq. Only active outputs are considered.
outputs=$(swaymsg -r -t get_outputs | jq -r '.[] | select(.active) | .name')
outputs_list=$(tr '\n' ' ' <<<"$outputs")
if [[ -z "$OUTPUT" ]]; then
  OUTPUT=$(grep -vE '^(eDP|LVDS|DSI)' <<<"$outputs" | head -n1 || true)
  [[ -n "$OUTPUT" ]] || die "no external monitor found (outputs: ${outputs_list% })"
elif ! grep -qxF "$OUTPUT" <<<"$outputs"; then
  die "output '$OUTPUT' not found (outputs: ${outputs_list% })"
fi
echo "Monitor: $OUTPUT"

# --- wait for the tablet ----------------------------------------------------
if ! adb devices | awk 'NR>1 && $2=="device"' | grep -q .; then
  echo "Waiting for the tablet (plug it in and accept the USB debugging prompt)..."
  timeout 30 adb wait-for-usb-device || die "no tablet found over USB within 30 s"
fi

# --- start scrcpy -----------------------------------------------------------
args=(--select-usb --window-title="$TITLE" --stay-awake)
# scrcpy refuses --turn-screen-off together with --no-control
(( SCREEN_OFF && CONTROL )) && args+=(--turn-screen-off)
(( CONTROL ))    || args+=(--no-control)

scrcpy "${args[@]}" "$@" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' INT TERM

# --- move the window to the monitor and make it fullscreen -------------------
placed=0
for _ in $(seq 1 100); do            # up to ~10 s
  kill -0 "$pid" 2>/dev/null || break
  if res=$(swaymsg "[title=\"^${TITLE}\$\"] move container to output $OUTPUT, focus, fullscreen enable" 2>&1) \
     && ! grep -qi 'no matching\|error' <<<"$res"; then
    placed=1
    break
  fi
  sleep 0.1
done
(( placed )) || echo "tablet-mirror: could not place the window automatically — move it by hand" >&2

wait "$pid"
