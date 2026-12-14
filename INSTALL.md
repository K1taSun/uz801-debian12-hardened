# Installation, step by step (Windows)

**English** | [Polski](INSTALACJA.md)

**Time:** about 10 minutes (update) or 20 minutes (full mode).
**You need:** a Windows 10 or 11 computer, a UZ801 v3.0 stick and a free USB port **directly on the computer**. Hubs, adapters and monitor ports often do not work.

> Installation overwrites the system on the stick. Radio data (IMEI, calibration) is kept.

**Get the package:** on the repository page click **Code → Download ZIP** and unpack it (or use `git clone`). The unpacked folder is the "package folder" in this guide. On the first install the installer joins the system image from its parts, which takes about 1 minute.

Every command in this guide is marked with where to type it:

- 💻 **Computer:** a PowerShell window in the package folder. To open one, go to the package folder in File Explorer, right-click an empty spot and choose *Open in Terminal*.
- 📶 **Stick:** after you log in to the stick over `ssh` (step 4).

The installer is in Polish. Its parameters are `-Tryb pelny` (full mode), `-Sprawdz` (check only) and `-Klucz` (SSH key); answer `TAK` ("yes") when it asks for confirmation.

---

## Step 1. Check what is on the stick

| The stick runs… | How to tell | Install mode |
|---|---|---|
| OpenStick / Debian | After plugging in you get a 192.168.200.x USB network and `ssh user@192.168.200.1` works | **update** (default) |
| Stock Android | The vendor web page at http://192.168.100.1 | **full** |

Not sure? Do step 2, then run 💻 `.\install.bat -Sprawdz`. The installer tells you which mode you need and writes nothing.

## Step 2. Put the stick into fastboot mode

Fastboot is the service mode used to write the system.

**Stick with OpenStick / Debian (the reliable way, by command):**

💻
```powershell
ssh -t user@192.168.200.1 "sudo systemctl reboot bootloader"
```

Enter the password for `user` when asked (once or twice). The stick switches to fastboot within a few seconds.

**Without logging in, with the button:**

1. Unplug the stick.
2. Press and hold the reset button (it sits in a small hole; use a paperclip).
3. Keep holding it and plug the stick directly into the computer.
4. Hold for about 15 more seconds, then release.

If the stick boots normally (LEDs on, USB network up), try again or use the command above.

**Stock Android:**

1. Plug in the stick and open http://192.168.100.1/usbdebug.html in a browser (this enables ADB).
2. Run 💻 `.\narzedzia\adb.exe reboot bootloader`.

**Check:** 💻 `.\narzedzia\fastboot.exe devices` should print a serial number and the word `fastboot`.

If nothing shows up:

- **Device Manager shows "Unknown USB Device":** move the stick to another port directly on the computer.
- **"Android" with a yellow mark:** install the driver.
  1. Unpack `narzedzia\sterownik-usb.zip`.
  2. In Device Manager right-click "Android" and choose *Update driver → Browse my computer → Let me pick → Have Disk*.
  3. Select `android_winusb.inf` from the unpacked folder and pick **Android Bootloader Interface**.

## Step 3. Install

Double-click `install.bat` (update mode), or run it in PowerShell:

| What you want | Command 💻 |
|---|---|
| Update (stick runs OpenStick) | `.\install.bat` |
| Full mode (stock Android) | `.\install.bat -Tryb pelny` |
| Only check, write nothing | `.\install.bat -Sprawdz` |
| Use a specific SSH key | `.\install.bat -Klucz C:\path\key.pub` |

The installer guides you and numbers its steps. In order, it:

1. Checks that the package files are complete.
2. Adds your SSH key if you have one (`%USERPROFILE%\.ssh\id_ed25519.pub`). Without a key you log in with the password.
3. Waits up to 10 minutes for the stick in fastboot. If something is wrong it tells you what to do: another port, the driver, or the command from step 2.
4. Asks for confirmation: type `TAK`.
5. Writes the system (3 to 5 minutes). **Do not unplug the stick during this.**
6. Waits for the stick to boot and shows how to log in.

**Full mode** also:

- writes the lk2nd bootloader;
- backs up the stick's radio data to a `kopia-<serial>-<date>` folder;
- replaces the partition table.

If the backup fails, the installer stops before it changes any partition.

> **The `kopia-…` folder holds this stick's IMEI and radio calibration.** Keep it safe and do not share it.

## Step 4. First login

You log in over the **USB cable** (SSH is blocked over Wi-Fi).

💻
```powershell
ssh user@192.168.200.1
```

1. When asked "Are you sure you want to continue connecting", type `yes`.
2. Password: **`1234567890`**. If the installer added your key, no password is needed.
3. The system makes you change the password right away:
   - `Current password`: type `1234567890`;
   - `New password` and `Retype new password`: type your new password twice.

   The characters are not shown; that is normal. If the connection closes after the change, log in again with the new password.
4. You will see a welcome with the **Wi-Fi name and password** and an SSH key menu:
   - **1**: paste a public key from your computer (the contents of a `.pub` file);
   - **2**: the stick creates a new key pair and shows the private key once. Follow the on-screen steps: copy the key and save it on your computer with the one command shown;
   - **3**: skip; add a key later with 📶 `uz801-klucz`.

**Useful commands 📶 on the stick:**

```
cat ~/hotspot-haslo.txt      # Wi-Fi name and password
uz801-klucz                  # add an SSH key
sudo verify-hardening        # system check (expected: FAIL=0)
sudo systemctl reboot        # reboot the stick
```

**Add a key from your computer in one command 💻** (after the first password change):

```powershell
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh user@192.168.200.1 uz801-klucz dodaj
```

**Addresses:**

- the stick over USB: `192.168.200.1`;
- the stick on its Wi-Fi network: `192.168.100.1`.

Computers and phones get their addresses automatically.

## Step 5. LTE internet

1. Unplug the stick from USB.
2. Insert the SIM card: **mini-SIM** size, contacts facing down, all the way in.
3. Plug the stick in. The `lte` connection comes up on its own after about a minute.

Check 📶:

```
mmcli -m any | grep -E "state|operator name|signal quality"
```

Expected: `state: connected` and the operator name.

Does your carrier need an APN other than `internet`? Type 📶:

```
sudo nmcli connection modify lte gsm.apn YOUR_APN
sudo nmcli connection up lte
```

---

## Troubleshooting

**The installer waits and says the stick booted the normal system** ("Modem uruchomil zwykly system"). The stick did not enter fastboot. Run the command from step 2 in a second PowerShell window. The installer keeps waiting and continues on its own.

**"Unknown USB Device" or no stick in fastboot.** Plug the stick directly into a computer port, not a hub. Try another port and check the driver (step 2). If the computer has been plugged and unplugged many times, restarting it often helps.

**SSH says `REMOTE HOST IDENTIFICATION HAS CHANGED`.** The new system has a new host key. The installer removes the old entry itself; if it is still there, type 💻:

```powershell
ssh-keygen -R 192.168.200.1
```

**"Connection reset" when logging in.** The stick accepts only one SSH session at a time. Close the other SSH window and try again after about 30 seconds.

**Modem offline** (`mmcli` shows `state: failed` or `disabled`). The modem firmware does not match this stick. You need an image of its stock `modem` partition: `modem.img` from the `kopia-…` folder made in full mode, or from a backup taken when OpenStick was installed earlier.

💻
```powershell
scp kopia-SERIAL-DATE\modem.img user@192.168.200.1:
```

📶
```
sudo uz801-modem-fw ~/modem.img
sudo systemctl reboot
```

The previous firmware is kept, and the undo script is in `/var/lib/uz801-modem-fw/`.

**SIM card not detected** (`sim-missing`, `no-atr-received`). This is a mechanical problem:

- use a mini-SIM card; nano adapters often lose contact;
- check that the card sits the right way and is pushed fully in;
- insert it while the stick is unplugged.

**The stick does not boot** (no LEDs). Enter fastboot with the button (step 2) and choose one of these:

- Run the installer again: `.\install.bat`.
- Boot the rescue image. It runs from RAM only, writes nothing and repairs a broken `/lib` symlink:

  💻
  ```powershell
  .\narzedzia\fastboot.exe boot obrazy\awaryjne\rescue-boot.img
  ```
- Flash the fallback 6.7 kernel:

  💻
  ```powershell
  .\narzedzia\fastboot.exe flash boot obrazy\awaryjne\boot-6.7.0-rc4.img
  ```

**Undo the hardening.** 📶 `sudo hardening-rollback` restores the OpenStick configuration. Note: the Wi-Fi password then goes back to the default `1234567890`.

---

## Linux

```
sudo apt install fastboot
sudo ./install.sh              # update
sudo ./install.sh pelny        # full mode
./install.sh sprawdz           # check only
sudo KLUCZ=/home/me/.ssh/other.pub ./install.sh
```

Under `sudo` the installer takes the key from the home folder of the user who ran `sudo`. If the file is not executable, use `bash install.sh`.
