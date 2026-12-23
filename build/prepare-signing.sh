#!/usr/bin/env bash
# Optional. If the secret APT_GPG_PRIVATE_KEY exists, imports it and writes the public key to DIR/binux-archive.gpg.
# Usage: build/prepare-signing.sh DIR     (env: APT_GPG_PRIVATE_KEY)
set -euo pipefail
DIR="${1:?usage: prepare-signing.sh DIR}"
mkdir -p "$DIR"
if [ -z "${APT_GPG_PRIVATE_KEY:-}" ]; then
  echo "No signing key set: the update repository will be unsigned (still served over HTTPS)."
  exit 0
fi
export GNUPGHOME="$(mktemp -d)"; chmod 700 "$GNUPGHOME"
echo "$APT_GPG_PRIVATE_KEY" | gpg --batch --import
KEYID="$(gpg --batch --list-secret-keys --with-colons | awk -F: '/^fpr:/ {print $10; exit}')"
gpg --batch --export "$KEYID" > "$DIR/binux-archive.gpg"
echo "$KEYID" > "$DIR/keyid"
echo "$GNUPGHOME" > "$DIR/gnupghome"
echo "Signing key ready ($KEYID)."
