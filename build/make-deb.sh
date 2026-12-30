#!/usr/bin/env bash
# Builds the binux-desktop .deb (the thing that gets pushed to everyone as an update).
# Usage: build/make-deb.sh OUTPUT_DIR
# Env:   BINUX_REPO_URL   where Binux machines look for updates, e.g. https://you.github.io/repo/apt
#        BINUX_PUBKEY     (optional) public signing key file; without it the repo is used unsigned
#        BINUX_VERSION    (optional) defaults to the current UTC time, so every build is newer than the last
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:?usage: make-deb.sh OUTPUT_DIR}"
VERSION="${BINUX_VERSION:-$(date -u +%Y.%m.%d.%H%M)}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -r "$ROOT/package/." "$STAGE/"
mkdir -p "$STAGE/usr/share/binux/assets"
cp -r "$ROOT/assets/." "$STAGE/usr/share/binux/assets/"
# not needed on users' machines
rm -rf "$STAGE/usr/share/binux/assets/prompt" "$STAGE/usr/share/binux/assets/make_assets.py" \
       "$STAGE/usr/share/binux/assets/bubber-original.png" "$STAGE/usr/share/binux/assets/__pycache__"

sed -i "s/@VERSION@/$VERSION/" "$STAGE/DEBIAN/control"
echo "$VERSION" > "$STAGE/usr/share/binux/version"

if [ -n "${BINUX_REPO_URL:-}" ]; then
  {
    echo "Types: deb"
    echo "URIs: $BINUX_REPO_URL"
    echo "Suites: stable"
    echo "Components: main"
    echo "Architectures: amd64"
    if [ -n "${BINUX_PUBKEY:-}" ] && [ -s "$BINUX_PUBKEY" ]; then
      cp "$BINUX_PUBKEY" "$STAGE/usr/share/binux/binux-archive.gpg"
      echo "Signed-By: /usr/share/keyrings/binux-archive.gpg"
    else
      echo "Trusted: yes"
    fi
  } > "$STAGE/usr/share/binux/binux.sources"
fi

find "$STAGE" -type d -exec chmod 755 {} +
# uploading through GitHub's website drops the "executable" flag, so set it here
chmod 755 "$STAGE/DEBIAN/postinst"
find "$STAGE/usr/lib/binux" "$STAGE/usr/bin" -maxdepth 1 -type f -exec chmod 755 {} +
mkdir -p "$OUT"
dpkg-deb --root-owner-group -Zxz --build "$STAGE" "$OUT/binux-desktop_${VERSION}_all.deb" >/dev/null
echo "built $OUT/binux-desktop_${VERSION}_all.deb"
