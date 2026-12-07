# 4. Publishing through Pangolin

`*.mgmt.alshowto.com` already resolves (publicly) to the Pangolin server, so
`proxcenter.mgmt.alshowto.com` needs no DNS change. ProxCenter's `NEXTAUTH_URL` and
`APP_URL` are already set to `https://proxcenter.mgmt.alshowto.com`, and its
self-signed certificate is issued for that name.

## Network path
newt (site connector) on **192.168.0.250** → **192.168.7.30:443**. Allow that in
OPNsense: source 192.168.0.250, destination 192.168.7.30, TCP 443. Nothing else needs
to reach the VM except your admin workstation (443, and 22 for Ansible).

## Resource (Pangolin dashboard)
1. **Resources → Add Resource → HTTP**, name `ProxCenter`, domain `mgmt.alshowto.com`,
   subdomain `proxcenter`.
2. **Target**: site = the LAN site (newt on 192.168.0.250), method **https**,
   IP `192.168.7.30`, port `443`.
3. **Authentication**: keep **Platform SSO on** and restrict it to your user/role.
   ProxCenter controls the whole cluster, so its own login shouldn't be the only door
   on the internet. Optionally add a rule **Bypass Auth** for path `api/health` so
   monitoring can reach the health check.
4. Save, then open `https://proxcenter.mgmt.alshowto.com`: Pangolin SSO first, then
   ProxCenter's login.

## Points to confirm on your instance
Pangolin's docs don't say whether an `https` target with a **self-signed**
certificate is verified or skipped. If the resource answers **502**:
- check the target's TLS settings in the dashboard (some versions offer TLS server name
  or skip-verify), or
- import a certificate Pangolin trusts into ProxCenter: Settings → HTTPS supports
  import and ACME (DNS-01 with RFC 2136/PowerDNS/acme-dns), so it can hold a real
  certificate for `proxcenter.mgmt.alshowto.com`.

Consoles (noVNC/SPICE) use WebSockets. Pangolin uses Traefik, which normally passes
them through, but its docs don't state it. Test a VM console after publishing.

## Automating it later
Pangolin has an Integration API (`enable_integration_api: true` in `config.yml`;
Organization → API Keys). The documented calls: `PUT /org/{orgId}/public-resource`,
`PUT /public-resource/{id}/target` (`method: "https"`), `POST /public-resource/{id}/roles/add`.
With a key in the vault, this can become an Ansible task.
