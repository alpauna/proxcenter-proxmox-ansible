#!/usr/bin/env bash
# Step 1: get the Proxmox cluster CA so ProxCenter can VERIFY the Proxmox API's
# certificate (its own default is "ignore TLS errors").
#
# The CA is not exposed by the Proxmox API and the server only sends its leaf
# certificate, so it has to come from a node. Any of:
#   a) SSH (key auth):   scripts/01-fetch-pve-ca.sh root@pve3
#   b) web UI shell:     cat /etc/pve/pve-root-ca.pem   -> paste into ansible/files/pve-root-ca.pem
# Then this script checks that the node's live certificate really chains to it.
. "$(dirname "$0")/lib.sh"
CA="$PROJECT_DIR/ansible/files/pve-root-ca.pem"
if [ -n "${1:-}" ]; then
  scp -q "$1:/etc/pve/pve-root-ca.pem" "$CA" || die "scp failed"
fi
[ -s "$CA" ] || die "No $CA yet (see the header of this script)"
openssl x509 -in "$CA" -noout -subject -enddate -fingerprint -sha256
LEAF=$(mktemp); trap 'rm -f "$LEAF"' EXIT
echo | openssl s_client -connect "$PROXMOX_HOST:8006" 2>/dev/null | openssl x509 > "$LEAF"
openssl verify -CAfile "$CA" "$LEAF" >/dev/null && ok "Proxmox certificate on $PROXMOX_HOST verifies against this CA" \
  || die "Proxmox certificate does NOT verify against $CA -- wrong file?"
