#!/usr/bin/env bash
# Print the ProxCenter admin login from the vault (to your terminal only).
. "$(dirname "$0")/lib.sh"
echo "user:     $(grep -E '^proxcenter_admin_email:' "$PROJECT_DIR/ansible/group_vars/all/main.yml" | cut -d'"' -f2)"
echo "password: $(vault_get vault_proxcenter_admin_password)"
