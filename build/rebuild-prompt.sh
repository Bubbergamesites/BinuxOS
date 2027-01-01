#!/bin/bash
# Rebuilds the "Try or Install" setup screen with Binux names and images.
# Runs in a THROWAWAY copy of the system, so the compilers never end up in the ISO.
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C.UTF-8

V="$(dpkg-query -W -f='${Version}' kubuntu-installer-prompt)"
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl xz-utils g++ make cmake \
  extra-cmake-modules qtbase5-dev qttools5-dev libkf5networkmanagerqt-dev libkf5widgetsaddons-dev

mkdir -p /tmp/src && cd /tmp/src
curl -fsSL "http://archive.ubuntu.com/ubuntu/pool/universe/k/kubuntu-installer-prompt/kubuntu-installer-prompt_${V#*:}.tar.xz" | tar -xJ --strip-components=1

sed -i 's/Kubuntu/Binux/g' src/*.ui src/*.cpp src/*.h src/translations/*.ts
python3 /tmp/patch-prompt.py src
cp /tmp/binux-prompt/logo.png img/kubuntu-logo.png
cp /tmp/binux-prompt/background.png img/background.png

cmake -S . -B out -DCMAKE_BUILD_TYPE=Release
cmake --build out -j"$(nproc)"
strip out/kubuntu-installer-prompt
