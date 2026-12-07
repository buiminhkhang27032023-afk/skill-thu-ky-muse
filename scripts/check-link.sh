#!/bin/bash
# check-link.sh — verify the THREE conditions that prove a WhatsApp link is real.
# A "Linked" line in the pair log alone is NOT proof (fake links happened repeatedly).
# Usage: check-link.sh [pair-log-path]
#   PAIR_LOG env var overrides the default log path. Read-only: never writes the DB.
# Exit 0 = all three conditions hold. Exit 1 = at least one fails.
set -u
LOG="${1:-${PAIR_LOG:-$HOME/workspace/hermes-install/whatsapp-pair-live18.log}}"
DB="$HOME/.hermes/plugin-data/hermes-whatsapp-voice/whatsapp.db"
HERMES_BIN="$HOME/.local/bin/hermes"
ok=0; fail=0

echo "== 1. Pair log has AccountSync =="
if grep -q "AccountSync" "$LOG" 2>/dev/null; then
  grep "AccountSync" "$LOG" | head -1
  ok=$((ok+1))
else
  echo "FAIL: no AccountSync in $LOG"
  fail=$((fail+1))
fi

echo "== 2. DB has a saved account (lid/pn populated, prekeys > 0) =="
if [ -f "$DB" ]; then
  python3 - "$DB" <<'EOF'
import sqlite3, sys, os
db = sys.argv[1]
con = sqlite3.connect(f'file:{db}?mode=ro', uri=True)
rows = con.execute('SELECT lid,pn FROM device').fetchall()
pre = con.execute('SELECT COUNT(*) FROM prekeys').fetchone()[0]
print('db bytes:', os.path.getsize(db))
print('device:', rows)
print('prekeys:', pre)
sys.exit(0 if rows and rows[0][0] and rows[0][1] and pre > 0 else 1)
EOF
  if [ $? -eq 0 ]; then ok=$((ok+1)); else echo "FAIL: DB account incomplete"; fail=$((fail+1)); fi
else
  echo "FAIL: DB not found at $DB"
  fail=$((fail+1))
fi

echo "== 3. Sidecar status shows logged_in: true =="
STATUS="$("$HERMES_BIN" whatsapp-voice status 2>&1)"
echo "$STATUS"
if echo "$STATUS" | grep -q '"logged_in": true'; then
  ok=$((ok+1))
else
  echo "FAIL: sidecar not logged in (or not running)"
  fail=$((fail+1))
fi

echo "== RESULT: $ok/3 conditions hold, $fail failed =="
[ "$fail" -eq 0 ]
