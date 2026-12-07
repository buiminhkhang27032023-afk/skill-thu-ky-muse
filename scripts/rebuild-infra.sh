#!/bin/bash
# Rebuild forwarders + gateway after a VM restart. No credentials logged.
# NOTE (skill): the original rebuild-infra.sh only started 3 forwarders.
# This version also starts the two media forwarders (127.0.0.5/.6) that the
# original lacked — same command pattern, needed for send-voice media upload.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd ~/workspace/hermes-install
nohup python3 "$SCRIPT_DIR/py-forward2.py" web.whatsapp.com 127.0.0.2 > forwarder-web.log 2>&1 &
nohup python3 "$SCRIPT_DIR/py-forward2.py" g.whatsapp.net 127.0.0.3 > forwarder-g.log 2>&1 &
nohup python3 "$SCRIPT_DIR/py-forward2.py" generativelanguage.googleapis.com 127.0.0.4 > forwarder-gemini.log 2>&1 &
nohup python3 "$SCRIPT_DIR/py-forward2.py" mmg.whatsapp.net 127.0.0.5 > forwarder-mmg.log 2>&1 &
nohup python3 "$SCRIPT_DIR/py-forward2.py" mmg-fallback.whatsapp.net 127.0.0.6 > forwarder-mmg-fb.log 2>&1 &
sleep 2
export PATH="$HOME/.local/bin:$PATH"
nohup hermes gateway run > gateway-bg.log 2>&1 &
echo "forwarders: $(pgrep -f py-forward2.py | tr '\n' ' ')"
sleep 6
curl -s --max-time 5 http://127.0.0.1:8642/health; echo
