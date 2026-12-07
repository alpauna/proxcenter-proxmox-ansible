# 6. Failures hit and their workarounds

Everything below happened on the real build (Proxmox VE 9.3.1, ProxCenter 1.5.1,
Debian 13 VM, 2026-12-06), or was found reading the upstream code. All are handled
in the playbook.

| # | Symptom | Cause | Workaround |
|---|---|---|---|
| 1 | (Found before running) the official install is `curl … \| sudo bash` | the script pulls the compose file from `main`, images as `:latest`, and doesn't check Docker's key fingerprint | Ansible does the same steps with the compose file vendored from tag v1.5.1, images pinned by digest, fingerprint asserted |
| 2 | (Found before running) ProxCenter's Proxmox connection defaults to **"Ignore TLS certificate errors"** | the PVE cluster uses its own CA, and ProxCenter has no CA field | mount `pve-root-ca.pem` and set `NODE_EXTRA_CA_CERTS` (Node.js adds it to the store ProxCenter's secure mode uses) |
| 3 | The CA can't be fetched without node access | the PVE API doesn't expose `pve-root-ca.pem`, and port 8006 sends only the leaf certificate (`openssl s_client -showcerts` shows one cert) | `scripts/01-fetch-pve-ca.sh` (scp, or paste from a node shell), which checks the live cert against it; the deploy skips the connection rather than going insecure |
| 4 | "Create the first admin" failed with output hidden | `no_log` (correctly) hides the body, which contains the password | probe with an empty body and no token: **HTTP 308**. Then read `Location:` |
| 5 | Every ProxCenter API call on `http://127.0.0.1:3000` returns **308 → https** | with `TLS_ENABLED=true`, only `/api/health` is served over HTTP; the health wait passed, then the API calls were redirected | call the API on `https://127.0.0.1:443`, trusting ProxCenter's own self-signed cert read from loopback (`ca_path`), so TLS stays verified |
| 6 | `Syntax Error while loading YAML … ca_path` | my own scripted edit inserted `ca_path` twice on nested tasks | fixed the edit; checked with `python3 -c 'yaml.safe_load(...)'` before re-running |
| 7 | "Session is authenticated" failed | `/api/v1/auth/me` is in ProxCenter's middleware allow-list but has **no route** (404) | use NextAuth's `/api/auth/session` and assert `user.role == super_admin` |
| 8 | Debugging the login showed **no cookies** in curl's jar | curl writes HttpOnly cookies as `#HttpOnly_…` lines, which my filter treated as comments | strip the prefix before reading names; the session cookies (`__Secure-next-auth.session-token`, `__Host-next-auth.csrf-token`) were there all along |
| 9 | Upstream sizing disagrees | the docs say 2 GB / 10 GB, the README 4 GB / 40 GB, and the installer warns below ~1.9 GB | follow the README "small" profile: 2 vCPU / 4 GB / 40 GB |
| 10 | Pangolin: unclear whether an `https` target with a self-signed cert is verified | not documented | tested: it is accepted, no extra settings needed |
| 11 | `[WARNING]: Module remote_tmp /root/.ansible/tmp did not exist` | first `become` on a fresh VM | harmless; Ansible creates it |
| 12 | Publishing the blog printed a PHP stack trace from `w3-total-cache/UsageStatistics_Source_AccessLog.php` | the W3 Total Cache plugin's `shutdown` hook fails under wp-cli (no web request/access log) | harmless: the post was created; re-running finds it by its meta marker and updates it (no duplicate) |
| 13 | Public URL gave **502 Bad Gateway** (ProxCenter logged nothing) | the Pangolin target method was `http` while the port was 443, so plain HTTP hit a TLS listener and was dropped | `tcpdump` on the VM showed ~300-byte cleartext requests (`Host:`, `X-Forwarded-Proto: https`) instead of TLS handshakes; set the target method to **https** |
| 14 | Wrong firewall advice in my first draft | I assumed the newt connector was 192.168.0.250; the capture showed it at 192.168.7.110 on the mgmt VLAN | docs fixed; check the source IP in a capture before writing firewall rules |

## Debugging tips
- Container logs: `ssh … debian@192.168.7.30 'sudo docker logs --tail 100 proxcenter-frontend'`
- Status without logging in: `curl -sk https://192.168.7.30/api/health`
- Check the Proxmox CA chain: `openssl verify -CAfile ansible/files/pve-root-ca.pem <(echo | openssl s_client -connect 192.168.7.13:8006 2>/dev/null | openssl x509)`
- What the service account can do: `pvesh get /access/permissions --userid proxcenter@pve --path /`
- Where proxied traffic comes from, and is it TLS? `sudo tcpdump -ni eth0 -A 'tcp port 443'` on the VM: readable headers mean the proxy is speaking HTTP to an HTTPS port
