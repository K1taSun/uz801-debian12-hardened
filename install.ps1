<#
  Instalator obrazu UZ801 Debian 12 (utwardzony, jadro 6.12.121-uz801) - Windows.

  .\install.ps1                         tryb "aktualizacja": stick ma juz OpenStick (lk2nd) -> boot + rootfs
  .\install.ps1 -Tryb pelny             stick z fabrycznym Androidem -> bootloader, partycje, boot + rootfs
  .\install.ps1 -Klucz C:\sciezka\id_ed25519.pub
  .\install.ps1 -Sprawdz                tylko sprawdzenie (pliki, klucz, modem) - nic nie zapisuje
  .\install.ps1 -BezPytania             bez pytania TAK (do skryptow)
  .\install.ps1 -Fastboot C:\...\fastboot.exe   inny program fastboot (domyslnie narzedzia\fastboot.exe)

  Logowanie: klucz SSH ed25519 (jesli jest - dopisywany do boot.img) albo haslo 1234567890,
  ktore system kaze zmienic przy pierwszym logowaniu.
  Szczegoly: INSTALACJA.md.
#>
param(
    [ValidateSet('aktualizacja', 'pelny')] [string]$Tryb = 'aktualizacja',
    [string]$Klucz = (Join-Path $env:USERPROFILE '.ssh\id_ed25519.pub'),
    [switch]$BezPytania,
    [switch]$Sprawdz,
    [string]$Fastboot = ''
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$Root = $PSScriptRoot
$FB = if ($Fastboot) { $Fastboot } else { Join-Path $Root 'narzedzia\fastboot.exe' }
$BootSrc = Join-Path $Root 'obrazy\boot-6.12.121-uz801.img'
$Rootfs = Join-Path $Root 'obrazy\rootfs.img'
$Base = Join-Path $Root 'base'
$ModemIP = '192.168.200.1'
$Start = Get-Date
$script:Krok = 0
$KrokiRazem = if ($Tryb -eq 'pelny') { 7 } else { 4 }

function Info($m) { Write-Host "[uz801] $m" -ForegroundColor Cyan }
function Uwaga($m) { Write-Host "[uz801] $m" -ForegroundColor Yellow }
function Krok($m) { $script:Krok++; Write-Host ""; Write-Host "=== Krok $($script:Krok)/$KrokiRazem : $m ===" -ForegroundColor Green }
function Fail($m) { Write-Host ""; Write-Host "[uz801] BLAD: $m" -ForegroundColor Red; exit 1 }

function Get-FbOutput([string[]]$A) {
    # fastboot pisze na stderr; w PS 5.1 przy ErrorActionPreference=Stop przekierowanie 2>&1 przerwaloby skrypt
    $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $out = @(& $FB @A 2>&1 | ForEach-Object { "$_" }); $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = $eap }
    return @{ Out = $out; Code = $code }
}

function Invoke-Fb {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$A)
    Write-Host "  fastboot $($A -join ' ')" -ForegroundColor DarkGray
    $r = Get-FbOutput $A
    $r.Out | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
    if ($r.Code -ne 0) { Fail "fastboot $($A -join ' ') zakonczyl sie kodem $($r.Code). Nie odlaczaj modemu - uruchom instalator ponownie (INSTALACJA.md, 'Rozwiazywanie problemow')." }
    return $r.Out
}

function Test-Ping([string]$Ip) {
    try { return ((New-Object System.Net.NetworkInformation.Ping).Send($Ip, 700).Status -eq 'Success') } catch { return $false }
}

# Co Windows widzi na USB - podpowiedz, gdy modem nie jest w trybie fastboot.
function Get-UsbHint {
    $dev = @()
    try { $dev = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.InstanceId -like 'USB\*' }) } catch { return $null }
    if ($dev | Where-Object { $_.InstanceId -match 'VID_18D1&PID_D00D' -and $_.Status -ne 'OK' }) {
        return "Windows widzi modem w trybie fastboot, ale bez sterownika. Zainstaluj sterownik (INSTALACJA.md, krok 2)."
    }
    if ((Test-Ping $ModemIP) -or ($dev | Where-Object { $_.InstanceId -match 'VID_1D6B&PID_0104' })) {
        return "Modem uruchomil zwykly system (siec USB), a nie fastboot. Najprosciej przelaczysz go komenda:`n           ssh -t user@$ModemIP `"sudo systemctl reboot bootloader`""
    }
    if ($dev | Where-Object { $_.InstanceId -match 'VID_05C6&PID_(90B6|F00E|9091)' }) {
        return "Modem dziala na fabrycznym Androidzie. Przelacz go: narzedzia\adb.exe reboot bootloader (INSTALACJA.md, krok 2)."
    }
    # tylko swiezo podlaczone (ostatnie 15 min) - stare "Unknown USB Device" to zwykle inne urzadzenie
    $swieze = $dev | Where-Object { $_.InstanceId -match 'VID_0000' -or $_.FriendlyName -match 'Unknown USB Device' } | Where-Object {
        try { ((Get-Date) - [datetime](Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_LastArrivalDate -ErrorAction Stop).Data).TotalMinutes -lt 15 } catch { $false } }
    if ($swieze) {
        return "Windows widzi 'Unknown USB Device' - polaczenie USB nie dziala. Podlacz modem BEZPOSREDNIO do portu w komputerze (bez huba / przejsciowki), sprobuj innego portu."
    }
    return "Windows nie widzi modemu na USB. Wyjmij go i wloz ponownie do oporu, sprobuj innego portu w komputerze; potem wejdz w fastboot (INSTALACJA.md, krok 2)."
}

function Wait-Fastboot([int]$Sek = 600) {
    $ostatnia = ''
    for ($i = 0; $i -lt $Sek; $i += 2) {
        $d = ((Get-FbOutput @('devices')).Out | Out-String).Trim()
        if ($d -match '(\S+)\s+fastboot') { return $Matches[1] }
        if ($i % 20 -eq 0) {
            $h = Get-UsbHint
            if ($h -and $h -ne $ostatnia) { Uwaga $h; $ostatnia = $h }
            elseif ($i -gt 0) { Write-Host ("  ...czekam na tryb fastboot ({0} s / {1} s)" -f $i, $Sek) -ForegroundColor DarkGray }
        }
        Start-Sleep -Seconds 2
    }
    Fail "modem nie pojawil sie w trybie fastboot w ciagu $Sek s. $(Get-UsbHint)"
}

if (-not (Test-Path $FB)) { Fail "brak programu fastboot: $FB" }

# --- 1. pliki i sumy kontrolne ---------------------------------------------------------------
Krok "sprawdzanie plikow paczki (ok. 30 s)"
$sumsFile = Join-Path $Root 'SHA256SUMS'
if (-not (Test-Path $sumsFile)) { Fail "brak pliku SHA256SUMS - paczka jest niekompletna" }
$sums = Get-Content $sumsFile | Where-Object { $_ -match '^[0-9a-f]{64}  ' }
foreach ($line in $sums) {
    $hash, $rel = $line -split '  ', 2
    $p = Join-Path $Root ($rel -replace '/', '\')
    if (-not (Test-Path $p)) { Fail "brak pliku $rel - rozpakuj cala paczke ponownie" }
    if ($Tryb -eq 'aktualizacja' -and $rel -like 'base/*') { continue }
    $h = (Get-FileHash -Algorithm SHA256 $p).Hash.ToLower()
    if ($h -ne $hash) { Fail "zla suma kontrolna: $rel (plik uszkodzony - pobierz paczke ponownie)" }
}
Info "pliki OK"

# Obraz systemu w repozytorium git jest spakowany (gzip) i podzielony na czesci < 50 MB (limit GitHuba).
if (-not (Test-Path $Rootfs)) {
    $czesci = @(Get-ChildItem (Join-Path $Root 'obrazy') -Filter 'rootfs.img.gz.part*' -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($czesci.Count -eq 0) { Fail "brak obrazu systemu (obrazy\rootfs.img albo obrazy\rootfs.img.gz.part*) - pobierz paczke ponownie" }
    $wzor = ((Get-Content (Join-Path $Root 'obrazy\rootfs.img.sha256') -TotalCount 1) -split '\s+')[0]
    $Rootfs = Join-Path $Root 'praca\rootfs.img'
    if ($Sprawdz) {
        Info "obraz systemu: $($czesci.Count) czesci, zostanie zlozony przy instalacji"
    } elseif ((Test-Path $Rootfs) -and (Get-FileHash -Algorithm SHA256 $Rootfs).Hash.ToLower() -eq $wzor) {
        Info "obraz systemu juz zlozony: $Rootfs"
    } else {
        Info "skladam obraz systemu z $($czesci.Count) czesci (ok. 1 minuty)"
        New-Item -ItemType Directory -Force (Join-Path $Root 'praca') | Out-Null
        $gz = "$Rootfs.gz"
        $w = [IO.File]::Create($gz)
        try { foreach ($c in $czesci) { $r = [IO.File]::OpenRead($c.FullName); try { $r.CopyTo($w) } finally { $r.Close() } } } finally { $w.Close() }
        $r = [IO.File]::OpenRead($gz); $w = [IO.File]::Create($Rootfs)
        try { $g = New-Object IO.Compression.GZipStream($r, [IO.Compression.CompressionMode]::Decompress); $g.CopyTo($w); $g.Close() } finally { $w.Close(); $r.Close() }
        Remove-Item $gz
        if ((Get-FileHash -Algorithm SHA256 $Rootfs).Hash.ToLower() -ne $wzor) { Remove-Item $Rootfs; Fail "zlozony obraz systemu ma zla sume kontrolna - pobierz paczke ponownie" }
        Info "obraz systemu zlozony i sprawdzony"
    }
}

# --- 2. klucz SSH -> linia polecen jadra w boot.img -------------------------------------------
Krok "klucz SSH i obraz jadra"
$k = $null
if (Test-Path $Klucz) {
    $k = (Get-Content $Klucz -TotalCount 1).Trim() -split '\s+'
    if ($k.Count -lt 2 -or $k[0] -notin @('ssh-ed25519', 'sk-ssh-ed25519@openssh.com') -or $k[1] -notmatch '^[A-Za-z0-9+/]+=*$') {
        Fail "plik $Klucz nie jest kluczem publicznym ed25519 (system przyjmuje tylko ed25519; nowy klucz: ssh-keygen -t ed25519)"
    }
    Info "klucz SSH: $Klucz - bedziesz mogl logowac sie tym kluczem"
} else {
    Uwaga "nie znaleziono klucza $Klucz"
    $inne = @(Get-ChildItem (Join-Path $env:USERPROFILE '.ssh') -Filter '*.pub' -ErrorAction SilentlyContinue |
        Where-Object { (Get-Content $_.FullName -TotalCount 1) -match '^(sk-)?ssh-ed25519' })
    if ($inne.Count -gt 0) {
        Uwaga "na komputerze sa inne klucze ed25519: $((@($inne | Select-Object -First 5 | ForEach-Object { $_.Name })) -join ', ')"
        Uwaga "aby uzyc jednego z nich, przerwij (Ctrl+C) i uruchom: install.bat -Klucz $(Join-Path $env:USERPROFILE '.ssh')\NAZWA.pub"
    }
    Uwaga "instaluje bez klucza: zalogujesz sie haslem 1234567890 (system kaze je zmienic przy pierwszym logowaniu)"
}
$Work = Join-Path $Root 'praca'
New-Item -ItemType Directory -Force $Work | Out-Null
$Boot = Join-Path $Work 'boot-z-kluczem.img'
$b = [IO.File]::ReadAllBytes($BootSrc)
if ([Text.Encoding]::ASCII.GetString($b, 0, 8) -ne 'ANDROID!') { Fail 'boot.img bez naglowka ANDROID!' }
$end = 64; while ($end -lt 576 -and $b[$end] -ne 0) { $end++ }
$cmd = [Text.Encoding]::ASCII.GetString($b, 64, $end - 64)
$cmd = ($cmd -replace '\s*uz801\.key=\S+', '')
if ($k) { $cmd += " uz801.key=$($k[0]),$($k[1])" }
$cb = [Text.Encoding]::ASCII.GetBytes($cmd)
if ($cb.Length -ge 512) { Fail 'linia polecen jadra za dluga' }
for ($i = 64; $i -lt 576; $i++) { $b[$i] = 0 }
[Array]::Copy($cb, 0, $b, 64, $cb.Length)
[IO.File]::WriteAllBytes($Boot, $b)
Info "obraz jadra przygotowany: $Boot"

# --- 3. urzadzenie ---------------------------------------------------------------------------
Krok "polaczenie z modemem w trybie fastboot"
if ($Sprawdz) {
    $d = ((Get-FbOutput @('devices')).Out | Out-String).Trim()
    if ($d -notmatch '(\S+)\s+fastboot') {
        Uwaga "modem nie jest teraz w trybie fastboot. $(Get-UsbHint)"
        Info "SPRAWDZENIE ZAKONCZONE: paczka i klucz OK, nic nie zapisano."
        exit 0
    }
    $serial = $Matches[1]
} else {
    Write-Host "Wprowadz modem w tryb fastboot (INSTALACJA.md, krok 2). Czekam do 10 minut..." -ForegroundColor Yellow
    if ($Tryb -eq 'pelny') {
        Uwaga "TRYB PELNY usuwa Androida i zmienia tablice partycji. Dane radiowe (EFS/IMEI)"
        Uwaga "tego sticka zostana zgrane do folderu kopia-* i zapisane z powrotem."
    }
    $serial = Wait-Fastboot 600
}
Info "znaleziono modem: $serial"

if ($Tryb -eq 'aktualizacja' -or $Sprawdz) {
    $pv = ((Get-FbOutput @('getvar', 'partition-size:rootfs')).Out | Out-String)
    $maRootfs = $pv -match 'partition-size:rootfs:\s*(0x[0-9a-fA-F]+)'
    if ($maRootfs) { $part = [Convert]::ToInt64($Matches[1], 16) }
    if ($Sprawdz) {
        if ($maRootfs) { Info "modem ma uklad OpenStick (partycja rootfs $([math]::Round($part / 1MB)) MiB) - pasuje tryb: aktualizacja" }
        else { Info "modem nie ma partycji rootfs (fabryczny uklad) - potrzebny tryb: install.bat -Tryb pelny" }
        Info "SPRAWDZENIE ZAKONCZONE: nic nie zapisano."
        exit 0
    }
    if (-not $maRootfs) { Fail "modem nie ma partycji rootfs (fabryczny Android?). Uzyj: install.bat -Tryb pelny" }
}

if (-not $BezPytania) {
    Write-Host ""
    Write-Host "Instalacja nadpisze system na modemie $serial (tryb: $Tryb)." -ForegroundColor Yellow
    $a = Read-Host "Wpisz TAK i nacisnij Enter, aby kontynuowac"
    if ($a.Trim().ToUpper() -ne 'TAK') { Fail 'przerwano - nic nie zostalo zapisane' }
}

if ($Tryb -eq 'pelny') {
    $Kopia = Join-Path $Root ("kopia-$serial-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    New-Item -ItemType Directory -Force $Kopia | Out-Null
    Krok "bootloader lk2nd"
    Invoke-Fb erase boot | Out-Null
    Invoke-Fb flash aboot (Join-Path $Base 'aboot.bin') | Out-Null
    Invoke-Fb reboot | Out-Null
    Start-Sleep -Seconds 5
    $serial = Wait-Fastboot 120

    Krok "kopia danych radiowych tego sticka -> $Kopia"
    # EFS (IMEI, kalibracja radia) + fabryczny firmware modemu + persist
    $sizes = @{ fsc = 1024; fsg = 1572864; modemst1 = 1572864; modemst2 = 1572864 }
    foreach ($p in @('fsc', 'fsg', 'modemst1', 'modemst2')) {
        $f = Join-Path $Kopia "$p.img"
        Invoke-Fb oem dump $p | Out-Null
        Invoke-Fb get_staged $f | Out-Null
        if (-not (Test-Path $f) -or (Get-Item $f).Length -lt $sizes[$p]) { Fail "nie udalo sie zgrac partycji $p - przerywam (nadpisany zostal tylko bootloader; uruchom instalator ponownie)" }
    }
    # opcjonalne: fabryczny firmware modemu (do uz801-modem-fw) i persist - tylko na fabrycznym ukladzie partycji
    foreach ($p in @('modem', 'persist')) {
        $f = Join-Path $Kopia "$p.img"
        $r1 = Get-FbOutput @('oem', 'dump', $p)
        $r2 = if ($r1.Code -eq 0) { Get-FbOutput @('get_staged', $f) } else { $r1 }
        if ($r2.Code -ne 0 -or -not (Test-Path $f)) { Write-Host "  (brak partycji $p - pomijam)" -ForegroundColor DarkYellow; Remove-Item -ErrorAction SilentlyContinue $f }
    }
    Get-ChildItem $Kopia -File | ForEach-Object { "{0}  {1}" -f (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLower(), $_.Name } |
        Set-Content -Encoding ascii (Join-Path $Kopia 'SHA256SUMS')
    Invoke-Fb erase boot | Out-Null
    Invoke-Fb reboot bootloader | Out-Null
    Start-Sleep -Seconds 5
    $serial = Wait-Fastboot 120

    Krok "tablica partycji i firmware startowy"
    Invoke-Fb flash partition (Join-Path $Base 'gpt_both0.bin') | Out-Null
    Invoke-Fb flash hyp (Join-Path $Base 'hyp.mbn') | Out-Null
    Invoke-Fb flash rpm (Join-Path $Base 'rpm.mbn') | Out-Null
    Invoke-Fb flash sbl1 (Join-Path $Base 'sbl1.mbn') | Out-Null
    Invoke-Fb flash tz (Join-Path $Base 'tz.mbn') | Out-Null
    foreach ($p in @('fsc', 'fsg', 'modemst1', 'modemst2')) { Invoke-Fb flash $p (Join-Path $Kopia "$p.img") | Out-Null }
    Invoke-Fb flash aboot (Join-Path $Base 'aboot.bin') | Out-Null
    Invoke-Fb flash cdt (Join-Path $Base 'sbc_1.0_8016.bin') | Out-Null
    Invoke-Fb erase boot | Out-Null
    Invoke-Fb erase rootfs | Out-Null
    Invoke-Fb reboot | Out-Null
    Start-Sleep -Seconds 5
    $serial = Wait-Fastboot 120

    $pv = ((Get-FbOutput @('getvar', 'partition-size:rootfs')).Out | Out-String)
    if ($pv -notmatch 'partition-size:rootfs:\s*(0x[0-9a-fA-F]+)') { Fail "po zmianie tablicy partycji brak partycji rootfs - uruchom: install.bat (tryb aktualizacja)" }
    $part = [Convert]::ToInt64($Matches[1], 16)
}

# --- 4. rootfs + boot ------------------------------------------------------------------------
$need = [Int64](Get-Content (Join-Path $Root 'obrazy\rootfs.size'))
if ($part -lt $need) { Fail "partycja rootfs ($part B) mniejsza niz system plikow obrazu ($need B)" }

Krok "zapis systemu (3-5 minut) - NIE ODLACZAJ MODEMU"
Invoke-Fb '-S' '200M' flash rootfs $Rootfs | Out-Null
Invoke-Fb flash boot $Boot | Out-Null
Invoke-Fb reboot | Out-Null
Info ("zapis zakonczony po {0:mm\:ss} min" -f ((Get-Date) - $Start))

# --- 5. pierwszy start -----------------------------------------------------------------------
Write-Host ""
Info "czekam na pierwszy start modemu (do 3 minut)..."
$up = $false
for ($i = 0; $i -lt 180; $i += 3) { if (Test-Ping $ModemIP) { $up = $true; break }; Start-Sleep -Seconds 3 }
# Nowy system ma nowy klucz hosta - stary wpis w known_hosts blokowalby logowanie.
$kh = Join-Path $env:USERPROFILE '.ssh\known_hosts'
if ((Test-Path $kh) -and (Get-Command ssh-keygen -ErrorAction SilentlyContinue)) {
    $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    & ssh-keygen -R $ModemIP 2>&1 | Out-Null
    $ErrorActionPreference = $eap
    Info "usunieto stary klucz hosta $ModemIP z known_hosts (nowy system = nowy klucz)"
}

Write-Host ""
if ($up) { Write-Host "=== GOTOWE - modem dziala ===" -ForegroundColor Green }
else { Write-Host "=== ZAPIS GOTOWY - modem jeszcze nie odpowiada (pierwszy start moze potrwac dluzej; odlacz i podlacz go, jesli po 5 min nadal nic) ===" -ForegroundColor Yellow }
Write-Host ""
Write-Host "Teraz zaloguj sie (przez kabel USB):"
Write-Host ""
Write-Host "    ssh user@$ModemIP" -ForegroundColor White
Write-Host ""
if ($k) { Write-Host "  Logujesz sie kluczem SSH (bez hasla) albo haslem 1234567890." }
else { Write-Host "  Haslo: 1234567890" }
Write-Host "  Przy pierwszym logowaniu system poprosi o zmiane hasla: wpisz 1234567890,"
Write-Host "  potem dwa razy nowe haslo. Potem zobaczysz nazwe i haslo Wi-Fi."
if ($Tryb -eq 'pelny') { Write-Host ""; Uwaga "Kopia danych radiowych tego sticka: $Kopia - przechowuj ja bezpiecznie, nie udostepniaj." }
exit 0
