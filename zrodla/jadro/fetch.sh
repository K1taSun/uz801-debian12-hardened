#!/bin/bash
# Zrodlo: msm8916-mainline v6.12.1-msm8916 podniesione do 6.12.121 (longterm, kernel.org)
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
apt-get install -y -qq --no-install-recommends curl ca-certificates xz-utils patch >/dev/null
cd /w
rm -rf linux && mkdir linux
tar -xzf /k/linux-6.12.1-msm8916.tar.gz -C linux --strip-components=1
curl -sSLO https://cdn.kernel.org/pub/linux/kernel/v6.x/patch-6.12.1.xz
curl -sSLO https://cdn.kernel.org/pub/linux/kernel/v6.x/patch-6.12.121.xz
curl -sSL https://cdn.kernel.org/pub/linux/kernel/v6.x/sha256sums.asc | grep -E " patch-6\.12\.(1|121)\.xz$" > sums
sha256sum -c sums
cd linux
grep -E "^(VERSION|PATCHLEVEL|SUBLEVEL)" Makefile | tr '\n' ' '; echo
xzcat ../patch-6.12.1.xz | patch -p1 -R -s --dry-run && xzcat ../patch-6.12.1.xz | patch -p1 -R -s
xzcat ../patch-6.12.121.xz | patch -p1 -s --dry-run > ../dry.txt 2>&1 || true
grep -c "FAILED\|rej" ../dry.txt || true
head -30 ../dry.txt
