#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
dpkg --add-architecture arm64
apt-get update -qq >/dev/null
apt-get install -y -qq cpio >/dev/null
cd /tmp && apt-get download -q busybox-static:arm64 >/dev/null 2>&1 && dpkg-deb -x busybox-static_*_arm64.deb bb
file_ok=$(od -An -tx1 -N20 bb/bin/busybox | tr -d ' \n'); echo "busybox ELF: ${file_ok:0:8} machine=$(od -An -tx2 -j18 -N2 bb/bin/busybox | tr -d ' ')"
rm -rf rd && mkdir -p rd/bin rd/proc rd/sys rd/dev rd/root
cp bb/bin/busybox rd/bin/busybox
install -m755 /k/init rd/init
(cd rd && find . | cpio -o -H newc --quiet | gzip -9) > /k/rescue-ramdisk.cpio.gz
ls -l /k/rescue-ramdisk.cpio.gz
