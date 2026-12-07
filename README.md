# ProxCenter on Proxmox: Ansible, Vault, least privilege, verified TLS

Deploys [ProxCenter](https://github.com/adminsyspro/proxcenter-ui) Community Edition
(AGPL-3.0, a vCenter-style web console for Proxmox VE/PBS) as a VM **inside** the
Proxmox cluster it manages, then connects it to the cluster. Same approach as the
sibling [proxmox-cloudinit-templates](https://github.com/alpauna/proxmox-cloudinit-templates) project (which builds template 9131): Ansible over the Proxmox API,
shell scripts for every step, every secret in Ansible Vault, and a verify step.

```
                    Internet
                       │  https://proxcenter.mgmt.alshowto.com
               ┌───────▼────────┐
               │ Pangolin (VPS) │  TLS + Pangolin SSO in front
               └───────┬────────┘
                       │ WireGuard tunnel
              newt site connector @ 192.168.7.110 (mgmt VLAN)
                       │ https :443
 mgmt VLAN 7 ──────────▼──────────────────────────────────────────────
  VM 180 "proxcenter" 192.168.7.30  (clone of sealed template 9131)
   ├─ proxcenter-frontend  1.5.1@sha256:87a8…   :443 (own cert), :3000 loopback only
   └─ proxcenter-postgres  16-alpine@sha256:f2f9…   (internal network only)
                       │ https :8006, TLS VERIFIED (cluster CA), token proxcenter@pve!proxcenter
  pve3 192.168.7.13 … Proxmox VE 9.3 cluster
```

## What is different from `curl … | sudo bash`

| Upstream installer | This project |
|---|---|
| runs a remote script as root | Ansible tasks you can read; nothing piped to a shell |
| Docker repo key downloaded, fingerprint not checked | fingerprint `9DC8 5822 … 0EBF CD88` asserted before trusting it |
| compose file from the `main` branch, image `:latest` | compose file vendored from tag **v1.5.1**, images pinned **by digest** |
| secrets generated on the VM only | secrets generated into **Ansible Vault**: rebuildable, restorable |
| HTTP on port 80/3000 to the network | plain HTTP bound to **127.0.0.1** only; network sees HTTPS |
| first-run setup page open to anyone until used | `PROXCENTER_SETUP_TOKEN` (from the vault) guards it; admin created by Ansible |
| docs' quick start: `root@pam` token, "ignore TLS errors" on | dedicated `proxcenter@pve`, role without node-admin rights, **expiring** token, TLS **verified** |
| SSH host key trusted on first connect | host key read through the guest agent and **pinned** before the first SSH |

## Quick start

```bash
git clone https://github.com/alpauna/proxcenter-proxmox-ansible.git && cd proxcenter-proxmox-ansible
cp .env.example .env                 # PROXMOX_HOST / NODE / token id
scripts/02-vault-setup.sh            # vault password file + every secret, encrypted
scripts/01-fetch-pve-ca.sh root@pve3 # cluster CA so ProxCenter can verify Proxmox TLS
scripts/00-prereqs.sh
scripts/deploy.sh                    # VM, Docker, ProxCenter, admin, Proxmox connection (~6 min)
scripts/verify.sh                    # read-only end-to-end checks
scripts/show-admin-password.sh       # your login (from the vault)
```

Then publish it with Pangolin: [docs/04-pangolin.md](docs/04-pangolin.md).

Day 2: `scripts/backup.sh` (encrypted DB dump), `scripts/upgrade.sh 1.5.2` (digest-pinned),
`scripts/deploy.sh -e rotate_pve_token=true`, `scripts/destroy.sh`.

## Docs

1. [Architecture and security decisions](docs/01-architecture-and-security.md)
2. [Step by step, top to bottom](docs/02-step-by-step.md)
3. [Secrets in Ansible Vault](docs/03-secrets-vault.md)
4. [Publishing through Pangolin](docs/04-pangolin.md)
5. [Operations: verify, backup/restore, upgrade, rotate, remove](docs/05-operations.md)
6. [Failures hit and their workarounds](docs/06-failures-and-workarounds.md)

## Layout

| Path | What |
|---|---|
| `ansible/deploy-proxcenter.yml` | 2 plays: Proxmox (VM) → VM (Docker, ProxCenter, bootstrap) |
| `ansible/group_vars/all/main.yml` | every setting: VM, VLAN, IP, versions, digests, privileges |
| `ansible/group_vars/all/vault.yml` | **encrypted** secrets (not committed) |
| `ansible/tasks/pve_vm.yml` | clone template, VLAN 7, static IP, pin SSH host key via agent |
| `ansible/tasks/docker.yml` | Docker repo with fingerprint check, log rotation |
| `ansible/tasks/proxcenter.yml` | compose, `.env` from vault, CA override, pinned pull, health |
| `ansible/tasks/bootstrap.yml` | first admin, login, Proxmox token, TLS-verified connection |
| `ansible/tasks/pve_token.yml` | least-privilege role/user/ACL/expiring token |
| `ansible/files/docker-compose.yml` | upstream compose file at v1.5.1, unchanged |
| `scripts/` | numbered setup steps, deploy, verify, backup, upgrade, destroy |

## License

MIT, see [LICENSE](LICENSE). ProxCenter itself is AGPL-3.0 and is not included; this repo only deploys it.
