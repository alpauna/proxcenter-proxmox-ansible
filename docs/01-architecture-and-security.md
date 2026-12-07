# 1. Architecture and security decisions

## What ProxCenter is

A self-hosted web console for Proxmox VE and Proxmox Backup Server in the spirit of
VMware vCenter: multi-cluster inventory, dashboards, consoles (noVNC/SPICE), storage
and Ceph views, PBS management, topology, cloud-init templates, IPAM, firewall
rules, events and audit log. Community Edition is free (AGPL-3.0). Enterprise adds
DRS, cross-cluster and ESXi/Hyper-V migration, rolling updates, CVE scanning, RBAC
with LDAP/OIDC and more. It talks to Proxmox **only through the API** (plus optional
SSH for a few Enterprise features). Nothing is installed on the hypervisors.

Stack: one Next.js container (`proxcenter-frontend`) and PostgreSQL 16, via Docker Compose.

## Where it runs

| Choice | Why |
|---|---|
| VM 180 cloned from template **9131** (DebianCloudInit) | sealed image: unique machine-id/host keys, guest agent, keys-only SSH |
| 2 vCPU / 4 GB / 40 GB | upstream README "small" sizing (up to 50 nodes). The docs say 2 GB/10 GB minimum, the README 4 GB/40 GB; we use the README |
| **mgmt VLAN 7**, 192.168.7.30/24 | a management tool belongs on the management network, next to the nodes' API |
| `onboot: 1` | comes back after a node reboot |
| public URL `proxcenter.mgmt.alshowto.com` via Pangolin | TLS and SSO at the edge; `*.mgmt` already resolves to Pangolin |

A management plane that lives *inside* the cluster it manages has one catch: if the
cluster is down, so is ProxCenter. The Proxmox web UI on each node stays the fallback.

## Security decisions

1. **No `curl | sudo bash`.** The upstream installer was read in full; Ansible does the
   same steps visibly, with versions pinned.
2. **Docker repository key fingerprint asserted**:
   `9DC8 5822 9FC7 DD38 854A E2D8 8D81 803C 0EBF CD88`.
3. **Images pinned by tag and digest** (`1.5.1@sha256:…`, `postgres:16-alpine@sha256:…`).
   `:latest` can change under you; a digest can't. `scripts/upgrade.sh` re-resolves it.
4. **Compose file vendored** from git tag v1.5.1 instead of `main`.
5. **All secrets in Ansible Vault** ([03](03-secrets-vault.md)), rendered to
   `/opt/proxcenter/.env` (0600 root).
6. **First-run setup protected**: ProxCenter's setup endpoint is unauthenticated until
   an admin exists. `PROXCENTER_SETUP_TOKEN` (from the vault) turns it into a shared
   secret, and Ansible creates the admin immediately.
7. **Plain HTTP on loopback only** (`HTTP_BIND=127.0.0.1:3000`); the LAN sees HTTPS on 443.
8. **Least-privilege Proxmox account** `proxcenter@pve` (no password, token only), role
   `ProxCenter`:
   `VM.Audit VM.PowerMgmt VM.Console VM.Clone VM.Allocate VM.Migrate VM.Backup VM.Snapshot
   VM.Snapshot.Rollback VM.GuestAgent.Audit VM.Config.{CDROM,CPU,Cloudinit,Disk,HWType,Memory,Network,Options}
   Datastore.Audit Datastore.AllocateSpace Sys.Audit Pool.Audit SDN.Audit SDN.Use`.
   **Not** granted: `Sys.Modify` (node packages/network), `Sys.PowerMgmt` (node reboot),
   `Sys.Incoming` (cross-cluster), `Permissions.Modify`. A few features (node updates,
   node reboot) will show permission errors. That is intended.
9. **Expiring token** (365 days); rotation is one command and updates ProxCenter in place.
10. **TLS to Proxmox verified.** ProxCenter's connection form defaults to "ignore TLS
    errors". Here the cluster CA is mounted into the container and `NODE_EXTRA_CA_CERTS`
    points Node.js at it, so the connection is created with `insecureTLS=false`.
11. **SSH host key pinned via the guest agent**: before the first SSH, Ansible reads
    `/etc/ssh/ssh_host_ed25519_key.pub` through the authenticated Proxmox API and writes
    `~/.ssh/known_hosts.proxcenter`; SSH then runs with `StrictHostKeyChecking=yes`.
12. **No SSH from ProxCenter to the nodes.** It's optional, and only needed for Enterprise
    features. Not configured.
13. **Pangolin SSO in front** of the public URL, in addition to ProxCenter's own login.
