#!/usr/bin/env bash
# Upgrade ProxCenter to a release, pinned by digest:  scripts/upgrade.sh 1.5.2
#  1. resolves the image digest for that tag from ghcr.io
#  2. vendors docker-compose.community.yml from the SAME git tag (shows the diff)
#  3. updates group_vars, then runs deploy (schema migrations run at container start)
# Take a backup first: scripts/backup.sh
. "$(dirname "$0")/lib.sh"
NEW="${1:?usage: upgrade.sh <version, e.g. 1.5.2>}"; NEW="${NEW#v}"
V="$PROJECT_DIR/ansible/group_vars/all/main.yml"; C="$PROJECT_DIR/ansible/files/docker-compose.yml"
TOKEN=$(curl -fsS "https://ghcr.io/token?scope=repository:adminsyspro/proxcenter-frontend:pull" | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
DIGEST=$(curl -fsSI -H "Authorization: Bearer $TOKEN" \
  -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json' \
  "https://ghcr.io/v2/adminsyspro/proxcenter-frontend/manifests/$NEW" | tr -d '\r' | awk -F': ' 'tolower($1)=="docker-content-digest"{print $2}')
[ -n "$DIGEST" ] || die "No image proxcenter-frontend:$NEW on ghcr.io"
info "proxcenter-frontend:$NEW = $DIGEST"
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
curl -fsSL "https://raw.githubusercontent.com/adminsyspro/proxcenter-ui/v$NEW/docker-compose.community.yml" -o "$TMP" || die "No compose file at tag v$NEW"
if ! diff -q "$C" "$TMP" >/dev/null; then echo "--- compose file changes:"; diff -u "$C" "$TMP" || true; read -rp "Accept these compose changes? [y/N] " a; [ "$a" = y ] || die "aborted"; cp "$TMP" "$C"; fi
sed -i -E "s|^proxcenter_version: .*|proxcenter_version: \"$NEW\"|; s|^proxcenter_image_digest: .*|proxcenter_image_digest: \"$DIGEST\"|" "$V"
grep -E '^proxcenter_(version|image_digest):' "$V"
"$(dirname "$0")/deploy.sh"
