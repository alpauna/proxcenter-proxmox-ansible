#!/usr/bin/env bash
# Remove the ProxCenter VM and its Proxmox service account. Refuses unless the
# VM carries the "proxcenter" tag. Asks for confirmation. Backups stay local.
. "$(dirname "$0")/lib.sh"
V="$PROJECT_DIR/ansible/group_vars/all/main.yml"
ID=$(grep -E '^vm_id:' "$V" | awk '{print $2}'); U=$(grep -E '^pve_proxcenter_user:' "$V" | cut -d'"' -f2)
cfg=$(pve GET "/nodes/$PROXMOX_NODE/qemu/$ID/config") || die "VM $ID not found"
echo "$cfg" | grep -q '"tags":"[^"]*proxcenter' || die "VM $ID is not tagged proxcenter -- refusing"
read -rp "Destroy VM $ID and Proxmox user $U? Type the VMID to confirm: " a; [ "$a" = "$ID" ] || die "aborted"
pve POST "/nodes/$PROXMOX_NODE/qemu/$ID/status/stop" >/dev/null || true; sleep 10
pve DELETE "/nodes/$PROXMOX_NODE/qemu/$ID?purge=1&destroy-unreferenced-disks=1" >/dev/null
pve DELETE "/access/users/$U" >/dev/null || true
rm -f "$HOME/.ssh/known_hosts.proxcenter"
ok "VM $ID and $U removed. The vault still holds the secrets (reuse them to redeploy)."
