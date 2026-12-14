# UZ801: hardened Debian 12 with kernel 6.12 (release 2026-12)

**English** | [Polski](README.pl.md)

A ready-to-flash system for the **UZ801 v3.0** 4G USB modem stick (Qualcomm MSM8916). It turns the stick into an LTE router with a Wi-Fi hotspot and a USB network link. The image is based on OpenStick (Debian 12 "bookworm"), with security hardening and tuning added. All data from the source device has been removed.

## Download

This repository is the complete package: installers, system images, tools, documentation and sources (about 470 MB). Get it in one of two ways:

- `git clone`, or
- **Code → Download ZIP** on GitHub, then unpack it.

Then run the installer from that folder.

The system image (`rootfs.img`) is stored compressed and split into parts below 50 MB (`obrazy/rootfs.img.gz.part*`), because GitHub does not accept large files. The installer joins and checks the parts on its own on first run (about 1 minute); the result goes to `praca/rootfs.img`.

## Quick start

Step-by-step guide: **[INSTALL.md](INSTALL.md)**. In short:

| Situation | Command (PowerShell in the package folder) |
|---|---|
| Stick already runs OpenStick / Debian | `.\install.bat` (or double-click `install.bat`) |
| Stick runs the stock Android firmware | `.\install.bat -Tryb pelny` |
| Only check the package and the stick | `.\install.bat -Sprawdz` |

After installation: `ssh user@192.168.200.1`, password `1234567890`. You must change it at first login.

The installer messages and parameter names are in Polish. `-Tryb pelny` means "full mode", `-Sprawdz` means "check only", `-Klucz` means "key".

## What you get

| Area | Details |
|---|---|
| Kernel | **6.12.121-uz801** (LTS), router config: fq_codel/CAKE, BBR, nftables with flowtable, WireGuard, zram, Landlock/Yama/Lockdown, enforced module signing |
| Network | LTE (ModemManager, APN `internet`, IPv4 only), Wi-Fi hotspot with WPA2-CCMP and client isolation, USB network (RNDIS) 192.168.200.0/24 |
| DNS | dnsmasq with **DNSSEC** validation, forwarding to stubby (**DNS-over-TLS** to Quad9 and Cloudflare); clients cannot bypass it (port 53 redirected, 853 blocked) |
| Firewall | default DROP, management only over USB, connection limits, SYN cookies, MSS clamping |
| SSH | **ed25519** key or password (default `1234567890`, **change forced at first login**), user `user` only, listens on 192.168.200.1 (USB) only, post-quantum key exchange, one session at a time |
| Updates | automatic Debian security updates (no automatic reboot, no package removal) |
| Resilience | hardware watchdog, reboot on kernel panic, zram and swap file, kernel module guard, rollback scripts |

The default password is public. SSH listens only on the USB cable, and the system forces a password change at first login. Until then `verify-hardening` reports a warning.

Result on a device installed from this package: `verify-hardening` **PASS 91 / WARN 3 / FAIL 0**. The warnings are two hardware limits (no hardware AES) and a DoT connection that was not up at that moment.

## Image privacy

The image **does not contain** any data from the device it was built on:

- SSH keys (host and login);
- passwords (user, root, Wi-Fi);
- saved Wi-Fi networks;
- IMEI/IMSI/ICCID, machine-id, logs or shell history.

A scan of the whole image checks for this.

On **first boot** every stick gets its own data:

- the installer's SSH public key, if the installer found one (it is written into `boot.img`);
- user password `1234567890`, **already expired**: the system asks for a new one at first login, then offers to add or generate an SSH key (`uz801-klucz`);
- a random hotspot name `WLAN-XXXX` and password, saved to `~/hotspot-haslo.txt`;
- new SSH host keys and a new machine-id.

Radio data (EFS partitions: IMEI, calibration) is **never copied between sticks**. In full mode the installer backs it up from the stick being flashed into `kopia-<serial>-<date>\` and writes it back to the same stick.

## Package layout

```
install.bat / install.ps1    Windows installer (modes: aktualizacja = update, pelny = full; -Sprawdz)
install.sh                   Linux installer (aktualizacja | pelny | sprawdz)
SHA256SUMS                   checksums (verified by the installer)
obrazy/
  boot-6.12.121-uz801.img    kernel 6.12 + initramfs (the installer adds your SSH key)
  rootfs.img.gz.part00..     system (ext4 sparse image, gzip, split into parts; the installer joins them)
  rootfs.img.sha256          checksum of the joined image
  rootfs.size                filesystem size in bytes (partition check)
  awaryjne/
    boot-6.7.0-rc4.img       previous OpenStick kernel (fallback)
    rescue-boot.img          rescue image, runs from RAM only
base/                        lk2nd bootloader, partition table, boot firmware (full mode)
narzedzia/                   fastboot.exe, adb.exe, USB driver
zrodla/
  rootfs-overlay/            files added to the system: first boot, uz801-klucz, uz801-modem-fw
  obraz/                     image cleanup, login policy, sparse image builder (ext4-sparse.py)
  jadro/                     kernel 6.12 config and build scripts
```

## Notes

- **Modem firmware:** `/lib/firmware` holds the stock firmware `UZ801_V3.0_21_V01R01B10`.
  - If your stick shipped with a different version, the modem may stay `offline` (`mmcli` shows `failed`).
  - The fix is in [INSTALL.md](INSTALL.md), section "Modem offline" (`uz801-modem-fw`).
  - The previous OpenStick firmware (`V01R01B08`) is kept in `/var/lib/hardening-2026/fw-openstick-B08/`.
- **APN:** `internet` by default, which works on most networks. To change it: `sudo nmcli connection modify lte gsm.apn YOUR_APN`.
- **Roaming:** mobile data in roaming may cost money. The daily update check usually uses less than 1 MB.
- **Heat:** the UZ801 runs hot.
  - At idle it sits around 72 to 77 °C, and the CPU slows itself down when hot.
  - Under long full load on all cores it reaches the critical trip point (95 °C) and reboots to protect itself. The system and LTE come back on their own (LTE after about 2.5 minutes). Normal router use does not get there.
  - A short USB extension cable helps by keeping the stick away from the computer's heat.
- **Testing:**
  - The package was installed on a device in update mode and checked: LTE, hotspot, DNS-over-TLS, DNSSEC, firewall, `verify-hardening` and reboot.
  - The image was checked with `e2fsck` and with a private-data scan.
  - Both installers were tested against a fastboot mock (update, full mode, no device, stock layout, write error, failed EFS backup) and produce an identical `boot.img`.
  - Full mode (from stock Android) was not tested on a real device. Its steps match the official OpenStick script.
- **Licenses:** the scripts and docs in this project are MIT licensed ([LICENSE](LICENSE)). The files in `base/` (sbl1, tz, rpm, hyp) and the modem/Wi-Fi firmware are Qualcomm binaries taken from UZ801 devices and the OpenStick project. `fastboot`, `adb` and the USB driver come from Google's Android SDK Platform-Tools. The Linux kernel is GPL-2.0. Details: [NOTICE.md](NOTICE.md).

## Sources and rollback

- Hardening: `/usr/local/sbin/verify-hardening` (check) and `hardening-rollback` (undo; restores the OpenStick configuration).
- Configuration backups for rollback: `/var/backups/hardening-2026/`.
- Kernel: `zrodla/jadro/` (msm8916-mainline `v6.12.1-msm8916` plus kernel.org stable patches up to 6.12.121, gcc 12).

## Changelog

See [CHANGELOG.md](CHANGELOG.md).
