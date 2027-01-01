#!/usr/bin/env bash
# Boots the ISO in three kinds of virtual PC and saves screenshots to look at.
# Usage: build/boot-test.sh ISO OUTPUT_DIR      env: BOOT_WAIT seconds (default 240), BOOT_MEM MB (default 4096)
set -euo pipefail
ISO="${1:?usage: boot-test.sh ISO OUTPUT_DIR}"; OUT="${2:?}"; WAIT="${BOOT_WAIT:-240}"
mkdir -p "$OUT"
ACCEL=(-accel tcg); [ -w /dev/kvm ] && ACCEL=(-accel kvm -cpu host)

boot() {  # NAME  extra qemu arguments...
  local name="$1" sock="$OUT/$1.sock" pid; shift
  qemu-system-x86_64 "${ACCEL[@]}" -m "${BOOT_MEM:-4096}" -smp 2 -display none -vga std -cdrom "$ISO" -boot d -no-reboot \
    -monitor "unix:$sock,server,nowait" "$@" &
  pid=$!
  sleep "$WAIT"
  if kill -0 "$pid" 2>/dev/null; then
    echo "screendump $OUT/$name.ppm" | socat - "UNIX-CONNECT:$sock" >/dev/null
    sleep 3
    convert "$OUT/$name.ppm" "$OUT/$name.png" && rm "$OUT/$name.ppm"
    kill "$pid"; echo "$name: screenshot saved"
  else
    echo "::warning::$name: the virtual PC stopped before the screenshot"
  fi
  wait "$pid" 2>/dev/null || true
  rm -f "$sock"
}

boot bios
F=/usr/share/OVMF
cp $F/OVMF_VARS_4M.fd "$OUT/vars.fd"
boot uefi -machine q35 -drive "if=pflash,format=raw,readonly=on,file=$F/OVMF_CODE_4M.fd" -drive "if=pflash,format=raw,file=$OUT/vars.fd"
cp $F/OVMF_VARS_4M.ms.fd "$OUT/vars.fd"
boot uefi-secureboot -machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on \
  -drive "if=pflash,format=raw,readonly=on,file=$F/OVMF_CODE_4M.secboot.fd" -drive "if=pflash,format=raw,file=$OUT/vars.fd"
rm -f "$OUT/vars.fd"
