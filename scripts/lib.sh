#!/usr/bin/env bash
# Shared helpers. Source me:  . "$(dirname "$0")/lib.sh"
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$PROJECT_DIR/.env}"
[ -f "$ENV_FILE" ] || { echo "Missing $ENV_FILE (copy .env.example)" >&2; exit 1; }
set -a; . "$ENV_FILE"; set +a
: "${PROXMOX_HOST:?set in .env}"
PROXMOX_NODE="${PROXMOX_NODE:-pve3}"
PVE_API="https://${PROXMOX_HOST}:8006/api2/json"
VAULT_FILE="$PROJECT_DIR/ansible/group_vars/all/vault.yml"
VAULT_PASS="${VAULT_PASS:-$HOME/.config/ansible/proxcenter.vault-pass}"

# vault_get <key>  -> prints the decrypted value (never echo it to logs)
vault_get() {
  ansible-vault view --vault-password-file "$VAULT_PASS" "$VAULT_FILE" \
    | python3 -c 'import sys,yaml; print(yaml.safe_load(sys.stdin)[sys.argv[1]])' "$1"
}
if [ -f "$VAULT_FILE" ] && [ -f "$VAULT_PASS" ]; then
  PROXMOX_API_TOKEN_ID="$(vault_get vault_pve_token_id)"
  PROXMOX_API_TOKEN_SECRET="$(vault_get vault_pve_token_secret)"
fi

pve() {   # pve METHOD /path [key=value ...]
  local method="$1" path="$2"; shift 2
  local args=(); for kv in "$@"; do args+=(--data-urlencode "$kv"); done
  curl -sSk --fail-with-body -X "$method" \
    -H "Authorization: PVEAPIToken=${PROXMOX_API_TOKEN_ID}=${PROXMOX_API_TOKEN_SECRET:?no token: run scripts/02-vault-setup.sh}" \
    "${args[@]}" "${PVE_API}${path}"
}
info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m OK\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mERR\033[0m %s\n' "$*" >&2; exit 1; }
