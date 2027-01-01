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

echo "--- apps"
# 32-bit support: many Windows programs and installers are still 32-bit
dpkg --add-architecture i386
apt-get update || echo "WARN: apt update failed"

MISSING=""
want() {   # install each app separately, so one bad package doesn't take the rest with it
  local pkg
  for pkg in "$@"; do
    apt-get install -y "$pkg" || { echo "::warning::could not install $pkg"; MISSING="$MISSING $pkg"; }
  done
}
# virtual machines
want virt-manager qemu-system-x86 qemu-utils libvirt-daemon-system ovmf swtpm swtpm-tools
# Windows programs
want wine wine64 wine32:i386 winetricks libgl1-mesa-dri:i386 mesa-vulkan-drivers mesa-vulkan-drivers:i386
# retro game emulator (no games included)
want retroarch retroarch-assets libretro-core-info libretro-nestopia libretro-snes9x libretro-gambatte libretro-mgba libretro-genesisplusgx libretro-beetle-psx
# music, video, pictures, recording, games, system snapshots
want strawberry vlc gimp obs-studio supertux timeshift
# app store with Flathub
want flatpak plasma-discover-backend-flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || echo "::warning::could not add Flathub"
echo "--- helpers for running Binux inside virtual machines"
want qemu-guest-agent spice-vdagent open-vm-tools-desktop virtualbox-guest-utils virtualbox-guest-x11
echo "apps that failed to install:${MISSING:- none}"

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
