# Instalacja krok po kroku (Windows)

[English](INSTALL.md) | **Polski**

**Czas:** ok. 10 minut (aktualizacja) albo 20 minut (tryb pełny).
**Potrzebujesz:** komputera z Windows 10 lub 11, modemu UZ801 v3.0 i wolnego portu USB **bezpośrednio w komputerze**. Hub USB, przejściówka albo port w monitorze często nie działają.

> Instalacja nadpisuje system na modemie. Dane radiowe (IMEI, kalibracja) zostają zachowane.

**Pobierz paczkę:** na stronie repozytorium kliknij **Code → Download ZIP** i rozpakuj (albo użyj `git clone`). Rozpakowany folder to w tej instrukcji „folder paczki”. Przy pierwszej instalacji instalator składa obraz systemu z części, co trwa ok. 1 minuty.

Każda komenda w tej instrukcji ma oznaczenie, gdzie ją wpisać:

- 💻 **Komputer:** okno PowerShell w folderze paczki. Otwierasz je tak: w Eksploratorze wejdź do folderu paczki, kliknij prawym przyciskiem na puste miejsce i wybierz *Otwórz w terminalu*.
- 📶 **Modem:** po zalogowaniu się na modem przez `ssh` (krok 4).

---

## Krok 1. Sprawdź, co masz na modemie

| Na modemie jest… | Jak to rozpoznać | Tryb instalacji |
|---|---|---|
| OpenStick / Debian | Po podłączeniu masz sieć USB 192.168.200.x i działa `ssh user@192.168.200.1` | **aktualizacja** (domyślny) |
| Fabryczny Android | Strona producenta pod adresem http://192.168.100.1 | **pełny** |

Nie wiesz? Zrób krok 2, a potem uruchom 💻 `.\install.bat -Sprawdz`. Instalator sam powie, który tryb jest potrzebny, i niczego nie zapisze.

## Krok 2. Wprowadź modem w tryb fastboot

Fastboot to tryb serwisowy, w którym można wgrać system.

**Modem z OpenStick / Debianem (najpewniej komendą):**

💻
```powershell
ssh -t user@192.168.200.1 "sudo systemctl reboot bootloader"
```

Podaj hasło użytkownika `user`, gdy pojawi się pytanie (raz albo dwa razy). Modem po kilku sekundach przełączy się w fastboot.

**Bez logowania, przyciskiem:**

1. Wyjmij modem z komputera.
2. Wciśnij i trzymaj przycisk reset (jest w otworze, użyj spinacza).
3. Trzymając przycisk, podłącz modem bezpośrednio do komputera.
4. Trzymaj jeszcze ok. 15 sekund i puść.

Jeśli modem uruchomi się normalnie (świecą diody i działa sieć USB), spróbuj ponownie albo użyj komendy powyżej.

**Fabryczny Android:**

1. Podłącz modem i otwórz w przeglądarce http://192.168.100.1/usbdebug.html (włącza ADB).
2. Uruchom 💻 `.\narzedzia\adb.exe reboot bootloader`.

**Sprawdzenie:** 💻 `.\narzedzia\fastboot.exe devices` powinno wypisać numer i słowo `fastboot`.

Jeśli nic się nie wypisuje:

- **Menedżer urządzeń pokazuje „Unknown USB Device”:** przełóż modem do innego portu, bezpośrednio w komputerze.
- **Widać „Android” z żółtym wykrzyknikiem:** zainstaluj sterownik.
  1. Rozpakuj `narzedzia\sterownik-usb.zip`.
  2. W Menedżerze urządzeń kliknij prawym na „Android” i wybierz *Aktualizuj sterownik → Przeglądaj mój komputer → Pozwól mi wybrać → Z dysku*.
  3. Wskaż `android_winusb.inf` z rozpakowanego folderu i wybierz **Android Bootloader Interface**.

## Krok 3. Instalacja

Kliknij dwukrotnie `install.bat` (tryb aktualizacja) albo uruchom w PowerShellu:

| Co chcesz zrobić | Komenda 💻 |
|---|---|
| Aktualizacja (modem z OpenStick) | `.\install.bat` |
| Tryb pełny (fabryczny Android) | `.\install.bat -Tryb pelny` |
| Tylko sprawdzić, nic nie zapisując | `.\install.bat -Sprawdz` |
| Użyć konkretnego klucza SSH | `.\install.bat -Klucz C:\sciezka\klucz.pub` |

Instalator prowadzi Cię sam i numeruje kroki. Robi kolejno:

1. Sprawdza, czy pliki paczki są kompletne.
2. Dopisuje Twój klucz SSH, jeśli go masz (`%USERPROFILE%\.ssh\id_ed25519.pub`). Bez klucza zalogujesz się hasłem.
3. Czeka do 10 minut na modem w fastboot. Gdy coś jest nie tak, podpowiada, co zrobić: inny port, sterownik albo komenda z kroku 2.
4. Pyta o potwierdzenie: wpisz `TAK`.
5. Zapisuje system (3–5 minut). **Nie odłączaj wtedy modemu.**
6. Czeka, aż modem wystartuje, i pokazuje, jak się zalogować.

**Tryb pełny** dodatkowo:

- wgrywa bootloader lk2nd;
- zapisuje kopię danych radiowych sticka w folderze `kopia-<numer>-<data>`;
- zmienia tablicę partycji.

Jeśli kopia się nie uda, instalator przerywa przed jakąkolwiek zmianą partycji.

> **Folder `kopia-…` zawiera IMEI i kalibrację radia tego sticka.** Przechowuj go bezpiecznie i nie udostępniaj.

## Krok 4. Pierwsze logowanie

Logujesz się przez **kabel USB** (przez Wi-Fi SSH jest zablokowane).

💻
```powershell
ssh user@192.168.200.1
```

1. Przy pytaniu „Are you sure you want to continue connecting” wpisz `yes`.
2. Hasło: **`1234567890`**. Jeśli instalator dopisał Twój klucz, hasło nie jest potrzebne.
3. System każe od razu zmienić hasło:
   - `Current password`: wpisz `1234567890`;
   - `New password` i `Retype new password`: wpisz dwa razy swoje nowe hasło.

   Znaki hasła się nie wyświetlają, to normalne. Jeśli po zmianie połączenie się zamknie, zaloguj się jeszcze raz nowym hasłem.
4. Zobaczysz powitanie z **nazwą i hasłem Wi-Fi** oraz menu klucza SSH:
   - **1**: wklejasz klucz publiczny z komputera (zawartość pliku `.pub`);
   - **2**: modem tworzy nowy klucz i raz pokazuje klucz prywatny. Postępuj według wskazówek na ekranie: skopiuj klucz i zapisz go na komputerze jedną komendą z ekranu;
   - **3**: pomijasz; klucz dodasz kiedy indziej komendą 📶 `uz801-klucz`.

**Przydatne komendy 📶 na modemie:**

```
cat ~/hotspot-haslo.txt      # nazwa i hasło Wi-Fi
uz801-klucz                  # dodanie klucza SSH
sudo verify-hardening        # kontrola systemu (oczekiwane: FAIL=0)
sudo systemctl reboot        # restart modemu
```

**Klucz z komputera jedną komendą 💻** (po pierwszej zmianie hasła):

```powershell
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh user@192.168.200.1 uz801-klucz dodaj
```

**Adresy:**

- modem przez USB: `192.168.200.1`;
- modem w sieci Wi-Fi: `192.168.100.1`.

Komputer i telefony dostają adresy automatycznie.

## Krok 5. Internet LTE

1. Odłącz modem od USB.
2. Włóż kartę SIM: rozmiar **mini-SIM**, stykami w dół, do oporu.
3. Podłącz modem. Połączenie `lte` wstaje samo po ok. minucie.

Sprawdzenie 📶:

```
mmcli -m any | grep -E "state|operator name|signal quality"
```

Prawidłowo: `state: connected` i nazwa operatora.

Operator wymaga innego APN niż `internet`? Wpisz 📶:

```
sudo nmcli connection modify lte gsm.apn TWOJ_APN
sudo nmcli connection up lte
```

---

## Rozwiązywanie problemów

**Instalator czeka i pisze „Modem uruchomił zwykły system”.** Modem nie wszedł w fastboot. Użyj komendy z kroku 2 w drugim oknie PowerShella. Instalator czeka dalej i ruszy sam.

**„Unknown USB Device” albo brak modemu w fastboot.** Podłącz modem bezpośrednio do portu w komputerze, bez huba. Spróbuj innego portu i sprawdź sterownik (krok 2). Jeśli modem był wiele razy podłączany i odłączany, często pomaga restart komputera.

**„Connection reset” przy logowaniu.** Modem przyjmuje tylko jedno połączenie SSH naraz. Zamknij drugie okno SSH i spróbuj ponownie po ok. 30 sekundach.

**SSH pisze `REMOTE HOST IDENTIFICATION HAS CHANGED`.** Nowy system ma nowy klucz. Instalator usuwa stary wpis sam; gdyby został, wpisz 💻:

```powershell
ssh-keygen -R 192.168.200.1
```

**Modem offline** (`mmcli` pokazuje `state: failed` albo `disabled`). Firmware modemu nie pasuje do tego egzemplarza. Potrzebny jest obraz jego fabrycznej partycji `modem`: plik `modem.img` z folderu `kopia-…` z trybu pełnego albo z kopii zrobionej przy wcześniejszej instalacji OpenStick.

💻
```powershell
scp kopia-NUMER-DATA\modem.img user@192.168.200.1:
```

📶
```
sudo uz801-modem-fw ~/modem.img
sudo systemctl reboot
```

Poprzedni firmware zostaje zachowany, a cofnięcie jest w `/var/lib/uz801-modem-fw/`.

**Karta SIM niewidoczna** (`sim-missing`, `no-atr-received`). To problem mechaniczny:

- użyj karty mini-SIM; adaptery nano często tracą kontakt;
- sprawdź ułożenie i dociśnięcie karty;
- wkładaj ją przy odłączonym modemie.

**Modem nie startuje** (diody nie świecą). Wejdź w fastboot przyciskiem (krok 2) i wybierz jedno z poniższych:

- Ponów instalację: `.\install.bat`.
- Uruchom obraz ratunkowy. Działa tylko z pamięci RAM, niczego nie zapisuje i naprawia uszkodzone dowiązanie `/lib`:

  💻
  ```powershell
  .\narzedzia\fastboot.exe boot obrazy\awaryjne\rescue-boot.img
  ```
- Wgraj zapasowe jądro 6.7:

  💻
  ```powershell
  .\narzedzia\fastboot.exe flash boot obrazy\awaryjne\boot-6.7.0-rc4.img
  ```

**Wycofanie utwardzenia.** 📶 `sudo hardening-rollback` przywraca konfigurację OpenStick. Uwaga: wraca wtedy domyślne hasło Wi-Fi `1234567890`.

---

## Linux

```
sudo apt install fastboot
sudo ./install.sh              # aktualizacja
sudo ./install.sh pelny        # tryb pełny
./install.sh sprawdz           # tylko sprawdzenie
sudo KLUCZ=/home/ja/.ssh/inny.pub ./install.sh
```

Pod `sudo` instalator bierze klucz z katalogu domowego użytkownika, który uruchomił `sudo`. Jeśli plik nie jest wykonywalny, użyj `bash install.sh`.
