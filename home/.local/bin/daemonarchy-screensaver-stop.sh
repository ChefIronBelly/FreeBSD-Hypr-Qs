#!/bin/sh
PIDFILE="/tmp/daemonarchy-screensaver.pid"
STAMPFILE="/tmp/daemonarchy-screensaver.ts"

[ -f "$PIDFILE" ] || exit 0

NOW=$(date +%s)
TS=$(cat "$STAMPFILE" 2>/dev/null || echo 0)

# Ignore synthetic focus/pointer events during the first 2 seconds of launch
if [ $((NOW - TS)) -ge 2 ]; then
  kill "$(cat "$PIDFILE")" 2>/dev/null
  rm -f "$PIDFILE" "$STAMPFILE"
fi
