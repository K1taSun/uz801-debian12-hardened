#!/bin/bash
# Czysci zgrane drzewo rootfs UZ801 z danych jednego egzemplarza i jego wlasciciela,
# a nastepnie naklada pliki pierwszego startu (rootfs-overlay).
#   oczysc-rootfs.sh KATALOG_ROOTFS KATALOG_OVERLAY
# Uruchamiac jako root w kontenerze Linux (zachowanie wlascicieli i uprawnien).
set -euo pipefail
R=${1:?katalog rootfs}
O=${2:?katalog overlay}
[ -L "$R/lib" ] && [ "$(readlink "$R/lib")" = usr/lib ] || { echo "$R/lib nie jest dowiazaniem usr/lib" >&2; exit 1; }
[ -f "$R/etc/debian_version" ] || { echo "$R to nie Debian" >&2; exit 1; }
cd "$R"
log() { echo "czyszczenie: $*"; }

# tozsamosc hosta
rm -f etc/ssh/ssh_host_*
: > etc/machine-id; chmod 444 etc/machine-id
rm -f var/lib/systemd/random-seed var/lib/systemd/credential.secret
log "klucze hosta SSH, machine-id, random-seed"

# dostep i hasla
rm -f etc/sudoers.d/90-hardening-temp
sed -i -E 's/^(user):[^:]*:/\1:*:/; s/^(root):[^:]*:/\1:*:/' etc/shadow
grep -qE '^user:\*:' etc/shadow && grep -qE '^root:\*:' etc/shadow
rm -f home/user/.ssh/authorized_keys home/user/.ssh/known_hosts root/.ssh/*
log "tymczasowe sudo, hasla user/root (ustawi je pierwszy start), klucze SSH"

# siec: zapisane sieci klienckie, hasla, dzierzawy, statystyki
find etc/NetworkManager/system-connections -type f ! -name 'hotspot.nmconnection' ! -name 'lte.nmconnection' \
    ! -name 'usb.nmconnection' -print -delete
F=etc/NetworkManager/system-connections/hotspot.nmconnection
sed -i -e 's/^ssid=.*/ssid=WLAN-0000/' -e 's/^psk=.*/psk=ustawiane-przy-pierwszym-starcie/' "$F"
# wcn36xx: bez jawnego kanalu wpa_supplicant nie uruchamia AP ("Failed to start AP functionality")
grep -q '^channel=' "$F" || sed -i '/^\[wifi\]$/a channel=6' "$F"
sed -i '/^pin=/d' etc/NetworkManager/system-connections/lte.nmconnection
sed -i '/^timestamp=/d' etc/NetworkManager/system-connections/*.nmconnection
chmod 600 etc/NetworkManager/system-connections/*
rm -rf var/lib/NetworkManager/*
: > var/lib/misc/dnsmasq.leases
rm -f var/lib/vnstat/*
log "NetworkManager: tylko hotspot/lte/usb, bez hasel i historii"

# pliki prywatne uzytkownika i roota
rm -rf home/user/.bash_history home/user/.lesshst home/user/hotspot-haslo.txt home/user/haslo-startowe.txt \
       home/user/hardening-2026 home/user/.sudo_as_admin_successful
rm -rf root/.bash_history root/.lesshst root/.wget-hsts root/.cache root/.local \
       root/hotspot.nmconnection root/usb.nmconnection root/rules.v4.przed-audytem
log "katalogi domowe"

# logi, tymczasowe, stan urzadzenia
find var/log -type f \( -name '*.gz' -o -name '*.[0-9]' -o -name '*.old' \) -delete
find var/log -type f -exec truncate -s 0 {} +
rm -rf var/tmp/* var/tmp/.[!.]* tmp/* var/backups/*.gz
rm -f var/lib/hardening-2026/kmods.trying var/lib/hardening-2026/kmods.disabled-*
rm -rf var/lib/hardening-2026/kmods-history/* var/lib/hardening-2026/backup-*
rm -rf var/lib/uz801-firstboot var/lib/uz801-modem-fw
APT=$(awk -F: '$1=="_apt"{print $3}' etc/passwd)
install -d -m 0755 var/cache/apt/archives var/lib/apt/lists
install -d -m 0700 -o "$APT" -g 0 var/cache/apt/archives/partial var/lib/apt/lists/partial
log "logi, katalogi tymczasowe, znaczniki straznika"

# pierwszy start
cp -a "$O"/. ./
chown root:root usr/local/sbin/uz801-firstboot usr/local/sbin/uz801-modem-fw etc/systemd/system/uz801-firstboot.service
chmod 755 usr/local/sbin/uz801-firstboot usr/local/sbin/uz801-modem-fw
chmod 644 etc/systemd/system/uz801-firstboot.service
install -d -m 0755 etc/systemd/system/sysinit.target.wants
ln -sfn ../uz801-firstboot.service etc/systemd/system/sysinit.target.wants/uz801-firstboot.service
install -d -m 0700 var/lib/uz801-firstboot
date -u +%Y-%m-%dT%H:%M:%SZ > var/lib/uz801-firstboot/pending
log "uz801-firstboot wlaczony"
