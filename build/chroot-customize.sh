#!/bin/bash
# Runs INSIDE the Kubuntu system image. Installs the Binux package, which does all the branding.
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C

echo "--- extra packages"
apt-get update || echo "WARN: apt update failed"
apt-get install -y --no-install-recommends fonts-inter papirus-icon-theme || echo "WARN: could not install fonts/icons"

echo "--- Binux package (theme, branding, update channel)"
apt-get install -y --no-install-recommends /tmp/binux-desktop.deb

echo "--- live USB password"
# Runs only when booted from the USB (the installer's own password choice is never touched).
cat > /usr/local/sbin/binux-live-password <<'PW'
#!/bin/sh
# the live user is the only account with a home folder under /home
awk -F: '$3>=999 && $3<60000 && $6 ~ /^\/home\// {print $1}' /etc/passwd | while read -r u; do
  echo "$u:binux" | chpasswd
done
PW
chmod 755 /usr/local/sbin/binux-live-password
cat > /etc/systemd/system/binux-live-password.service <<'UNIT'
[Unit]
Description=Set the Binux live USB password
ConditionPathExists=/cdrom/casper/filesystem.squashfs
Before=display-manager.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/binux-live-password

[Install]
WantedBy=multi-user.target
UNIT
systemctl enable binux-live-password.service

echo "--- boot files"
update-initramfs -u -k all || true

echo "--- what the branding step reported"
BINUX_BRANDING_RUNNING= /usr/lib/binux/apply-branding

apt-get clean
echo "--- Binux customization finished"
