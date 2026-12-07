#!/usr/bin/env bash
# Step 2: create the encrypted vault that holds EVERY secret of this deployment.
#   ~/.config/ansible/proxcenter.vault-pass   0600, outside the project, back it up
#   ansible/group_vars/all/vault.yml          AES-256, never committed
# Contents:
#   vault_pve_token_id / vault_pve_token_secret   Proxmox admin token used to deploy
#                                                 (copied from DebianCloudInit's vault or .env)
#   vault_proxcenter_admin_password               ProxCenter web login (random)
#   vault_proxcenter_setup_token                  guards the first-run setup endpoint
#   vault_proxcenter_app_secret / _nextauth_secret / _postgres_password
#                                                 ProxCenter's own secrets; keeping them here
#                                                 lets you rebuild the VM and restore backups
# Re-running never overwrites. Change a value with: ansible-vault edit ansible/group_vars/all/vault.yml
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASSFILE="$HOME/.config/ansible/proxcenter.vault-pass"
VAULT="$PROJECT_DIR/ansible/group_vars/all/vault.yml"
umask 077; mkdir -p "$(dirname "$PASSFILE")"
[ -s "$PASSFILE" ] || { openssl rand -base64 32 > "$PASSFILE"; echo "Created $PASSFILE -- back it up to your password manager"; }
chmod 600 "$PASSFILE"
[ -f "$VAULT" ] && { echo "Vault exists: $VAULT"; exit 0; }

# Proxmox admin token: from DebianCloudInit's vault if present, else .env
SIB="$PROJECT_DIR/../DebianCloudInit"
if [ -f "$SIB/ansible/group_vars/all/vault.yml" ] && [ -f "$HOME/.config/ansible/pve-template.vault-pass" ]; then
  SRC=$(ansible-vault view --vault-password-file "$HOME/.config/ansible/pve-template.vault-pass" "$SIB/ansible/group_vars/all/vault.yml")
  TID=$(printf '%s' "$SRC" | python3 -c 'import sys,yaml;print(yaml.safe_load(sys.stdin)["vault_pve_token_id"])')
  TSEC=$(printf '%s' "$SRC" | python3 -c 'import sys,yaml;print(yaml.safe_load(sys.stdin)["vault_pve_token_secret"])')
  unset SRC; echo "Proxmox token taken from DebianCloudInit vault"
else
  set -a; . "$PROJECT_DIR/.env"; set +a
  TID="${PROXMOX_API_TOKEN_ID:?}"; TSEC="${PROXMOX_API_TOKEN_SECRET:?put it in .env temporarily}"
fi
pw() { python3 -c 'import secrets,string;a=string.ascii_letters+string.digits;print("".join(secrets.choice(a) for _ in range(28)))'; }
TMP=$(mktemp); trap 'shred -u "$TMP" 2>/dev/null || rm -f "$TMP"' EXIT
cat > "$TMP" <<YML
---
vault_pve_token_id: "$TID"
vault_pve_token_secret: "$TSEC"
vault_proxcenter_admin_password: "$(pw)"
vault_proxcenter_setup_token: "$(openssl rand -hex 32)"
vault_proxcenter_app_secret: "$(openssl rand -hex 32)"
vault_proxcenter_nextauth_secret: "$(openssl rand -hex 32)"
vault_proxcenter_postgres_password: "$(openssl rand -hex 24)"
YML
ansible-vault encrypt --vault-password-file "$PASSFILE" --output "$VAULT" "$TMP" >/dev/null
echo "Encrypted $VAULT ($(head -1 "$VAULT"))"
echo "Admin login password:  ansible-vault view ansible/group_vars/all/vault.yml   (from ansible/)"
