#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
apt-get install -y -qq --no-install-recommends gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu make bc flex bison \
  libssl-dev libelf-dev python3 cpio kmod xz-utils gcc libc6-dev ca-certificates device-tree-compiler openssl rsync >/dev/null
cd /w/linux
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- KBUILD_BUILD_USER=build KBUILD_BUILD_HOST=uz801
cp /k/device-6.7.config .config
make olddefconfig >/dev/null 2>&1
cp .config /k/out-parity.config
./scripts/kconfig/merge_config.sh -m .config /k/uz801-router.fragment > /k/out-merge.log 2>&1
make olddefconfig >/dev/null 2>&1
cp .config /k/out-final.config
./scripts/diffconfig /k/device-6.7.config .config > /k/out-diffconfig.txt || true
# fragment: co nie weszlo
grep -E '^(CONFIG_|# CONFIG_)' /k/uz801-router.fragment | while read -r l; do
  k=$(echo "$l" | grep -oE 'CONFIG_[A-Z0-9_]+'); want=$(echo "$l" | sed 's/^# CONFIG_.* is not set/n/; s/^CONFIG_[A-Z0-9_]*=//')
  got=$(grep -E "^$k=|^# $k is not set" .config | sed 's/^# .* is not set/n/; s/^[^=]*=//' || true) || true; [ -z "$got" ] && got="(brak)"
  [ "$got" = "$want" ] || echo "NIE WESZLO: $k chcialem=$want jest=$got"
done > /k/out-missed.txt
echo "release: $(make -s kernelrelease)"
make -j"$(nproc)" Image.gz modules dtbs 2>&1 | grep -E "error|Error" | head -20 || true
ls -l arch/arm64/boot/Image.gz arch/arm64/boot/dts/qcom/msm8916-yiming-uz801v3.dtb
