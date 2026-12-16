#!/bin/sh
PIDFILE="/tmp/daemonarchy-screensaver.pid"
STAMPFILE="/tmp/daemonarchy-screensaver.ts"

if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  exit 0
fi

LOGO="/home/chef/.config/daemonarchy/logo.txt"
TTE="/home/chef/.local/bin/tte"

# Nord defaults, overridden by active theme
SS_ACCENT="88C0D0"
SS_MUTED="81A1C1"
SS_CYAN="8FBCBB"
[ -f "/home/chef/.config/quickshell/screensaver_theme.sh" ] && . "/home/chef/.config/quickshell/screensaver_theme.sh"

date +%s > "$STAMPFILE"

foot --app-id=DaemonarchyScreensaver --fullscreen \
  -o main.font="monospace:size=16" \
  -e sh -c '
    ORIG_STTY=$(stty -g)
    tput civis
    cleanup() {
      stty "$ORIG_STTY" 2>/dev/null
      tput cnorm
      rm -f /tmp/daemonarchy-screensaver.pid /tmp/daemonarchy-screensaver.ts
      exit 0
    }
    trap cleanup INT TERM EXIT
    stty -icanon -echo min 0 time 1

    sleep 0.2

    EFFECTS="beams binarypath decrypt expand laseretch matrix middleout print rain rings slice slide sweep synthgrid waves wipe"
    COUNT=$(set -- $EFFECTS; echo $#)

    while true; do
      IDX=$(jot -r 1 1 "$COUNT")
      EFFECT=$(set -- $EFFECTS; eval "echo \${$IDX}")

      "$1" -i "$2" \
        --canvas-width 0 --canvas-height 0 --anchor-text c --no-eol \
        "$EFFECT" --final-gradient-stops "$3" "$4" "$5" &
      TTE_PID=$!
      while kill -0 "$TTE_PID" 2>/dev/null; do
        KEY=$(dd bs=1 count=1 2>/dev/null)
        if [ -n "$KEY" ]; then
          kill "$TTE_PID" 2>/dev/null
          exit 0
        fi
      done
    done
  ' sh "$TTE" "$LOGO" "$SS_ACCENT" "$SS_MUTED" "$SS_CYAN" &

echo $! > "$PIDFILE"

sleep 0.15
FS_STATE=$(hyprctl clients | awk '/class: DaemonarchyScreensaver/{f=1} f && /fullscreen:/{print $2; exit}')
if [ "$FS_STATE" != "1" ]; then
  hyprctl dispatch '"fullscreen", "1"' >/dev/null 2>&1
fi

wait
