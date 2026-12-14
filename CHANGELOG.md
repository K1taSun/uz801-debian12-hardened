# Changelog

## 2026-12 (first release)

- Kernel 6.12.121-uz801 (LTS) with a router config: CAKE/fq_codel, BBR, nftables with flowtable, WireGuard, zram, Landlock/Yama/Lockdown, enforced module signing.
- Hardened Debian 12: default-DROP firewall, SSH over USB only, DNS-over-TLS with DNSSEC validation, automatic security updates, watchdog, kernel module guard, rollback scripts.
- Stock modem firmware `UZ801_V3.0_21_V01R01B10`; `uz801-modem-fw` installs firmware from a backup of the `modem` partition.
- Login with an ed25519 key or with the password `1234567890`, which must be changed at first login; `uz801-klucz` key wizard.
- First boot gives every stick its own host keys, machine-id, a random hotspot name and password, and a swap file.
- Windows (`install.bat`) and Linux (`install.sh`) installers:
  - update and full modes, plus a check-only mode (`-Sprawdz`);
  - checksum verification;
  - radio data (EFS) backup before the partition table changes;
  - hints when the stick is not in fastboot mode.
- The system image uses a sparse format that holds only used blocks, so flashing takes about 2.5 minutes instead of 15 or more.
- The whole package lives in the git repository: the system image is stored with gzip and split into parts below 50 MB, and the installers join and verify it on first run.

### Fixed before release

- First boot did not run because of a systemd ordering cycle (`local-fs.target` and the swap file). The hotspot then kept its placeholder password and the SSH key was not installed.
- The hotspot needs an explicit channel (`channel=6`); without it the Wi-Fi access point failed to start.
- `install.sh` exited without a message on a stick with the stock partition layout.
- `uz801-klucz`: the private key is now saved correctly on Windows (Notepad used to add `.txt`), and CRLF line endings are handled.
