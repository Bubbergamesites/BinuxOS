#!/bin/bash
# Runs INSIDE the Kubuntu system image. Installs the Binux package, which does all the branding.
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C

echo "--- extra packages"
apt-get update || echo "WARN: apt update failed"
apt-get install -y --no-install-recommends fonts-inter papirus-icon-theme || echo "WARN: could not install fonts/icons"

echo "--- privacy and USB-persistence tools"
for pkg in gdisk exfatprogs torbrowser-launcher keepassxc mat2 ufw; do
  apt-get install -y --no-install-recommends "$pkg" || echo "WARN: could not install $pkg"
done

echo "--- remove crash reporters and usage statistics"
for pkg in whoopsie apport apport-gtk apport-symptoms popularity-contest ubuntu-report kubuntu-notification-helper; do
  if dpkg -s "$pkg" >/dev/null 2>&1; then apt-get purge -y "$pkg" || echo "WARN: could not remove $pkg"; fi
done

echo "--- firewall: block everything coming in"
if [ -f /etc/ufw/ufw.conf ]; then
  sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
  mkdir -p /etc/systemd/system/multi-user.target.wants
  ln -sf /usr/lib/systemd/system/ufw.service /etc/systemd/system/multi-user.target.wants/ufw.service
fi

echo "--- Binux package (theme, branding, update channel)"
apt-get install -y --no-install-recommends /tmp/binux-desktop.deb

echo "--- boot files"
update-initramfs -u -k all || true

echo "--- what the branding step reported"
BINUX_BRANDING_RUNNING= /usr/lib/binux/apply-branding

apt-get clean
echo "--- Binux customization finished"
