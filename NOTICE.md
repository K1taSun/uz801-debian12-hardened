# Licenses and file origins

| What | Source | License |
|---|---|---|
| Installers, scripts in `zrodla/`, documentation | this project | MIT ([LICENSE](LICENSE)) |
| Linux kernel 6.12.121-uz801 (`obrazy/boot-*.img`) | [msm8916-mainline/linux](https://github.com/msm8916-mainline/linux) `v6.12.1-msm8916` plus kernel.org stable patches | GPL-2.0 |
| Debian 12 system in `obrazy/rootfs.img.gz.part*` | [OpenStick](https://github.com/OpenStick/OpenStick) plus Debian packages | per package (`/usr/share/doc/*/copyright`) |
| lk2nd bootloader (`base/aboot.bin`) | [msm8916-mainline/lk2nd](https://github.com/msm8916-mainline/lk2nd) via OpenStick | BSD-3-Clause / MIT |
| `base/` (sbl1, tz, rpm, hyp, cdt, partition table), modem and Wi-Fi firmware | Qualcomm binaries from UZ801 devices and the OpenStick project | proprietary; redistributed the same way the OpenStick project does |
| `narzedzia/` (fastboot, adb, USB driver) | Android SDK Platform-Tools and Google USB Driver | Apache-2.0 / Google license |

## Kernel source (GPL-2.0)

The kernel was built from:

- the `msm8916-mainline/linux` tree, tag `v6.12.1-msm8916`;
- kernel.org stable patches from 6.12.1 to 6.12.121;
- the config in `zrodla/jadro/out-final.config` (fragment: `zrodla/jadro/uz801-router.fragment`);
- gcc 12 (Debian 12).

The fetch and build scripts are in `zrodla/jadro/` (`fetch.sh`, `build612.sh`, `package612.sh`). The complete source used for the build is available on request.
