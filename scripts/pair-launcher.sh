#!/bin/bash
# Launcher for WhatsApp voice pair inside a mount namespace with
# /etc/hosts overridden so web.whatsapp.com / g.whatsapp.net resolve
# to the local Python CONNECT-proxy forwarders (127.0.0.2 / 127.0.0.3).
# No credentials or keys are logged here.
set -e
grep -v -e 'web.whatsapp.com' -e 'g.whatsapp.net' /etc/hosts > /tmp/hosts.pair
printf '127.0.0.2 web.whatsapp.com\n127.0.0.3 g.whatsapp.net\n' >> /tmp/hosts.pair
BIN="$HOME/.local/bin/hermes"
export BIN
exec unshare -rm sh -c 'mount --bind /tmp/hosts.pair /etc/hosts; exec "$BIN" whatsapp-voice pair --phone +84917299084' 
