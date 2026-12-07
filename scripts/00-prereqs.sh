#!/usr/bin/env bash
# Step 0: control-node tools, the Ansible key, the cloud-init template and the API.
. "$(dirname "$0")/lib.sh"
for c in ansible-playbook ansible-vault curl python3 ssh openssl; do command -v "$c" >/dev/null && ok "$c" || die "$c missing"; done
python3 -c 'import yaml' && ok "python3-yaml" || die "sudo apt install python3-yaml"
[ -f "$HOME/.ssh/id_ed25519_pve_template" ] && ok "Ansible SSH key ~/.ssh/id_ed25519_pve_template" \
  || die "Ansible key missing: create it with DebianCloudInit scripts/01-ssh-keys.sh (the template trusts it)"
[ -f "$VAULT_FILE" ] || die "No vault yet: run scripts/02-vault-setup.sh"
v=$(pve GET /version | python3 -c 'import sys,json;print(json.load(sys.stdin)["data"]["version"])') || die "API token rejected"
ok "Proxmox VE $v reachable with ${PROXMOX_API_TOKEN_ID%%!*}!***"
[ -f "$PROJECT_DIR/ansible/files/pve-root-ca.pem" ] && ok "cluster CA present (TLS to Proxmox will be verified)" \
  || echo "  !  ansible/files/pve-root-ca.pem missing: run scripts/01-fetch-pve-ca.sh"
