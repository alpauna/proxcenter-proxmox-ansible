#!/usr/bin/env bash
# Verify the ProxCenter deployment end to end (read-only).
. "$(dirname "$0")/lib.sh"
V="$PROJECT_DIR/ansible/group_vars/all/main.yml"
get() { grep -E "^$1:" "$V" | head -1 | sed -E 's/^[^:]+: *"?([^"#]*)"?.*/\1/' | xargs; }
VMID=$(get vm_id); IP=$(get vm_ip); DIGEST=$(get proxcenter_image_digest); URL=$(get proxcenter_public_url)
PCUSER=$(get pve_proxcenter_user); CONN=$(get pve_connection_name)
S=(ssh -i "$HOME/.ssh/id_ed25519_pve_template" -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$HOME/.ssh/known_hosts.proxcenter" "debian@$IP")
fail=0; chk() { if eval "$2"; then ok "$1"; else printf '\033[1;31mFAIL\033[0m %s\n' "$1"; fail=1; fi; }

info "Proxmox"
st=$(pve GET "/nodes/$PROXMOX_NODE/qemu/$VMID/status/current" | python3 -c 'import sys,json;d=json.load(sys.stdin)["data"];print(d["status"],d.get("agent",0))')
chk "VM $VMID running ($st)" '[[ $st == running* ]]'
cfg=$(pve GET "/nodes/$PROXMOX_NODE/qemu/$VMID/config")
chk "VM on VLAN $(get vm_vlan)" 'echo "$cfg" | grep -q "tag=$(get vm_vlan)"'
perm=$(pve GET "/access/permissions?userid=$(python3 -c 'import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))' "$PCUSER")&path=/" | python3 -c 'import sys,json;d=json.load(sys.stdin)["data"].get("/",{});print(" ".join(sorted(k for k,v in d.items() if v)))')
chk "$PCUSER has no Sys.Modify / Sys.PowerMgmt / Permissions.Modify" '! echo "$perm" | grep -qE "Sys.Modify|Sys.PowerMgmt|Permissions.Modify"'
tok=$(pve GET "/access/users/$PCUSER/token" 2>/dev/null | python3 -c 'import sys,json,time;t=json.load(sys.stdin)["data"];print(" ".join(f"{x[\"tokenid\"]}:expires-in-{(x.get(\"expire\",0)-time.time())//86400:.0f}d" for x in t))' 2>/dev/null || true)
echo "     tokens: ${tok:-none yet}"

info "VM / containers"
out=$("${S[@]}" 'sudo docker ps --format "{{.Names}}|{{.Status}}"; sudo docker inspect proxcenter-frontend --format "{{.Image}}"; sudo docker image inspect $(sudo docker inspect proxcenter-frontend --format "{{.Image}}") --format "{{join .RepoDigests \" \"}}"; sudo ss -ltnH | awk "{print \$4}" | sort -u | tr "\n" " "; echo; sudo stat -c "%a %U" /opt/proxcenter/.env')
chk "frontend healthy" 'echo "$out" | grep -q "proxcenter-frontend|Up.*(healthy)"'
chk "postgres healthy" 'echo "$out" | grep -q "proxcenter-postgres|Up.*(healthy)"'
chk "frontend image is the pinned digest" 'echo "$out" | grep -q "$DIGEST"'
chk "port 3000 bound to loopback only" 'echo "$out" | grep -q "127.0.0.1:3000" && ! echo "$out" | grep -qE "(0.0.0.0|\*):3000"'
chk ".env is 0600 root" 'echo "$out" | grep -q "^600 root"'

info "HTTPS"
chk "https://$IP/api/health answers 200" '[ "$(curl -sk -o /dev/null -w "%{http_code}" "https://$IP/api/health")" = 200 ]'
cn=$(echo | openssl s_client -connect "$IP:443" -servername "${URL#https://}" 2>/dev/null | openssl x509 -noout -subject -enddate 2>/dev/null | tr '\n' ' ')
echo "     cert: $cn"
pub=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$URL/api/health" || true)
echo "     public $URL/api/health -> HTTP ${pub:-unreachable} (needs the Pangolin resource)"

info "ProxCenter -> Proxmox connection"
PW=$(vault_get vault_proxcenter_admin_password); EMAIL=$(get proxcenter_admin_email)
res=$(printf '%s\n' "$PW" | "${S[@]}" "read -r PW; B=https://127.0.0.1; J=\$(mktemp); sudo cat /opt/proxcenter/proxcenter-self.pem > \$J.pem
c=\$(curl -s --cacert \$J.pem -c \$J \$B/api/auth/csrf | python3 -c 'import sys,json;print(json.load(sys.stdin)[\"csrfToken\"])')
curl -s --cacert \$J.pem -b \$J -c \$J -o /dev/null -X POST --data-urlencode csrfToken=\$c --data-urlencode email=$EMAIL --data-urlencode \"password=\$PW\" --data-urlencode json=true \$B/api/auth/callback/credentials
curl -s --cacert \$J.pem -b \$J \$B/api/v1/connections?type=pve | python3 -c 'import sys,json;d=json.load(sys.stdin);d=d.get(\"data\",d);print(\" \".join(f\"{c[\"name\"]}:insecureTLS={c[\"insecureTLS\"]}:ceph={c.get(\"hasCeph\")}\" for c in d))'
rm -f \$J \$J.pem"); unset PW
echo "     connections: ${res:-none}"
chk "connection '$CONN' present" 'echo "$res" | grep -q "$CONN:"'
chk "connection verifies TLS (insecureTLS=False)" 'echo "$res" | grep -q "$CONN:insecureTLS=False"'
exit $fail
