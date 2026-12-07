# 4. Publishing through Pangolin

`*.mgmt.alshowto.com` already resolves (publicly) to the Pangolin server, so
`proxcenter.mgmt.alshowto.com` needs no DNS change. ProxCenter's `NEXTAUTH_URL` and
`APP_URL` are already set to `https://proxcenter.mgmt.alshowto.com`, and its
self-signed certificate is issued for that name.

## Network path
Traffic reaches the VM from the newt site connector at **192.168.7.110** (on the
mgmt VLAN, so no firewall hop). If your newt sits on another VLAN, allow it to reach
192.168.7.30 on TCP 443. Nothing else needs
to reach the VM except your admin workstation (443, and 22 for Ansible).

## Resource (Pangolin dashboard)
1. **Resources → Add Resource → HTTP**, name `ProxCenter`, domain `mgmt.alshowto.com`,
   subdomain `proxcenter`.
2. **Target**: site = the mgmt site (newt on 192.168.7.110), method **https** (**not** the default
   http: plain HTTP to port 443 gives **502 Bad Gateway**),
   IP `192.168.7.30`, port `443`.
3. **Authentication**: keep **Platform SSO on** and restrict it to your user/role.
   ProxCenter controls the whole cluster, so its own login shouldn't be the only door
   on the internet. Optionally add a rule **Bypass Auth** for path `api/health` so
   monitoring can reach the health check.
4. Save, then open `https://proxcenter.mgmt.alshowto.com`: Pangolin SSO first, then
   ProxCenter's login.

## Tested behaviour
- **Self-signed certificate**: with method `https`, Pangolin accepted ProxCenter's
  self-signed certificate (tested 2026-12-06): `/api/health` 200, `/` → 308 `/home`.
- **502 Bad Gateway** right after adding the resource: the target method was `http`.
  A capture on the VM showed readable HTTP headers arriving on port 443. Switch it to `https`.
- Consoles (noVNC/SPICE) use WebSockets; test one after publishing.
- Turn **Pangolin authentication** back on after testing. Without it, ProxCenter's login is
  the only thing between the internet and your cluster.

## Automating it later
Pangolin has an Integration API (`enable_integration_api: true` in `config.yml`;
Organization → API Keys). The documented calls: `PUT /org/{orgId}/public-resource`,
`PUT /public-resource/{id}/target` (`method: "https"`), `POST /public-resource/{id}/roles/add`.
With a key in the vault, this can become an Ansible task.
