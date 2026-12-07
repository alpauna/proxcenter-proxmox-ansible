#!/usr/bin/env bash
# Encrypted backup of ProxCenter's database to this workstation:
#   backups/proxcenter-<date>.sql.gz.vault   (ansible-vault encrypted with the project vault password)
# The DB holds connection credentials (encrypted with APP_SECRET, which is in the vault),
# so the dump is treated as a secret too. Restore: docs/05-operations.md.
. "$(dirname "$0")/lib.sh"
IP=$(grep -E '^vm_ip:' "$PROJECT_DIR/ansible/group_vars/all/main.yml" | awk '{print $2}')
OUT="$PROJECT_DIR/backups/proxcenter-$(date +%Y%m%d-%H%M%S).sql.gz"
mkdir -p "$PROJECT_DIR/backups"; chmod 700 "$PROJECT_DIR/backups"; umask 077
ssh -i "$HOME/.ssh/id_ed25519_pve_template" -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$HOME/.ssh/known_hosts.proxcenter" "debian@$IP" \
    'sudo docker exec proxcenter-postgres pg_dump -U proxcenter -d proxcenter --clean --if-exists | gzip -9' > "$OUT"
[ -s "$OUT" ] && gzip -t "$OUT" || die "backup empty or corrupt"
ansible-vault encrypt --vault-password-file "$VAULT_PASS" --output "$OUT.vault" "$OUT" >/dev/null
shred -u "$OUT"
ok "$(ls -lh "$OUT.vault" | awk '{print $5, $9}')"
