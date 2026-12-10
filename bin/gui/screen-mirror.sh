#!/usr/bin/env bash
# screen-mirror — mirror the laptop screen fullscreen on an external monitor
# under sway, using wl-mirror.
#
# Usage: screen-mirror [-s SOURCE] [-o OUTPUT] [-- extra wl-mirror args]
#        screen-mirror freeze | unfreeze | toggle-freeze | stop
#   -s SOURCE  sway output to mirror (default: the internal panel, e.g. eDP-1)
#   -o OUTPUT  sway output to show it on (default: first other active output)
#   -h         show this help
#
# The commands act on the mirror that is already running, so they can be
# bound to keys in sway, e.g.:
#   bindsym $sup+Control+m       exec screen-mirror.sh
#   bindsym $sup+Control+Shift+m exec screen-mirror.sh stop
#   bindsym $sup+Control+f       exec screen-mirror.sh toggle-freeze
# "freeze" keeps the current image on the monitor while you keep working
# privately on the laptop; "unfreeze" goes back to live.
#
# Examples:
#   screen-mirror
#   screen-mirror -o HDMI-A-1
#   screen-mirror -- --scaling cover --no-show-cursor

set -euo pipefail

TITLE="screen-mirror"
RUNDIR="${XDG_RUNTIME_DIR:-/tmp}"
FIFO="$RUNDIR/screen-mirror.$(id -u).fifo"
PIDFILE="$RUNDIR/screen-mirror.$(id -u).pid"
SOURCE=""
OUTPUT=""

die() { echo "screen-mirror: $*" >&2; exit 1; }
usage() { awk 'NR==1{next} /^#/{sub(/^# ?/,""); print; next} {exit}' "$0"; exit 0; }
running() { [[ -f "$PIDFILE" ]] && kill -0 "$(<"$PIDFILE")" 2>/dev/null; }

# --- commands for a running mirror ------------------------------------------
case "${1:-}" in
  freeze|unfreeze|toggle-freeze)
    running && [[ -p "$FIFO" ]] || die "no mirror is running"
    printf -- '--%s\n' "$1" > "$FIFO"
    exit 0 ;;
  stop)
    running || die "no mirror is running"
    kill "$(<"$PIDFILE")"
    exit 0 ;;
esac

while getopts ":s:o:h" opt; do
  case "$opt" in
    s) SOURCE="$OPTARG" ;;
    o) OUTPUT="$OPTARG" ;;
    h) usage ;;
    :) die "option -$OPTARG needs a value" ;;
    \?) die "unknown option -$OPTARG (try -h)" ;;
  esac
done
shift $((OPTIND - 1))
[[ "${1:-}" == "--" ]] && shift

# --- checks -----------------------------------------------------------------
for cmd in wl-mirror swaymsg jq; do
  command -v "$cmd" >/dev/null || die "'$cmd' not found — please install it"
done
[[ -n "${SWAYSOCK:-}" ]] || die "not running inside a sway session"
running && die "a mirror is already running (stop it with: screen-mirror stop)"

# --- pick source and target outputs -----------------------------------------
# swaymsg prints JSON when piped; only active outputs are considered.
outputs=$(swaymsg -r -t get_outputs | jq -r '.[] | select(.active) | .name')
outputs_list=$(tr '\n' ' ' <<<"$outputs")
outputs_list=${outputs_list% }

if [[ -z "$SOURCE" ]]; then
  SOURCE=$(grep -E '^(eDP|LVDS|DSI)' <<<"$outputs" | head -n1 || true)
  [[ -n "$SOURCE" ]] || die "no internal screen is active (outputs: $outputs_list) — choose one with -s"
elif ! grep -qxF "$SOURCE" <<<"$outputs"; then
  die "output '$SOURCE' not found (outputs: $outputs_list)"
fi

if [[ -z "$OUTPUT" ]]; then
  OUTPUT=$(grep -vxF "$SOURCE" <<<"$outputs" | head -n1 || true)
  [[ -n "$OUTPUT" ]] || die "no external monitor found (outputs: $outputs_list)"
elif ! grep -qxF "$OUTPUT" <<<"$outputs"; then
  die "output '$OUTPUT' not found (outputs: $outputs_list)"
fi
[[ "$SOURCE" != "$OUTPUT" ]] || die "source and target are the same output ($SOURCE)"
echo "Mirroring $SOURCE -> $OUTPUT"

# --- start wl-mirror --------------------------------------------------------
pid=""
cleanup() {
  [[ -n "$pid" ]] && kill "$pid" 2>/dev/null || true
  rm -f "$FIFO" "$PIDFILE"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# wl-mirror -S reads extra options (e.g. --freeze) line by line from stdin.
# Opening the FIFO read-write means it never sees EOF while no one is writing.
rm -f "$FIFO"
mkfifo -m 600 "$FIFO"
exec 3<>"$FIFO"

#
# --backend screencopy-dmabuf: wl-mirror <= 0.18.5 picks extcopy-dmabuf by
# default, which segfaults if the capture is restarted while its DMA-BUF is
# still being allocated (fixed upstream in 964d19ed, not yet released).
# Put "-- --backend auto" on the command line to go back to the default.
wl-mirror -S --title "$TITLE" --fullscreen-output "$OUTPUT" \
  --backend screencopy-dmabuf "$@" "$SOURCE" <&3 3>&- &
pid=$!
echo "$pid" > "$PIDFILE"

# --- give keyboard focus back to the laptop ---------------------------------
# Going fullscreen on the monitor steals focus; return it once the window is up.
placed=0
for _ in $(seq 1 100); do            # up to ~10 s
  kill -0 "$pid" 2>/dev/null || break
  if swaymsg -r -t get_tree \
       | jq -e --arg t "$TITLE" '.. | objects | select(.name == $t and .fullscreen_mode == 1)' >/dev/null; then
    swaymsg -q focus output "$SOURCE"
    placed=1
    break
  fi
  sleep 0.1
done
(( placed )) || echo "screen-mirror: mirror window did not go fullscreen on $OUTPUT — check it by hand" >&2

wait "$pid" || true
