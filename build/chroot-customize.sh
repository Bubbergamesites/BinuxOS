#!/bin/bash
# Runs INSIDE the Kubuntu system image. Installs the Binux package, which does all the branding.
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C

echo "--- extra packages"
apt-get update || echo "WARN: apt update failed"
apt-get install -y --no-install-recommends fonts-inter papirus-icon-theme || echo "WARN: could not install fonts/icons"

echo "--- Binux package (theme, branding, update channel)"
apt-get install -y --no-install-recommends /tmp/binux-desktop.deb

echo "--- boot files"
update-initramfs -u -k all || true

echo "--- what the branding step reported"
BINUX_BRANDING_RUNNING= /usr/lib/binux/apply-branding

apt-get clean
echo "--- Binux customization finished"
