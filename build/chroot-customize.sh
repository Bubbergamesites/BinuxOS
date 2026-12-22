#!/bin/bash
# Runs INSIDE the Kubuntu system image. Turns it into Binux.
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C
A=/tmp/binux-assets

echo "--- extra packages"
apt-get update || echo "WARN: apt update failed"
apt-get install -y --no-install-recommends fonts-inter papirus-icon-theme || echo "WARN: could not install fonts/icons"

echo "--- os-release (what 'About this system' shows)"
OSR=/usr/lib/os-release
sed -i -e 's/^NAME=.*/NAME="Binux"/' \
       -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Binux"/' \
       -e 's/^ID=.*/ID=binux/' \
       -e 's/^ID_LIKE=.*/ID_LIKE="ubuntu debian"/' $OSR
grep -q '^ID_LIKE=' $OSR || echo 'ID_LIKE="ubuntu debian"' >> $OSR
sed -i '/^LOGO=/d' $OSR; echo 'LOGO=binux' >> $OSR
sed -i 's/^DISTRIB_DESCRIPTION=.*/DISTRIB_DESCRIPTION="Binux"/' /etc/lsb-release || true

echo "--- logo icons"
install -Dm644 $A/binux.svg /usr/share/icons/hicolor/scalable/apps/binux.svg
for s in 16 22 32 48 64 128 256 512; do
  install -Dm644 $A/bubber-$s.png /usr/share/icons/hicolor/${s}x${s}/apps/binux.png
done
install -Dm644 $A/bubber-256.png /usr/share/pixmaps/binux.png
gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true

echo "--- wallpaper"
W=/usr/share/wallpapers/Binux
mkdir -p $W/contents/images
cp $A/wallpaper/3840x2160.jpg $A/wallpaper/1920x1080.jpg $W/contents/images/
install -Dm644 $A/wallpaper/preview.jpg $W/contents/screenshot.jpg
cat > $W/metadata.json <<'JSON'
{"KPlugin": {"Id": "Binux", "Name": "Binux", "Authors": [{"Name": "Binux"}], "License": "CC-BY-SA-4.0"}}
JSON

echo "--- colours, fonts, glass effects (system-wide defaults)"
install -Dm644 $A/Binux.colors /usr/share/color-schemes/Binux.colors
cp $A/Binux.colors /etc/xdg/kdeglobals
if dpkg -s fonts-inter >/dev/null 2>&1; then
  sed -i '/^\[General\]/a font=Inter,10,-1,5,50,0,0,0,0,0\nmenuFont=Inter,10,-1,5,50,0,0,0,0,0\ntoolBarFont=Inter,9,-1,5,50,0,0,0,0,0' /etc/xdg/kdeglobals
fi
printf '\n[KDE]\nwidgetStyle=Breeze\n' >> /etc/xdg/kdeglobals
if [ -d /usr/share/icons/Papirus-Dark ]; then printf '\n[Icons]\nTheme=Papirus-Dark\n' >> /etc/xdg/kdeglobals; fi
cat >> /etc/xdg/kwinrc <<'KWIN'

[Plugins]
blurEnabled=true
contrastEnabled=true
slidingpopupsEnabled=true

[Effect-blur]
BlurStrength=8
NoiseStrength=3
KWIN

echo "--- Konsole (translucent, blurred, purple)"
install -Dm644 $A/Binux.colorscheme /usr/share/konsole/Binux.colorscheme
install -Dm644 $A/Binux.profile /usr/share/konsole/Binux.profile
printf '[Desktop Entry]\nDefaultProfile=Binux.profile\n' > /etc/xdg/konsolerc

echo "--- login screen (SDDM)"
mkdir -p /etc/sddm.conf.d /usr/share/sddm/themes/breeze
printf '[Theme]\nCurrent=breeze\n' > /etc/sddm.conf.d/zz-binux.conf
printf '[General]\nbackground=/usr/share/wallpapers/Binux/contents/images/3840x2160.jpg\ntype=image\n' > /usr/share/sddm/themes/breeze/theme.conf.user

echo "--- boot splash (Plymouth)"
T=/usr/share/plymouth/themes/binux
mkdir -p $T
cp $A/plymouth/binux.plymouth $A/plymouth/binux.script $A/plymouth/bubber.png $T/
update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth $T/binux.plymouth 200
update-alternatives --set default.plymouth $T/binux.plymouth
update-initramfs -u -k all

echo "--- bootloader name for installed systems"
mkdir -p /etc/default/grub.d
echo 'GRUB_DISTRIBUTOR="Binux"' > /etc/default/grub.d/binux.cfg

echo "--- installer branding (best effort)"
(
  for d in /usr/share/calamares/branding/* /etc/calamares/branding/*; do
    [ -f "$d/branding.desc" ] || continue
    sed -i -E 's/^(\s*(productName|shortProductName|bootloaderEntryName):\s*).*/\1Binux/' "$d/branding.desc"
    sed -i -E '/^\s*(versionedName|shortVersionedName):/ s/Kubuntu/Binux/g' "$d/branding.desc"
    for key in productLogo productIcon; do
      f="$(grep -E "^\s*$key:" "$d/branding.desc" | head -n1 | sed -E 's/^[^:]*:\s*"?([^"]*)"?.*/\1/' || true)"
      case "$f" in *.png) cp $A/bubber-256.png "$d/$f" ;; esac
    done
    cp $A/bubber-256.png "$d/binux-logo.png"
    # the big picture on the installer's first page
    cp $A/calamares/welcome.png "$d/welcome.png"
    [ -f "$d/welcome-oem.png" ] && cp $A/calamares/welcome.png "$d/welcome-oem.png"
    # swap the Kubuntu slideshow for ours (ours needs slideshow API 2)
    show="$(grep -E '^\s*slideshow:' "$d/branding.desc" | head -n1 | sed -E 's/^[^:]*:\s*"?([^"]*)"?.*/\1/' || true)"
    if [ -n "$show" ]; then
      cp $A/calamares/show.qml "$d/$show"
      sed -i -E 's/^(\s*slideshowAPI:\s*).*/\12/' "$d/branding.desc"
    fi
  done
) || echo "WARN: installer branding skipped"

echo "--- installer launcher name and icon"
(
  grep -rl "Kubuntu" /usr/share/applications /etc/skel /etc/xdg/autostart /usr/share/calamares 2>/dev/null | grep '\.desktop$' | while read -r f; do
    sed -i -E '/^(Name|GenericName|Comment)(\[[^]]*\])?=/ s/Kubuntu/Binux/g' "$f"
    if grep -qiE '^Exec=.*(calamares|ubiquity|install)' "$f"; then sed -i 's/^Icon=.*/Icon=binux/' "$f"; fi
  done
) || echo "WARN: launcher rename skipped"

echo "--- start button icon (replace every 'start here' icon)"
(
  find /usr/share/icons /usr/share/pixmaps \( -type f -o -type l \) -name 'start-here*' 2>/dev/null | while read -r f; do
    case "$f" in
      *.svg)  cp -f --remove-destination $A/binux.svg "$f" ;;
      *.svgz) gzip -c $A/binux.svg > "$f.tmp" && mv -f "$f.tmp" "$f" ;;
      *.png)
        sz="$(echo "$f" | grep -oE '/[0-9]+x[0-9]+/' | head -n1 | tr -d '/' | cut -dx -f1 || true)"
        src="$A/bubber-${sz}.png"; [ -f "$src" ] || src="$A/bubber-256.png"
        cp -f --remove-destination "$src" "$f" ;;
    esac
  done
  find /usr/share/icons -maxdepth 2 -name 'icon-theme.cache' -delete
) || echo "WARN: start icon swap skipped"

echo "--- login splash screen"
S=/usr/share/plasma/look-and-feel/org.binux.splash
mkdir -p $S/contents/splash/images /etc/skel/.config
cp $A/splash/Splash.qml $S/contents/splash/Splash.qml
cp $A/bubber-256.png $S/contents/splash/images/bubber.png
cp $A/splash/metadata.json $S/metadata.json
printf '[KSplash]\nEngine=KSplashQML\nTheme=org.binux.splash\n' > /etc/xdg/ksplashrc
cp /etc/xdg/ksplashrc /etc/skel/.config/ksplashrc

echo "--- first-login script (start button icon, wallpaper, panel)"
cat > /usr/local/bin/binux-firstrun <<'FIRSTRUN'
#!/bin/bash
FLAG="$HOME/.config/binux-firstrun-done"
[ -e "$FLAG" ] && exit 0
call() { gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript "$1"; }
for i in $(seq 1 40); do call 'print(1)' >/dev/null 2>&1 && break; sleep 2; done
sleep 3
WALL=/usr/share/wallpapers/Binux/contents/images/3840x2160.jpg
command -v plasma-apply-wallpaperimage >/dev/null && plasma-apply-wallpaperimage "$WALL"
JS='var all = panels(); for (var i = 0; i < all.length; i++) { var p = all[i]; try { p.floating = true; } catch (e) {} try { p.currentConfigGroup = ["General"]; p.writeConfig("panelOpacity", 2); p.reloadConfig(); } catch (e) {} var ws = p.widgets(); for (var j = 0; j < ws.length; j++) { var w = ws[j]; if (w.type.indexOf("org.kde.plasma.kickoff") === 0 || w.type.indexOf("org.kde.plasma.kicker") === 0 || w.type.indexOf("org.kde.plasma.kickerdash") === 0) { w.currentConfigGroup = ["General"]; w.writeConfig("icon", "binux"); w.reloadConfig(); } } }'
call "$JS" >/dev/null 2>&1
mkdir -p "$HOME/.config" && touch "$FLAG"
FIRSTRUN
chmod +x /usr/local/bin/binux-firstrun
cat > /etc/xdg/autostart/binux-firstrun.desktop <<'DESK'
[Desktop Entry]
Type=Application
Name=Binux first run
Exec=/usr/local/bin/binux-firstrun
OnlyShowIn=KDE;
NoDisplay=true
DESK

apt-get clean
echo "--- Binux customization finished"
