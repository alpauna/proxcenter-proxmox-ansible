# 2. Step by step, top to bottom

Prerequisite: the sealed template from DebianCloudInit (VMID 9131) and its Ansible
key `~/.ssh/id_ed25519_pve_template`, which every clone trusts.

## 0. Project and settings
```bash
cd ~/Claude/ProxCenter
cp .env.example .env        # PROXMOX_HOST, PROXMOX_NODE, PROXMOX_API_TOKEN_ID
$EDITOR ansible/group_vars/all/main.yml   # VMID, VLAN, IP, public URL, admin email
```

## 1. Vault (all secrets)
```bash
scripts/02-vault-setup.sh
```
Creates `~/.config/ansible/proxcenter.vault-pass` (0600, back it up) and
`ansible/group_vars/all/vault.yml`. Details: [03](03-secrets-vault.md).

## 2. Proxmox cluster CA
```bash
scripts/01-fetch-pve-ca.sh root@pve3      # or paste /etc/pve/pve-root-ca.pem from a node shell
```
The script checks that the live certificate on port 8006 verifies against the file.
Why it's needed: the API doesn't expose the CA, and the server sends only its leaf
certificate. Without it the deploy still runs but **skips** the Proxmox connection.
It never falls back to "ignore TLS errors" on its own.

## 3. Check
```bash
scripts/00-prereqs.sh
```

## 4. Deploy
```bash
scripts/deploy.sh
```
What happens (`ansible/deploy-proxcenter.yml`):

| # | Where | Step |
|---|---|---|
| 1 | API | refuse if VMID 180 exists without the `proxcenter` tag; ping-check 192.168.7.30 |
| 2 | API | full clone 9131 → 180, 2c/4G, `net0 … tag=7`, static IP, DNS, tags, `onboot`, disk 40G, start |
| 3 | API | wait for the guest agent and `cloud-init status --wait`; read the SSH host key via the agent; pin it |
| 4 | VM | Docker CE from download.docker.com: key fingerprint asserted, deb822 source, log rotation |
| 5 | VM | `/opt/proxcenter`: vendored compose, `.env` from the vault (0600), CA + override |
| 6 | VM | create external volumes, chown `proxcenter_data` to uid 1001, pull pinned images, `up -d`, wait `/api/health` |
| 7 | VM | save ProxCenter's self-signed cert from loopback, create first admin (setup token), log in (NextAuth credentials) |
| 8 | API | role `ProxCenter`, user `proxcenter@pve`, ACL `/`, new token (365 d), `no_log` |
| 9 | VM | `POST /api/v1/connections` `{type: pve, baseUrl, insecureTLS: false, apiToken}` |

Re-running is safe: existing VM, admin and connection are detected and kept.

## 5. Verify
```bash
scripts/verify.sh
```
Checks: VM running on VLAN 7; service account has none of the node-admin privileges;
both containers healthy; the frontend runs **the pinned digest**; port 3000 on loopback
only; `.env` 0600; HTTPS health; the connection exists with `insecureTLS=False`.

## 6. Log in, then publish
```bash
scripts/show-admin-password.sh
```
Open `https://192.168.7.30` (self-signed certificate for now), then set up Pangolin: [04](04-pangolin.md).
