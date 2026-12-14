#!/bin/bash
# Instalator obrazu UZ801 Debian 12 (utwardzony, jadro 6.12.121-uz801) - Linux.
#
#   ./install.sh                       tryb "aktualizacja": stick ma juz OpenStick (lk2nd) -> boot + rootfs
#   ./install.sh pelny                 stick z fabrycznym Androidem -> bootloader, partycje, boot + rootfs
#   ./install.sh sprawdz               tylko sprawdzenie (pliki, klucz, modem) - nic nie zapisuje
#   KLUCZ=~/.ssh/inny.pub ./install.sh
#   BEZ_PYTANIA=1 ./install.sh         bez pytania TAK
#   FASTBOOT=/sciezka/fastboot ./install.sh
#
# Wymaga: fastboot (Debian/Ubuntu: sudo apt install fastboot), sha256sum. Bez reguly udev
# uruchom przez sudo - klucz zostanie wziety z katalogu domowego uzytkownika, ktory wywolal sudo.
set -euo pipefail
TRYB=${1:-aktualizacja}
SPRAWDZ=0
case "$TRYB" in aktualizacja|pelny) ;; sprawdz) SPRAWDZ=1; TRYB=aktualizacja ;; *) echo "uzycie: $0 [aktualizacja|pelny|sprawdz]" >&2; exit 1 ;; esac
ROOT=$(cd "$(dirname "$0")" && pwd)
DOM=$HOME
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ]; then DOM=$(getent passwd "$SUDO_USER" | cut -d: -f6); fi
KLUCZ=${KLUCZ:-$DOM/.ssh/id_ed25519.pub}
FB=${FASTBOOT:-fastboot}
BASE=$ROOT/base
MODEM_IP=192.168.200.1
KROK=0
if [ "$TRYB" = pelny ]; then KROKI=7; else KROKI=4; fi
info() { printf '\033[36m[uz801]\033[0m %s\n' "$*"; }
uwaga() { printf '\033[33m[uz801] %s\033[0m\n' "$*"; }
krok() { KROK=$((KROK + 1)); printf '\n\033[32m=== Krok %s/%s : %s ===\033[0m\n' "$KROK" "$KROKI" "$*"; }
fail() { printf '\n\033[31m[uz801] BLAD:\033[0m %s\n' "$*" >&2; exit 1; }
fb() { echo "  fastboot $*"; "$FB" "$@" || fail "fastboot $* nie powiodl sie. Nie odlaczaj modemu - uruchom instalator ponownie."; }
ping1() { ping -c 1 -W 1 "$MODEM_IP" >/dev/null 2>&1; }
usb_hint() {
    if command -v lsusb >/dev/null 2>&1; then
        local u
        u=$(lsusb 2>/dev/null || true)
        if grep -qi '18d1:d00d' <<<"$u"; then echo "Modem jest w fastboot, ale brak dostepu do USB - uruchom przez sudo albo dodaj regule udev."; return; fi
        if grep -qi '1d6b:0104' <<<"$u" || ping1; then echo "Modem uruchomil zwykly system, nie fastboot. Przelacz: ssh -t user@$MODEM_IP \"sudo systemctl reboot bootloader\""; return; fi
        if grep -qiE '05c6:(90b6|f00e|9091)' <<<"$u"; then echo "Modem dziala na fabrycznym Androidzie. Przelacz: adb reboot bootloader (INSTALACJA.md, krok 2)."; return; fi
    elif ping1; then echo "Modem uruchomil zwykly system, nie fastboot. Przelacz: ssh -t user@$MODEM_IP \"sudo systemctl reboot bootloader\""; return
    fi
    echo "Modemu nie widac w trybie fastboot. Podlacz go bezposrednio do komputera (bez huba) i wejdz w fastboot (INSTALACJA.md, krok 2)."
}
fb_serial() { "$FB" devices 2>/dev/null | awk '$2=="fastboot"{print $1; exit}'; }
wait_fb() {
    local i d last=""
    for ((i = 0; i < ${1:-600}; i += 2)); do
        d=$(fb_serial)
        [ -n "$d" ] && { echo "$d"; return 0; }
        if [ $((i % 20)) -eq 0 ]; then
            h=$(usb_hint)
            if [ "$h" != "$last" ]; then uwaga "$h" >&2; last=$h; elif [ "$i" -gt 0 ]; then echo "  ...czekam na tryb fastboot ($i s / ${1:-600} s)" >&2; fi
        fi
        sleep 2
    done
    fail "modem nie pojawil sie w trybie fastboot. $(usb_hint)"
}
rootfs_size() { { "$FB" getvar partition-size:rootfs 2>&1 || true; } | sed -n 's/.*partition-size:rootfs:[[:space:]]*\(0x[0-9a-fA-F]*\).*/\1/p'; }
command -v "$FB" >/dev/null || fail "brak programu fastboot (Debian/Ubuntu: sudo apt install fastboot)"

# 1. sumy kontrolne
krok "sprawdzanie plikow paczki"
(cd "$ROOT" && if [ "$TRYB" = pelny ]; then sha256sum -c --quiet SHA256SUMS; else grep -v '  base/' SHA256SUMS | sha256sum -c --quiet; fi) \
    || fail "zla suma kontrolna - pobierz paczke ponownie"
info "pliki OK"

# Obraz systemu w repozytorium git jest spakowany (gzip) i podzielony na czesci < 50 MB (limit GitHuba).
ROOTFS=$ROOT/obrazy/rootfs.img
if [ ! -f "$ROOTFS" ]; then
    ls "$ROOT"/obrazy/rootfs.img.gz.part* >/dev/null 2>&1 || fail "brak obrazu systemu (obrazy/rootfs.img albo obrazy/rootfs.img.gz.part*) - pobierz paczke ponownie"
    WZOR=$(cut -d' ' -f1 "$ROOT/obrazy/rootfs.img.sha256")
    ROOTFS=$ROOT/praca/rootfs.img
    if [ "$SPRAWDZ" = 1 ]; then
        info "obraz systemu: $(printf "%s\n" "$ROOT"/obrazy/rootfs.img.gz.part* | wc -l) czesci, zostanie zlozony przy instalacji"
    elif mkdir -p "$ROOT/praca" && [ -f "$ROOTFS" ] && [ "$(sha256sum "$ROOTFS" | cut -d' ' -f1)" = "$WZOR" ]; then
        info "obraz systemu juz zlozony: $ROOTFS"
    else
        info "skladam obraz systemu z czesci (ok. 1 minuty)"
        cat "$ROOT"/obrazy/rootfs.img.gz.part* | gzip -dc > "$ROOTFS" || fail "nie udalo sie zlozyc obrazu systemu"
        [ "$(sha256sum "$ROOTFS" | cut -d' ' -f1)" = "$WZOR" ] || { rm -f "$ROOTFS"; fail "zlozony obraz systemu ma zla sume kontrolna - pobierz paczke ponownie"; }
        [ -n "${SUDO_USER:-}" ] && chown -R "$SUDO_USER" "$ROOT/praca" 2>/dev/null || true
        info "obraz systemu zlozony i sprawdzony"
    fi
fi

# 2. klucz SSH (opcjonalny) -> linia polecen jadra w boot.img (offset 64, 512 bajtow)
krok "klucz SSH i obraz jadra"
KT=""; KB=""
if [ -s "$KLUCZ" ]; then
    read -r KT KB _ < "$KLUCZ" || true
    KB=${KB%$'\r'}
    case "$KT" in ssh-ed25519|sk-ssh-ed25519@openssh.com) ;; *) fail "$KLUCZ nie jest kluczem ed25519 (nowy klucz: ssh-keygen -t ed25519)" ;; esac
    [[ "$KB" =~ ^[A-Za-z0-9+/]+=*$ ]] || fail "niepoprawny klucz publiczny w $KLUCZ"
    info "klucz SSH: $KLUCZ - bedziesz mogl logowac sie tym kluczem"
else
    uwaga "nie znaleziono klucza $KLUCZ - zalogujesz sie haslem 1234567890 (zmiana wymuszona przy pierwszym logowaniu)"
fi
WORK=$ROOT/praca
mkdir -p "$WORK"
BOOT=$WORK/boot-z-kluczem.img
cp "$ROOT/obrazy/boot-6.12.121-uz801.img" "$BOOT"
[ "$(head -c 8 "$BOOT")" = "ANDROID!" ] || fail "boot.img bez naglowka ANDROID!"
CMD=$(dd if="$BOOT" bs=1 skip=64 count=512 status=none | tr -d '\0' | sed -E 's/ ?uz801\.key=[^ ]*//')
[ -n "$KT" ] && CMD="$CMD uz801.key=$KT,$KB"
[ "${#CMD}" -lt 512 ] || fail "linia polecen jadra za dluga"
dd if=/dev/zero of="$BOOT" bs=1 seek=64 count=512 conv=notrunc status=none
printf '%s' "$CMD" | dd of="$BOOT" bs=1 seek=64 conv=notrunc status=none
[ -n "${SUDO_USER:-}" ] && chown -R "$SUDO_USER" "$WORK" 2>/dev/null || true
info "obraz jadra przygotowany: $BOOT"

# 3. urzadzenie
krok "polaczenie z modemem w trybie fastboot"
if [ "$SPRAWDZ" = 1 ]; then
    SERIAL=$(fb_serial)
    if [ -z "$SERIAL" ]; then uwaga "modem nie jest teraz w trybie fastboot. $(usb_hint)"; info "SPRAWDZENIE ZAKONCZONE: paczka i klucz OK, nic nie zapisano."; exit 0; fi
    PV=$(rootfs_size)
    if [ -n "$PV" ]; then info "modem $SERIAL ma uklad OpenStick (rootfs $((PV / 1048576)) MiB) - pasuje tryb: aktualizacja"
    else info "modem $SERIAL nie ma partycji rootfs (fabryczny uklad) - potrzebny tryb: ./install.sh pelny"; fi
    info "SPRAWDZENIE ZAKONCZONE: nic nie zapisano."
    exit 0
fi
uwaga "Wprowadz modem w tryb fastboot (INSTALACJA.md, krok 2). Czekam do 10 minut..."
[ "$TRYB" = pelny ] && uwaga "TRYB PELNY usuwa Androida i zmienia tablice partycji; dane radiowe (EFS/IMEI) zostana zgrane do kopia-* i zapisane z powrotem."
SERIAL=$(wait_fb 600)
info "znaleziono modem: $SERIAL"
PV=""
if [ "$TRYB" = aktualizacja ]; then
    PV=$(rootfs_size)
    [ -n "$PV" ] || fail "modem nie ma partycji rootfs (fabryczny Android?). Uzyj: $0 pelny"
fi
if [ "${BEZ_PYTANIA:-0}" != 1 ]; then
    echo; uwaga "Instalacja nadpisze system na modemie $SERIAL (tryb: $TRYB)."
    read -r -p "Wpisz TAK i nacisnij Enter, aby kontynuowac: " A
    [ "${A^^}" = TAK ] || fail "przerwano - nic nie zostalo zapisane"
fi

if [ "$TRYB" = pelny ]; then
    KOPIA=$ROOT/kopia-$SERIAL-$(date +%Y%m%d-%H%M%S)
    mkdir -p "$KOPIA"
    krok "bootloader lk2nd"
    fb erase boot; fb flash aboot "$BASE/aboot.bin"; fb reboot; sleep 5; wait_fb 120 >/dev/null
    krok "kopia danych radiowych tego sticka -> $KOPIA"
    declare -A MIN=([fsc]=1024 [fsg]=1572864 [modemst1]=1572864 [modemst2]=1572864)
    for p in fsc fsg modemst1 modemst2; do
        fb oem dump "$p"; fb get_staged "$KOPIA/$p.img"
        [ "$(stat -c %s "$KOPIA/$p.img" 2>/dev/null || echo 0)" -ge "${MIN[$p]}" ] || fail "nie udalo sie zgrac $p - przerywam (nadpisany zostal tylko bootloader; uruchom instalator ponownie)"
    done
    for p in modem persist; do
        if "$FB" oem dump "$p" && "$FB" get_staged "$KOPIA/$p.img"; then :; else echo "  (brak partycji $p - pomijam)"; rm -f "$KOPIA/$p.img"; fi
    done
    (cd "$KOPIA" && sha256sum ./*.img > SHA256SUMS)
    [ -n "${SUDO_USER:-}" ] && chown -R "$SUDO_USER" "$KOPIA" 2>/dev/null || true
    fb erase boot; fb reboot bootloader; sleep 5; wait_fb 120 >/dev/null
    krok "tablica partycji i firmware startowy"
    fb flash partition "$BASE/gpt_both0.bin"
    fb flash hyp "$BASE/hyp.mbn"; fb flash rpm "$BASE/rpm.mbn"; fb flash sbl1 "$BASE/sbl1.mbn"; fb flash tz "$BASE/tz.mbn"
    for p in fsc fsg modemst1 modemst2; do fb flash "$p" "$KOPIA/$p.img"; done
    fb flash aboot "$BASE/aboot.bin"; fb flash cdt "$BASE/sbc_1.0_8016.bin"
    fb erase boot; fb erase rootfs; fb reboot; sleep 5; wait_fb 120 >/dev/null
    PV=$(rootfs_size)
    [ -n "$PV" ] || fail "po zmianie tablicy partycji brak partycji rootfs - uruchom: $0 (tryb aktualizacja)"
fi

# 4. rootfs + boot
NEED=$(cat "$ROOT/obrazy/rootfs.size")
[ $((PV)) -ge "$NEED" ] || fail "partycja rootfs ($((PV)) B) mniejsza niz system plikow obrazu ($NEED B)"
krok "zapis systemu (3-5 minut) - NIE ODLACZAJ MODEMU"
fb -S 200M flash rootfs "$ROOTFS"
fb flash boot "$BOOT"
fb reboot

echo; info "czekam na pierwszy start modemu (do 3 minut)..."
UP=0
if command -v ping >/dev/null; then for ((i = 0; i < 60; i++)); do ping1 && { UP=1; break; }; sleep 3; done; fi
KH=$DOM/.ssh/known_hosts
if [ -f "$KH" ] && command -v ssh-keygen >/dev/null; then
    ssh-keygen -R "$MODEM_IP" -f "$KH" >/dev/null 2>&1 || true
    [ -n "${SUDO_USER:-}" ] && chown "$SUDO_USER" "$KH" "$KH.old" 2>/dev/null || true
    info "usunieto stary klucz hosta $MODEM_IP z known_hosts (nowy system = nowy klucz)"
fi
echo
if [ "$UP" = 1 ]; then printf '\033[32m=== GOTOWE - modem dziala ===\033[0m\n'
else uwaga "=== ZAPIS GOTOWY - modem jeszcze nie odpowiada (pierwszy start moze potrwac dluzej) ==="; fi
echo
echo "Teraz zaloguj sie (przez kabel USB):"
echo
echo "    ssh user@$MODEM_IP"
echo
if [ -n "$KT" ]; then echo "  Logujesz sie kluczem SSH (bez hasla) albo haslem 1234567890."; else echo "  Haslo: 1234567890"; fi
echo "  Przy pierwszym logowaniu system poprosi o zmiane hasla: wpisz 1234567890,"
echo "  potem dwa razy nowe haslo. Potem zobaczysz nazwe i haslo Wi-Fi."
[ "$TRYB" = pelny ] && { echo; uwaga "Kopia danych radiowych tego sticka: $KOPIA - przechowuj ja bezpiecznie, nie udostepniaj."; }
exit 0
