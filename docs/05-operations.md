# 5. Operations

| Task | Command |
|---|---|
| health check, read-only | `scripts/verify.sh` |
| re-apply config (idempotent) | `scripts/deploy.sh` |
| admin login | `scripts/show-admin-password.sh` |
| encrypted DB backup | `scripts/backup.sh` → `backups/proxcenter-<date>.sql.gz.vault` |
| upgrade, digest-pinned | `scripts/backup.sh && scripts/upgrade.sh 1.5.2` |
| rotate the Proxmox token | `scripts/deploy.sh -e rotate_pve_token=true` |
| remove everything | `scripts/destroy.sh` (tag-guarded, asks for the VMID) |

## Upgrade
`scripts/upgrade.sh <version>`:
1. resolves `ghcr.io/adminsyspro/proxcenter-frontend:<version>` to its digest;
2. downloads `docker-compose.community.yml` from git tag `v<version>`, **shows the diff**,
   and asks before replacing the vendored copy;
3. writes the version and digest into `group_vars/all/main.yml` and runs the deploy.
   Database migrations run when the container starts.

Upstream notes: upgrading from 1.4.12 or older rehashes local passwords with argon2id
on next login (older versions can't read them back); SQLite support ended in 1.4.0.

## Backup and restore
The dump includes every table, including connections whose credentials are encrypted
with `APP_SECRET`. That's why the dump is vault-encrypted, and why `APP_SECRET` stays in
the vault: a restore onto a VM with a different secret can't decrypt them.

Restore onto a running deployment:
```bash
f=backups/proxcenter-YYYYMMDD-HHMMSS.sql.gz.vault
ansible-vault decrypt --vault-password-file ~/.config/ansible/proxcenter.vault-pass --output - "$f" \
 | ssh -i ~/.ssh/id_ed25519_pve_template -o UserKnownHostsFile=~/.ssh/known_hosts.proxcenter debian@192.168.7.30 \
   'gunzip | sudo docker exec -i proxcenter-postgres psql -U proxcenter -d proxcenter -q'
ssh … debian@192.168.7.30 'cd /opt/proxcenter && sudo docker compose restart frontend'
```
ProxCenter also has an in-app export (Settings → Configuration backup): one
AES-256-GCM file protected by a passphrase. Its passphrase belongs in the vault too
(`ansible-vault edit`).

## Token expiry
The Proxmox token expires after `pve_proxcenter_token_days` (365). `scripts/verify.sh`
prints the days left. Rotate before then; the deploy updates the connection in place.

## Removing it
`scripts/destroy.sh` stops and purges VM 180 and deletes `proxcenter@pve` (and with it
the token), but only if the VM carries the `proxcenter` tag. The vault and backups stay,
so a later `scripts/deploy.sh` rebuilds it with the same secrets.
