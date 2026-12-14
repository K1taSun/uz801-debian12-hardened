# UZ801: Debian 12, utwardzony, jądro 6.12 (wydanie 2026-12)

[English](README.md) | **Polski**

Gotowy system dla modemu USB 4G **UZ801 v3.0** (Qualcomm MSM8916): router LTE z hotspotem Wi-Fi i siecią przez USB. Obraz powstał na bazie OpenStick (Debian 12 „bookworm”), zostały do niego wprowadzone utwardzenie i optymalizacje, a dane konkretnego egzemplarza zostały z niego usunięte.

## Pobieranie

To repozytorium jest kompletną paczką: instalatory, obrazy systemu, narzędzia, dokumentacja i źródła (ok. 470 MB). Pobierz je na jeden z dwóch sposobów:

- `git clone`, albo
- na GitHubie **Code → Download ZIP**, a potem rozpakuj.

Następnie uruchom instalator z tego folderu.

Obraz systemu (`rootfs.img`) jest spakowany i podzielony na części poniżej 50 MB (`obrazy/rootfs.img.gz.part*`), bo GitHub nie przyjmuje dużych plików. Instalator przy pierwszym uruchomieniu sam je składa i sprawdza (ok. 1 minuty); wynik trafia do `praca/rootfs.img`.

## Szybki start

Instrukcja krok po kroku: **[INSTALACJA.md](INSTALACJA.md)**. Skrót:

| Sytuacja | Komenda (PowerShell w folderze paczki) |
|---|---|
| Modem ma OpenStick / Debiana | `.\install.bat` (albo dwuklik na `install.bat`) |
| Modem ma fabrycznego Androida | `.\install.bat -Tryb pelny` |
| Tylko sprawdzić paczkę i modem | `.\install.bat -Sprawdz` |

Po instalacji: `ssh user@192.168.200.1`, hasło `1234567890` (system od razu każe je zmienić).

## Co zawiera system

| Obszar | Stan |
|---|---|
| Jądro | **6.12.121-uz801** (LTS) z konfiguracją routera: fq_codel/CAKE, BBR, nftables + flowtable, WireGuard, zram, Landlock/Yama/Lockdown, wymuszony podpis modułów |
| Sieć | LTE (ModemManager, APN `internet`, zawsze IPv4), hotspot Wi-Fi WPA2-CCMP z izolacją klientów, sieć USB (RNDIS) 192.168.200.0/24 |
| DNS | dnsmasq z walidacją **DNSSEC** → stubby (**DNS-over-TLS**, Quad9/Cloudflare); klienci nie mogą ominąć DNS (przekierowanie 53, blokada 853) |
| Zapora | domyślnie DROP, zarządzanie wyłącznie przez USB, limity połączeń, SYN cookies, MSS clamping |
| SSH | klucz **ed25519** albo hasło (domyślne `1234567890`, **zmiana wymuszona przy pierwszym logowaniu**), tylko użytkownik `user`, tylko adres 192.168.200.1 (USB), postkwantowa wymiana kluczy, jedno połączenie naraz |
| Aktualizacje | automatyczne aktualizacje bezpieczeństwa Debiana (bez automatycznego restartu i bez usuwania pakietów) |
| Odporność | watchdog sprzętowy, restart po panice jądra, zram + swap, strażnik modułów jądra, skrypty wycofania zmian |

Hasło domyślne `1234567890` jest publicznie znane, ale SSH nasłuchuje wyłącznie przez kabel USB, a zmiana hasła jest wymuszona przy pierwszym logowaniu. Do tego czasu `verify-hardening` ostrzega o haśle domyślnym.

Wynik na urządzeniu po instalacji z tej paczki: `verify-hardening` **PASS 91 / WARN 3 / FAIL 0**. Ostrzeżenia to dwa ograniczenia sprzętu (brak sprzętowego AES) i chwilowy brak połączenia DoT.

## Bezpieczeństwo obrazu

Obraz **nie zawiera** danych egzemplarza, z którego powstał:
- kluczy SSH (hosta i logowania);
- haseł (użytkownika, roota, Wi-Fi);
- zapisanych sieci Wi-Fi;
- IMEI/IMSI/ICCID, machine-id, logów i historii poleceń.

Sprawdza to skan całego obrazu: 0 trafień dla każdej z 10 wartości.

Przy **pierwszym starcie** każdy stick dostaje własne dane:
- klucz SSH osoby instalującej, jeśli instalator go znajdzie (dopisuje go do `boot.img`);
- hasło użytkownika `user`: domyślne `1234567890`, **wygasłe**. System każe je zmienić przy pierwszym logowaniu (hasłem lub kluczem), a potem proponuje dodanie lub wygenerowanie klucza SSH (`uz801-klucz`);
- losową nazwę `WLAN-XXXX` i hasło hotspotu → `~/hotspot-haslo.txt`;
- nowe klucze hosta SSH i nowy machine-id.

Dane radiowe (partycje EFS: IMEI, kalibracja) **nigdy nie są kopiowane między stickami**. W trybie pełnym instalator zgrywa je z instalowanego sticka do `kopia-<numer>\` i zapisuje z powrotem na ten sam stick.

## Zawartość folderu

```
install.bat / install.ps1    instalator Windows (tryby: aktualizacja, pelny; -Sprawdz)
install.sh                   instalator Linux (aktualizacja | pelny | sprawdz)
SHA256SUMS                   sumy kontrolne (sprawdzane przez instalator)
obrazy/
  boot-6.12.121-uz801.img    jądro 6.12 + initramfs (instalator dopisuje klucz SSH)
  rootfs.img.gz.part00..     system (ext4 sparse, gzip, podzielony na części; instalator je składa)
  rootfs.img.sha256          suma kontrolna złożonego obrazu
  rootfs.size                rozmiar systemu plików w bajtach (kontrola partycji)
  awaryjne/
    boot-6.7.0-rc4.img       poprzednie jądro OpenStick (zapasowe)
    rescue-boot.img          obraz ratunkowy, uruchamiany tylko z RAM
base/                        bootloader lk2nd, tablica partycji, firmware startowy (tryb pelny)
narzedzia/                   fastboot.exe, adb.exe, sterownik USB
zrodla/
  rootfs-overlay/            pliki dodane do systemu: pierwszy start, uz801-klucz, uz801-modem-fw
  obraz/                     czyszczenie obrazu, polityka logowania, budowa obrazu sparse (ext4-sparse.py)
  jadro/                     konfiguracja i skrypty budowy jądra 6.12
```

## Ważne uwagi

- **Firmware modemu:** w `/lib/firmware` jest fabryczny firmware wersji `UZ801_V3.0_21_V01R01B10`.
  - Jeśli twój stick ma inną wersję, modem może zostać w trybie `offline` (`mmcli`: `failed`).
  - Rozwiązanie jest w [INSTALACJA.md](INSTALACJA.md), sekcja „Modem offline” (`uz801-modem-fw`).
  - Poprzedni firmware OpenStick (`V01R01B08`) jest w `/var/lib/hardening-2026/fw-openstick-B08/`.
- **APN:** domyślnie `internet`; działa w większości sieci. Zmiana: `sudo nmcli connection modify lte gsm.apn TWOJ_APN`.
- **Roaming:** dane w roamingu mogą być płatne. Codzienne sprawdzanie aktualizacji zużywa zwykle poniżej 1 MB.
- **Temperatura:** UZ801 nagrzewa się mocno. Bez obciążenia ma ok. 72–77 °C, a procesor sam zwalnia przy wysokiej temperaturze. Przy długim pełnym obciążeniu wszystkich rdzeni dochodzi do progu krytycznego (95 °C) i restartuje się, żeby się chronić. Po restarcie system i LTE wracają same (LTE po ok. 2,5 min). Przy zwykłej pracy routera to nie występuje. Pomaga krótki przedłużacz USB, żeby modem nie grzał się od komputera.
- **Testy:**
  - Paczkę zainstalowano na urządzeniu w trybie aktualizacja i sprawdzono: LTE, hotspot, DNS-over-TLS, DNSSEC, zaporę, `verify-hardening` oraz restart.
  - Obraz sprawdzono `e2fsck` i skanem danych prywatnych.
  - Oba instalatory przetestowano na atrapie fastboot (aktualizacja, tryb pełny, brak modemu, fabryczny układ, błąd zapisu, nieudana kopia EFS); dają identyczny `boot.img`.
  - Trybu pełnego (z fabrycznego Androida) nie testowano na prawdziwym urządzeniu; jego kroki odpowiadają oficjalnemu skryptowi OpenStick.
- **Licencje:** skrypty i dokumentacja tego projektu są na licencji MIT ([LICENSE](LICENSE)). Pliki w `base/` (sbl1, tz, rpm, hyp) i firmware modemu/Wi-Fi to binarne pliki Qualcomm pochodzące z urządzeń UZ801 i projektu OpenStick. `fastboot`, `adb` i sterownik USB pochodzą z Android SDK Platform-Tools (Google). Jądro Linux jest na licencji GPL-2.0. Szczegóły: [NOTICE.md](NOTICE.md).

## Źródła i wycofanie zmian

- Utwardzenie: `/usr/local/sbin/verify-hardening` (sprawdzenie) i `hardening-rollback` (wycofanie; przywraca stan OpenStick).
- Kopie konfiguracji do wycofania: `/var/backups/hardening-2026/`.
- Jądro: `zrodla/jadro/` (msm8916-mainline `v6.12.1-msm8916` + łatki kernel.org do 6.12.121, gcc 12).

## Historia zmian

Zobacz [CHANGELOG.md](CHANGELOG.md) (po angielsku).
