#!/bin/bash
# Run a one-shot sidecar command (send-voice) in the forwarder namespace.
# Hosts overridden: web.whatsapp.com / g.whatsapp.net / generativelanguage.googleapis.com
# + mmg.whatsapp.net / mmg-fallback.whatsapp.net (media upload) -> local forwarders.
# No credentials or keys are logged here.
set -e
export HWV_DATA_DIR="$HOME/.hermes/plugin-data/hermes-whatsapp-voice"
grep -v -e 'web.whatsapp.com' -e 'g.whatsapp.net' -e 'generativelanguage.googleapis.com' -e 'mmg.whatsapp.net' -e 'mmg-fallback.whatsapp.net' /etc/hosts > /tmp/hosts.send
printf '127.0.0.2 web.whatsapp.com\n127.0.0.3 g.whatsapp.net\n127.0.0.4 generativelanguage.googleapis.com\n127.0.0.5 mmg.whatsapp.net\n127.0.0.6 mmg-fallback.whatsapp.net\n' >> /tmp/hosts.send
BIN="$HOME/.hermes/plugin-data/hermes-whatsapp-voice/bin/hermes-wa-voice"
export BIN
exec unshare -rm sh -c 'mount --bind /tmp/hosts.send /etc/hosts; exec "$BIN" "$@"' _ "$@"
