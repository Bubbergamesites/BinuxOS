#!/usr/bin/env bash
# Turns .deb files into a ready-to-host apt repository.
# Usage: build/make-apt-repo.sh DEB_DIR SITE_DIR      (env: BINUX_SIGN_DIR from prepare-signing.sh, APT_GPG_PASSPHRASE optional)
set -euo pipefail
DEBS="$(cd "${1:?usage: make-apt-repo.sh DEB_DIR SITE_DIR}" && pwd)"
mkdir -p "${2:?}"
SITE="$(cd "$2" && pwd)"   # full path, because the script changes folder below
APT="$SITE/apt"
mkdir -p "$APT/pool/main" "$APT/dists/stable/main/binary-amd64"
cp "$DEBS"/*.deb "$APT/pool/main/"
cd "$APT"
apt-ftparchive packages pool > dists/stable/main/binary-amd64/Packages
gzip -9kf dists/stable/main/binary-amd64/Packages
CONF="$(mktemp)"
cat > "$CONF" <<'CFG'
APT::FTPArchive::Release::Origin "Binux";
APT::FTPArchive::Release::Label "Binux";
APT::FTPArchive::Release::Suite "stable";
APT::FTPArchive::Release::Codename "stable";
APT::FTPArchive::Release::Architectures "amd64";
APT::FTPArchive::Release::Components "main";
APT::FTPArchive::Release::Description "Binux updates";
CFG
apt-ftparchive -c "$CONF" release dists/stable > dists/stable/Release.tmp
mv dists/stable/Release.tmp dists/stable/Release

if [ -n "${BINUX_SIGN_DIR:-}" ] && [ -s "${BINUX_SIGN_DIR}/keyid" ]; then
  export GNUPGHOME="$(cat "$BINUX_SIGN_DIR/gnupghome")"
  KEYID="$(cat "$BINUX_SIGN_DIR/keyid")"
  PASS=()
  [ -n "${APT_GPG_PASSPHRASE:-}" ] && PASS=(--passphrase "$APT_GPG_PASSPHRASE")
  gpg --batch --yes --pinentry-mode loopback "${PASS[@]}" --default-key "$KEYID" -abs -o dists/stable/Release.gpg dists/stable/Release
  gpg --batch --yes --pinentry-mode loopback "${PASS[@]}" --default-key "$KEYID" --clearsign -o dists/stable/InRelease dists/stable/Release
  cp "$BINUX_SIGN_DIR/binux-archive.gpg" "$SITE/binux-archive.gpg"
  echo "repository signed"
else
  echo "repository left unsigned"
fi
cat > "$SITE/index.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>Binux updates</title>
<body style="background:#0B0714;color:#F2EBFF;font:16px system-ui;padding:3rem">
<h1>Binux updates</h1><p>This is the update server for Binux. Nothing to see here. Binux updates itself from this address.</p></body>
HTML
echo "repository ready in $APT"
