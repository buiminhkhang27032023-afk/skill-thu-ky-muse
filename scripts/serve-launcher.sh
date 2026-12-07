#!/bin/bash
# Start sidecar in mount namespace with /etc/hosts overridden so
# web.whatsapp.com / g.whatsapp.net / generativelanguage.googleapis.com
# resolve to local Python forwarders (direct TLS to all three fails with
# WRONG_VERSION_NUMBER from the middlebox; the forwarder relays via the
# egress CONNECT proxy and TLS passes through end-to-end).
# No credentials or keys are logged here.
set -e
grep -v -e 'web.whatsapp.com' -e 'g.whatsapp.net' -e 'generativelanguage.googleapis.com' /etc/hosts > /tmp/hosts.pair
printf '127.0.0.2 web.whatsapp.com\n127.0.0.3 g.whatsapp.net\n127.0.0.4 generativelanguage.googleapis.com\n' >> /tmp/hosts.pair
BIN="$HOME/.local/bin/hermes"
export BIN
exec unshare -rm sh -c 'mount --bind /tmp/hosts.pair /etc/hosts; exec "$BIN" whatsapp-voice serve' 
