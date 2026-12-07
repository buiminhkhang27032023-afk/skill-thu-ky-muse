#!/bin/bash
# Watcher: start sidecar IMMEDIATELY when AccountSync appears in pair-live18.log
# (hypothesis: the ~45s gap between link and sidecar connect is when the
# server removes the device). No credentials or keys are logged here.
LOG="${PAIR_LOG:-$HOME/workspace/hermes-install/whatsapp-pair-live18.log}"
OUT="${WATCH_LOG:-$HOME/workspace/hermes-install/watch-pair18.log}"
DB="$HOME/.hermes/plugin-data/hermes-whatsapp-voice/whatsapp.db"
echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') watcher start, waiting for AccountSync" >> "$OUT"
deadline=$(( $(date +%s) + 300 ))
while [ $(date +%s) -lt $deadline ]; do
  if grep -q "AccountSync" "$LOG" 2>/dev/null; then
    T=$(grep "AccountSync" "$LOG" | head -1)
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') AccountSync seen: $T" >> "$OUT"
    sleep 2
    python3 -c "
import sqlite3
db='$DB'
con=sqlite3.connect(f'file:{db}?mode=ro', uri=True)
print('device:', con.execute('SELECT lid,pn FROM device').fetchall())
print('prekeys:', con.execute('SELECT COUNT(*) FROM prekeys').fetchone()[0])
" >> "$OUT" 2>&1
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') starting sidecar NOW" >> "$OUT"
    SERVE_LAUNCHER="${SERVE_LAUNCHER:-$(cd "$(dirname "$0")" && pwd)/serve-launcher.sh}"
    SERVE_LOG="${SERVE_LOG:-$HOME/workspace/hermes-install/serve-live9.log}"
    nohup "$SERVE_LAUNCHER" > "$SERVE_LOG" 2>&1 &
    sleep 15
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') sidecar log:" >> "$OUT"
    tail -8 "$SERVE_LOG" >> "$OUT" 2>&1
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') status:" >> "$OUT"
    "$HOME/.local/bin/hermes" whatsapp-voice status >> "$OUT" 2>&1
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') watcher done" >> "$OUT"
    exit 0
  fi
  # pair process ended without AccountSync -> fake link, give up
  # (use fixed-string grep: pgrep -f treats "+" in the phone number as regex)
  if ! ps aux | grep -F "bin/hermes-wa-voice pair --phone" | grep -v grep >/dev/null 2>&1; then
    echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') pair process ended, no AccountSync (fake link or expired)" >> "$OUT"
    exit 1
  fi
  sleep 2
done
echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') timeout, no AccountSync" >> "$OUT"
exit 1
