#!/usr/bin/env python3
"""Sklada boot.img (naglowek Android v0) dla UZ801 na wzor dzialajacego obrazu.

Wszystkie pola naglowka (adresy, rozmiar strony, cmdline, nazwa) sa kopiowane z obrazu
referencyjnego; zmieniaja sie tylko kernel (Image.gz + doklejony DTB), ramdisk i id (SHA1).

  make-bootimg.py selftest  REF.img
  make-bootimg.py build     REF.img Image.gz plik.dtb initrd.img WYJSCIE.img ["dopisek cmdline"]
  make-bootimg.py info      PLIK.img
"""
import hashlib
import struct
import sys

HDR = struct.Struct("<8s10I16s512s32s1024s")  # 1632 bajty, naglowek v0
BOOT_PART = 64 * 1024 * 1024                    # partycja boot na UZ801


def parse(path):
    data = open(path, "rb").read()
    f = list(HDR.unpack_from(data, 0))
    if f[0] != b"ANDROID!":
        sys.exit(f"{path}: brak magii ANDROID!")
    (_, ksz, kaddr, rsz, raddr, ssz, saddr, taddr, page, hver, osver,
     name, cmd, ident, xcmd) = f
    if hver != 0:
        sys.exit(f"{path}: naglowek v{hver}, obslugiwany tylko v0")
    def pages(n):
        return (n + page - 1) // page
    koff = page
    roff = koff + pages(ksz) * page
    soff = roff + pages(rsz) * page
    return dict(raw=data, fields=f, page=page, kernel=data[koff:koff + ksz],
                ramdisk=data[roff:roff + rsz], second=data[soff:soff + ssz],
                used=soff + pages(ssz) * page)


def image_id(kernel, ramdisk, second):
    h = hashlib.sha1()
    for blob in (kernel, ramdisk, second):
        h.update(blob)
        h.update(struct.pack("<I", len(blob)))
    return h.digest().ljust(32, b"\0")


def assemble(ref, kernel, ramdisk, append=""):
    f = list(ref["fields"])
    if append:
        cmd = f[12].rstrip(b"\0") + b" " + append.encode()
        if len(cmd) >= 512:
            sys.exit("cmdline za dluga")
        f[12] = cmd.ljust(512, b"\0")
    page = ref["page"]
    second = ref["second"]
    f[1] = len(kernel)
    f[3] = len(ramdisk)
    f[5] = len(second)
    f[13] = image_id(kernel, ramdisk, second)
    def pad(b):
        return b + b"\0" * ((-len(b)) % page)
    out = pad(HDR.pack(*f)) + pad(kernel) + pad(ramdisk) + pad(second)
    if len(out) > BOOT_PART:
        sys.exit(f"obraz {len(out)} B wiekszy niz partycja boot {BOOT_PART} B")
    return out


def info(path):
    r = parse(path)
    f = r["fields"]
    print(f"{path}: page={r['page']} kernel={f[1]}@{f[2]:#x} ramdisk={f[3]}@{f[4]:#x} "
          f"second={f[5]} tags={f[7]:#x} uzyte={r['used']} B")
    print("  cmdline:", f[12].rstrip(b"\0").decode())
    print("  id:", f[13][:20].hex())


def main(argv):
    if len(argv) == 3 and argv[1] == "selftest":
        ref = parse(argv[2])
        again = assemble(ref, ref["kernel"], ref["ramdisk"])
        if again != ref["raw"][:len(again)]:
            sys.exit("SELFTEST NIEUDANY: przebudowa referencji rozni sie od oryginalu")
        print(f"selftest OK: {len(again)} B identyczne z referencja")
    elif len(argv) in (7, 8) and argv[1] == "build":
        ref = parse(argv[2])
        kernel = open(argv[3], "rb").read() + open(argv[4], "rb").read()
        ramdisk = open(argv[5], "rb").read()
        if kernel[:2] != b"\x1f\x8b":
            sys.exit("kernel nie jest Image.gz (gzip)")
        append = argv[7] if len(argv) == 8 else ""
        open(argv[6], "wb").write(assemble(ref, kernel, ramdisk, append))
        info(argv[6])
    elif len(argv) == 3 and argv[1] == "info":
        info(argv[2])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
