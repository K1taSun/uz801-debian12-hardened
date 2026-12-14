#!/bin/bash
# Polityka logowania obrazu UZ801: klucz SSH LUB haslo; haslo domyslne 1234567890
# wygasle od poczatku (PAM wymusza zmiane przy pierwszym logowaniu, takze kluczem),
# potem powitanie z kreatorem klucza (uz801-klucz).
#   logowanie-haslo.sh KATALOG_ROOTFS KATALOG_OVERLAY HASH_SHA512
# HASH_SHA512: wynik "openssl passwd -6 1234567890" (nie zawiera hasla jawnym tekstem).
set -euo pipefail
R=${1:?katalog rootfs}
O=${2:?katalog overlay}
HASH=${3:?hash hasla}
[[ "$HASH" == '$6$'* ]] || { echo "oczekiwano hasha SHA-512 (\$6\$...)" >&2; exit 1; }
[ -L "$R/lib" ] && [ -f "$R/etc/debian_version" ] || { echo "$R to nie rootfs Debiana" >&2; exit 1; }
cd "$R"

# 1. haslo domyslne, wygasle (pole "ostatnia zmiana" = 0)
awk -F: -v OFS=: -v h="$HASH" '$1=="user"{$2=h; $3=0} {print}' etc/shadow > etc/shadow.nowy
chmod 640 etc/shadow.nowy
chown 0:42 etc/shadow.nowy
mv -f etc/shadow.nowy etc/shadow
cp -a etc/shadow etc/shadow-
echo "haslo: user ma haslo domyslne, wymuszona zmiana przy pierwszym logowaniu"

# 2. sshd: klucz albo haslo (nadal tylko 192.168.200.1, bez roota, tylko user)
S=etc/ssh/sshd_config.d/00-hardening-2026.conf
sed -i \
    -e 's/^# --- Uwierzytelnianie: tylko klucze Ed25519 \/ FIDO2 ---$/# --- Uwierzytelnianie: klucz Ed25519 \/ FIDO2 albo haslo (zmiana wymuszona przez PAM) ---/' \
    -e 's/^AuthenticationMethods .*/AuthenticationMethods publickey password keyboard-interactive/' \
    -e 's/^PasswordAuthentication .*/PasswordAuthentication yes/' \
    -e 's/^KbdInteractiveAuthentication .*/KbdInteractiveAuthentication yes/' \
    -e 's/^MaxAuthTries .*/MaxAuthTries 3/' \
    -e 's/^LoginGraceTime .*/LoginGraceTime 30/' "$S"
grep -qx 'AuthenticationMethods publickey password keyboard-interactive' "$S"
grep -qx 'PasswordAuthentication yes' "$S"
grep -qx 'PermitRootLogin no' "$S"
echo "sshd: klucz albo haslo"

# 3. verify-hardening: nowe oczekiwane wartosci + ostrzezenie o hasle domyslnym
V=usr/local/sbin/verify-hardening
sed -i \
    -e 's/"maxauthtries 2"/"maxauthtries 3"/' \
    -e 's/"logingracetime 15"/"logingracetime 30"/' \
    -e 's/"passwordauthentication no"/"passwordauthentication yes"/' \
    -e 's/"kbdinteractiveauthentication no"/"kbdinteractiveauthentication yes"/' \
    -e 's/"authenticationmethods publickey"; do/"authenticationmethods publickey password keyboard-interactive"; do/' "$V"
grep -q '"authenticationmethods publickey password keyboard-interactive"; do' "$V"
grep -q 'haslo domyslne' "$V" || sed -i '/^KEX="\$(awk/i [ "$(getent shadow user | cut -d: -f3)" = 0 ] \&\& wrn "haslo uzytkownika domyslne - zaloguj sie i zmien je" || pass "haslo uzytkownika zmienione po instalacji"' "$V"
grep -q 'haslo uzytkownika domyslne' "$V"
echo "verify-hardening: zaktualizowany"

# 4. powitanie i kreator klucza; pierwszy start bez losowania hasla
install -m 0755 -o 0 -g 0 "$O/usr/local/bin/uz801-klucz" usr/local/bin/uz801-klucz
install -m 0644 -o 0 -g 0 "$O/etc/profile.d/uz801-pierwsze-logowanie.sh" etc/profile.d/uz801-pierwsze-logowanie.sh
install -m 0755 -o 0 -g 0 "$O/usr/local/sbin/uz801-firstboot" usr/local/sbin/uz801-firstboot
install -m 0644 -o 1000 -g 1000 /dev/null home/user/.uz801-powitanie
echo "powitanie i uz801-klucz zainstalowane"
