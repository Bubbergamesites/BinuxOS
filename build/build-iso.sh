#!/usr/bin/env bash
# Builds Binux.iso: downloads Kubuntu, unpacks it, brands/themes it, and repacks it.
# Runs as root on a GitHub Actions Ubuntu runner.
set -euo pipefail

REL="${KUBUNTU_RELEASE:-24.04}"
BASE_URL="https://cdimage.ubuntu.com/kubuntu/releases/${REL}/release"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$ROOT/work"
OUT="$ROOT/out"
CH="$WORK/chroot"
ISO_DIR="$WORK/iso"

mkdir -p "$WORK" "$OUT"
cd "$WORK"

cleanup() {
  set +e
  for m in run dev/pts dev sys proc; do umount -lf "$CH/$m" 2>/dev/null; done
  umount -R -l "$WORK/ov" 2>/dev/null
  umount -lf "$WORK/mnt" 2>/dev/null
}
trap cleanup EXIT

# Compiles the Binux setup screen inside a temporary overlay of the system, then copies only the program back.
rebrand_setup_screen() {
  local OV="$WORK/ov"
  if [ ! -x "$CH/usr/bin/kubuntu-installer-prompt" ]; then
    echo "::error::setup screen program not found in this release, so the install warning cannot be added"; return 1
  fi
  mkdir -p "$OV" "$WORK/ov-upper" "$WORK/ov-work" || return 1
  mount -t overlay overlay -o "lowerdir=$CH,upperdir=$WORK/ov-upper,workdir=$WORK/ov-work" "$OV" || return 1
  mount --bind /dev "$OV/dev" && mount -t devpts devpts "$OV/dev/pts" && mount -t proc proc "$OV/proc" \
    && mount -t tmpfs tmpfs "$OV/run" || { umount -R -l "$OV" 2>/dev/null; return 1; }
  rm -f "$OV/etc/resolv.conf"; echo 'nameserver 1.1.1.1' > "$OV/etc/resolv.conf"
  mkdir -p "$OV/tmp"
  cp -r "$ROOT/assets/prompt" "$OV/tmp/binux-prompt" && cp "$ROOT/build/rebuild-prompt.sh" "$ROOT/build/patch-prompt.py" "$OV/tmp/" || { umount -R -l "$OV" 2>/dev/null; return 1; }
  if chroot "$OV" /bin/bash /tmp/rebuild-prompt.sh && [ -x "$OV/tmp/src/out/kubuntu-installer-prompt" ]; then
    install -m755 "$OV/tmp/src/out/kubuntu-installer-prompt" "$CH/usr/bin/kubuntu-installer-prompt"
    echo "    setup screen rebuilt"
    local rc=0
  else
    echo "::error::could not rebuild the setup screen"
    local rc=1
  fi
  umount -R -l "$OV" 2>/dev/null
  rm -rf "$OV" "$WORK/ov-upper" "$WORK/ov-work"
  return $rc
}

# Puts the Binux Plymouth theme inside the live ISO's initrd so the boot animation shows on the USB too.
# Works on a copy and only replaces casper/initrd after the new one passes a check.
patch_live_initrd() {
  local INITRD="$ISO_DIR/casper/initrd" X="$WORK/initrd-x" NEW="$WORK/initrd.new" M e SO rel
  echo "==> Patching the live boot animation into casper/initrd"
  rm -rf "$X" "$WORK/initrd-verify" "$NEW"; mkdir -p "$X"
  unmkinitramfs "$INITRD" "$X" || return 1
  if [ -d "$X/main" ]; then M="$X/main"; else M="$X"; fi
  [ -d "$M/usr/share" ] || { echo "unexpected initrd layout"; return 1; }

  mkdir -p "$M/usr/share/plymouth/themes/binux" "$M/etc/plymouth"
  cp "$ROOT/assets/plymouth/binux.plymouth" "$ROOT/assets/plymouth/binux.script" "$ROOT/assets/plymouth/bubber.png" \
     "$M/usr/share/plymouth/themes/binux/" || return 1
  echo "    boot themes found in the original initrd:"; ls "$M/usr/share/plymouth/themes"
  # whichever graphical theme Plymouth picks, make it run the Binux one
  for t in "$M"/usr/share/plymouth/themes/*/*.plymouth; do
    case "$t" in */binux/*|*text*|*details*) continue ;; esac
    cp --remove-destination "$ROOT/assets/plymouth/binux.plymouth" "$t"
  done
  ln -sfn binux/binux.plymouth "$M/usr/share/plymouth/themes/default.plymouth"
  printf '[Daemon]\nTheme=binux\nShowDelay=0\n' > "$M/etc/plymouth/plymouthd.conf"

  # the theme uses Plymouth's "script" module; make sure it is in the initrd
  if [ -z "$(find "$M" -name script.so 2>/dev/null)" ]; then
    SO="$(find "$CH/usr/lib" -name script.so -path '*plymouth*' 2>/dev/null | head -n1 || true)"
    if [ -n "$SO" ]; then
      rel="${SO#"$CH"}"
      mkdir -p "$M$(dirname "$rel")"; cp "$SO" "$M$rel"
    else
      echo "script.so not found anywhere"; return 1
    fi
  fi

  : > "$NEW"
  for e in "$X"/early*; do
    [ -d "$e" ] || continue
    ( cd "$e" && find . -print0 | cpio --null -R 0:0 -o -H newc --quiet ) >> "$NEW" || return 1
  done
  ( cd "$M" && find . -print0 | cpio --null -R 0:0 -o -H newc --quiet | zstd -19 -T0 -q ) >> "$NEW" || return 1

  # check the new initrd unpacks and contains the theme before using it
  mkdir -p "$WORK/initrd-verify"
  unmkinitramfs "$NEW" "$WORK/initrd-verify" || return 1
  [ -n "$(find "$WORK/initrd-verify" -path '*plymouth/themes/binux/binux.script')" ] || return 1
  cp "$NEW" "$INITRD"
  echo "    initrd patched ($(du -h "$INITRD" | cut -f1))"
}

echo "==> [1/7] Finding the Kubuntu ${REL} ISO"
curl -fsSL "$BASE_URL/SHA256SUMS" -o SHA256SUMS
LINE="$(grep -E 'kubuntu-.*-desktop-amd64\.iso$' SHA256SUMS | head -n1 || true)"
if [ -z "$LINE" ]; then
  echo "ERROR: could not find a desktop ISO at $BASE_URL"; cat SHA256SUMS; exit 1
fi
ISO_NAME="$(echo "$LINE" | awk '{print $2}' | sed 's/^\*//')"
ISO_SUM="$(echo "$LINE" | awk '{print $1}')"
echo "    using $ISO_NAME"

echo "==> [2/7] Downloading it"
curl -fL --retry 5 --retry-delay 5 -o base.iso "$BASE_URL/$ISO_NAME"
echo "$ISO_SUM  base.iso" | sha256sum -c -

echo "==> [3/7] Unpacking"
mkdir -p mnt "$ISO_DIR"
mount -o loop,ro base.iso mnt
if [ ! -f mnt/casper/filesystem.squashfs ]; then
  echo "ERROR: this ISO has no casper/filesystem.squashfs (different layout). Contents of casper/:"
  ls -la mnt/casper
  exit 1
fi
rsync -a --exclude=/casper/filesystem.squashfs mnt/ "$ISO_DIR/"
unsquashfs -no-progress -d "$CH" mnt/casper/filesystem.squashfs
umount mnt
chmod -R u+w "$ISO_DIR"

echo "==> [4/7] Customizing the system (this is where Binux happens)"
mount --bind /dev "$CH/dev"
mount -t devpts devpts "$CH/dev/pts"
mount -t proc proc "$CH/proc"
mount -t sysfs sysfs "$CH/sys"
mount -t tmpfs tmpfs "$CH/run"

mv "$CH/etc/resolv.conf" "$CH/etc/resolv.conf.binux-bak" 2>/dev/null || true
printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > "$CH/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$CH/usr/sbin/policy-rc.d"; chmod +x "$CH/usr/sbin/policy-rc.d"

# the Binux package: the same file that is published as an update later
mkdir -p "$WORK/debs"
bash "$ROOT/build/make-deb.sh" "$WORK/debs"
cp "$WORK"/debs/binux-desktop_*_all.deb "$CH/tmp/binux-desktop.deb"
cp "$ROOT/build/chroot-customize.sh" "$CH/tmp/chroot-customize.sh"
chroot "$CH" /bin/bash /tmp/chroot-customize.sh

chroot "$CH" dpkg-query -W --showformat='${Package}\t${Version}\n' > "$ISO_DIR/casper/filesystem.manifest"

# The live ISO keeps its kernel + initrd in casper/ (the system image has no /boot kernel),
# so we leave them untouched. The Binux boot splash is baked into the installed system.

# tidy up the chroot
rm -rf "$CH"/tmp/* "$CH/root/.bash_history" "$CH/usr/sbin/policy-rc.d"
rm -f "$CH/etc/resolv.conf"
mv "$CH/etc/resolv.conf.binux-bak" "$CH/etc/resolv.conf" 2>/dev/null || ln -sf ../run/systemd/resolve/stub-resolv.conf "$CH/etc/resolv.conf"
rm -rf "$CH"/var/lib/apt/lists/* "$CH"/var/cache/apt/archives/*.deb
for m in run dev/pts dev sys proc; do umount -lf "$CH/$m"; done

echo "==> Rebranding the setup screen"
# not optional: without it the ISO would have no "installing erases Windows" warning
rebrand_setup_screen

if [ "${PATCH_LIVE_SPLASH:-true}" = "true" ]; then
  patch_live_initrd || echo "::warning::live boot animation patch FAILED, so the USB still shows the Kubuntu boot screen (search this log for 'initrd')"
fi

echo "==> [5/7] Compressing the system image (slowest step, 15-40 min)"
rm -f "$ISO_DIR/casper/filesystem.squashfs"
mksquashfs "$CH" "$ISO_DIR/casper/filesystem.squashfs" -comp zstd -Xcompression-level 15 -b 1M -noappend -no-progress
du -sx --block-size=1 "$CH" | cut -f1 > "$ISO_DIR/casper/filesystem.size"
rm -rf "$CH"

echo "==> [6/7] Renaming Kubuntu to Binux in the boot menu"
for f in "$ISO_DIR/boot/grub/grub.cfg" "$ISO_DIR/boot/grub/loopback.cfg" "$ISO_DIR/.disk/info"; do
  if [ -f "$f" ]; then sed -i 's/Kubuntu/Binux/g' "$f"; fi
done
# Persistence: boot with "persistent" by default (it does nothing until the USB stick has a casper-rw
# partition, which Binux creates by itself on first boot), plus a menu entry that saves nothing.
python3 - "$ISO_DIR/boot/grub/grub.cfg" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
add = lambda t: re.sub(r'(/casper/vmlinuz)(?![^\n]*\bpersistent\b)', r'\1 persistent', t)
m = re.search(r'menuentry\s+"Try or Install Binux"[^{]*\{.*?\n\}', s, re.S)
if m:
    orig = m.group(0)
    private = orig.replace('"Try or Install Binux"', '"Binux private session (nothing is saved)"', 1)
    private = re.sub(r'(--id\s+)(\S+)', r'\1\2-private', private)
    s = add(s)
    first = add(orig)
    s = s.replace(first, first + "\n\n" + private, 1)
else:
    print("WARN: could not find the main boot entry; persistence not added to the boot menu")
    s = add(s)
# a fallback for graphics cards that give a black screen
if 'nomodeset' not in s:
    m = re.search(r'menuentry\s+"Try or Install Binux"[^{]*\{.*?\n\}', s, re.S)
    if m:
        safe = m.group(0).replace('"Try or Install Binux"', '"Binux (safe graphics, if the screen stays black)"', 1)
        safe = re.sub(r'(--id\s+)(\S+)', r'\1\2-safe', safe)
        safe = re.sub(r'(/casper/vmlinuz)', r'\1 nomodeset', safe)
        s = s[:m.end()] + "\n\n" + safe + s[m.end():]
open(p, 'w').write(s)
PY
( cd "$ISO_DIR" && find . -type f ! -name md5sum.txt ! -name boot.catalog -print0 | xargs -0 md5sum > md5sum.txt )

echo "==> [7/7] Building the bootable ISO"
BOOT_ARGS="$(xorriso -indev "$WORK/base.iso" -report_el_torito as_mkisofs 2>/dev/null | grep -v -e '^-V ' -e '^--modification-date' | tr '\n' ' ')"
echo "    boot args: $BOOT_ARGS"
eval "xorriso -as mkisofs -r -iso-level 3 -V 'Binux' -o '$OUT/Binux.iso' $BOOT_ARGS '$ISO_DIR'"
# fail the build if the ISO lost either way of booting (older BIOS PCs and UEFI PCs)
REPORT="$(xorriso -indev "$OUT/Binux.iso" -report_el_torito plain 2>/dev/null)"
echo "$REPORT"
grep -Eq 'El Torito boot img :.*BIOS' <<<"$REPORT" || { echo "::error::ISO has no BIOS boot entry"; exit 1; }
grep -Eq 'El Torito boot img :.*UEFI' <<<"$REPORT" || { echo "::error::ISO has no UEFI boot entry"; exit 1; }
( cd "$OUT" && sha256sum Binux.iso > Binux.iso.sha256 )
chmod -R a+r "$OUT"
ls -lh "$OUT"
echo "Done."
