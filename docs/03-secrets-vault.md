# 3. Secrets in Ansible Vault

Every secret of this deployment lives in one encrypted file. The VM's `.env` is a
rendering of it, so the vault is the source of truth: you can destroy the VM and
redeploy, or restore a database dump onto a new VM, and every secret still matches.

| Vault variable | Used for | Notes |
|---|---|---|
| `vault_pve_token_id` / `vault_pve_token_secret` | the deploy: clone VM, create the service account | copied from DebianCloudInit's vault by `02-vault-setup.sh` |
| `vault_proxcenter_admin_password` | ProxCenter web login (`admin@mgmt.alshowto.com`) | 28 random chars; `scripts/show-admin-password.sh` |
| `vault_proxcenter_setup_token` | `x-setup-token` for the first-run endpoint | only matters until an admin exists |
| `vault_proxcenter_app_secret` | ProxCenter encrypts stored credentials (the Proxmox token) with it | **losing it makes saved connections unreadable** |
| `vault_proxcenter_nextauth_secret` | signs login sessions | rotating it logs everyone out |
| `vault_proxcenter_postgres_password` | database password | |

**Not** in the vault on purpose: ProxCenter's own Proxmox token
(`proxcenter@pve!proxcenter`). Ansible creates it and hands it straight to ProxCenter
(`no_log`), and ProxCenter stores it encrypted with `APP_SECRET`. It never lands on the
workstation. Rotate it with `scripts/deploy.sh -e rotate_pve_token=true`.

## Files
```
~/.config/ansible/proxcenter.vault-pass     0600, outside the repo -- back it up
ansible/ansible.cfg                         vault_password_file = that file
ansible/group_vars/all/vault.yml            $ANSIBLE_VAULT;1.1;AES256  (gitignored)
backups/*.sql.gz.vault                      DB dumps, encrypted with the same password
```

## Commands
```bash
cd ansible
ansible-vault view group_vars/all/vault.yml
ansible-vault edit group_vars/all/vault.yml     # then scripts/deploy.sh to push changes
ansible-vault rekey group_vars/all/vault.yml    # new vault password (also rekey backups/)
```

## Keeping secrets out of output
Every task that carries a secret (admin password, setup token, Proxmox token, login
cookies) has `no_log: true`. When one of those fails you get "output hidden". Debug
without un-hiding it: probe the same endpoint with an **invalid** body and look at
status codes only, or pipe the secret over SSH **stdin** into a one-off script that
prints only codes and cookie *names* ([06](06-failures-and-workarounds.md) #3–#5 show this).
