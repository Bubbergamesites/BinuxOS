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
{"KPackageStructure": "Wallpaper/Images", "KPlugin": {"Id": "Binux", "Name": "Binux", "Authors": [{"Name": "Binux"}], "License": "CC-BY-SA-4.0"}}
JSON

echo "--- colours, fonts, glass effects (dark by default, system-wide and for every new user)"
install -Dm644 $A/Binux.colors /usr/share/color-schemes/Binux.colors
BK=/tmp/binux-kdeglobals
cp $A/Binux.colors $BK
if dpkg -s fonts-inter >/dev/null 2>&1; then
  sed -i '/^\[General\]/a font=Inter,10,-1,5,50,0,0,0,0,0\nmenuFont=Inter,10,-1,5,50,0,0,0,0,0\ntoolBarFont=Inter,9,-1,5,50,0,0,0,0,0' $BK
fi
printf '\n[KDE]\nwidgetStyle=Breeze\n' >> $BK
if [ -d /usr/share/icons/Papirus-Dark ]; then printf '\n[Icons]\nTheme=Papirus-Dark\n' >> $BK; fi
cat > /tmp/binux-kwinrc <<'KWIN'

[Plugins]
blurEnabled=true
contrastEnabled=true
slidingpopupsEnabled=true

[Effect-blur]
BlurStrength=8
NoiseStrength=3
KWIN
mkdir -p /etc/skel/.config
# appended last, so our values win over anything Kubuntu already set (its default look is light)
for dir in /etc/xdg /etc/skel/.config; do
  touch $dir/kdeglobals $dir/kwinrc $dir/plasmarc
  { echo; cat $BK; } >> $dir/kdeglobals
  cat /tmp/binux-kwinrc >> $dir/kwinrc
  printf '\n[Theme]\nname=breeze-dark\n' >> $dir/plasmarc
done
rm -f $BK /tmp/binux-kwinrc

echo "--- dark mode for GTK apps (Firefox, GIMP, ...)"
mkdir -p /etc/skel/.config/gtk-3.0 /etc/skel/.config/gtk-4.0
printf '[Settings]\ngtk-application-prefer-dark-theme=true\ngtk-theme-name=Breeze-Dark\ngtk-icon-theme-name=Papirus-Dark\n' > /etc/skel/.config/gtk-3.0/settings.ini
printf '[Settings]\ngtk-application-prefer-dark-theme=true\ngtk-icon-theme-name=Papirus-Dark\n' > /etc/skel/.config/gtk-4.0/settings.ini
printf 'gtk-theme-name="Breeze-Dark"\ngtk-icon-theme-name="Papirus-Dark"\n' > /etc/skel/.gtkrc-2.0

echo "--- user profile picture (Bubber)"
install -Dm644 $A/face.png /etc/skel/.face.icon
install -Dm644 $A/face.png /etc/skel/.face
install -Dm644 $A/face.png /usr/share/sddm/faces/.face.icon

echo "--- name shown on the text console"
sed -i 's/Ubuntu/Binux/g' /etc/issue /etc/issue.net 2>/dev/null || true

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
      if grep -qE '^\s*slideshowAPI:' "$d/branding.desc"; then
        sed -i -E 's/^(\s*slideshowAPI:\s*).*/\12/' "$d/branding.desc"
      else
        echo 'slideshowAPI: 2' >> "$d/branding.desc"
      fi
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

echo "--- app names without the K (menu and launchers)"
rename_app() {
  local f="/usr/share/applications/$1.desktop"
  [ -f "$f" ] || return 0
  # only the main [Desktop Entry] group: first Name= becomes the new name, translated Name[xx]= lines are dropped
  awk -v new="$2" 'BEGIN{g=0;done=0} /^\[/{g=($0=="[Desktop Entry]")} g && /^Name(\[[^]]*\])?=/{ if(!done){print "Name=" new; done=1}; next } {print}' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
  chmod 644 "$f"
}
rename_app org.kde.konsole "Terminal"
rename_app org.kde.kate "Text Editor"
rename_app org.kde.kwrite "Notepad"
rename_app org.kde.kcalc "Calculator"
rename_app org.kde.kmenuedit "Menu Editor"
rename_app org.kde.kinfocenter "System Info"
rename_app org.kde.kdeconnect.app "Phone Connect"
rename_app org.kde.kdeconnect-settings "Phone Connect Settings"
rename_app org.kde.kdeconnect.sms "Phone Messages"
rename_app org.kde.partitionmanager "Partition Manager"
rename_app org.kde.krfb "Desktop Sharing"
rename_app org.kde.krdc "Remote Desktop"
rename_app org.kde.ksystemlog "System Log"
rename_app org.kde.kcharselect "Character Map"
rename_app org.kde.kfind "Find Files"
rename_app org.kde.kdf "Disk Space"
rename_app org.kde.kolourpaint "Paint"
rename_app org.kde.kruler "Screen Ruler"
rename_app org.kde.kcolorchooser "Color Picker"
rename_app org.kde.kget "Download Manager"
rename_app org.kde.ktorrent "Torrents"
rename_app org.kde.kmousetool "Mouse Click Helper"
rename_app org.kde.kontact "Mail and Calendar"
rename_app org.kde.korganizer "Calendar"
rename_app org.kde.kmail2 "Mail"
rename_app org.kde.kaddressbook "Contacts"
rename_app org.kde.knotes "Sticky Notes"
rename_app org.kde.kdenlive "Video Editor"
rename_app org.kde.kleopatra "Certificates and Keys"
rename_app org.kde.kwalletmanager5 "Password Wallet"
rename_app org.kde.kwalletmanager "Password Wallet"
rename_app org.kde.kmahjongg "Mahjong"
rename_app org.kde.kpat "Solitaire"
rename_app org.kde.ksudoku "Sudoku"
rename_app org.kde.kmines "Minesweeper"
echo "    app names that still start with K (send me this list if any look wrong):"
grep -h '^Name=K[A-Za-z]' /usr/share/applications/*.desktop 2>/dev/null | sort -u || true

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
READY=0
for i in $(seq 1 40); do
  if call 'print(1)' >/dev/null 2>&1; then READY=1; break; fi
  sleep 2
done
[ "$READY" = 1 ] || exit 0
sleep 3
command -v plasma-apply-colorscheme >/dev/null && plasma-apply-colorscheme Binux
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
