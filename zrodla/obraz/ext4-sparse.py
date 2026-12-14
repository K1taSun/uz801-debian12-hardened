#!/usr/bin/env python3
"""ext4 -> obraz Android sparse zawierajacy WYLACZNIE bloki zajete wedlug map bitowych ext4.

img2simg zamienia kazdy blok zer na chunk FILL, ktory lk2nd zapisuje fizycznie (2+ GB zer
-> kilkanascie minut i wiecej). Ten program oznacza wolne bloki jako DONT_CARE (nic nie jest
zapisywane), a bloki zajete (dane, metadane, tablice i-wezlow, dziennik) zapisuje jako RAW
albo FILL. Dla grup z flaga BLOCK_UNINIT liczy metadane grupy jak jadro ext4.

  ext4-sparse.py build  RAW.ext4  WYJSCIE.simg
  ext4-sparse.py expand WEJSCIE.simg WYJSCIE.raw [bajt-tla-hex]   (test: wolne bloki = smieci)
"""
import struct
import sys

SPARSE_MAGIC = 0xED26FF3A
RAW, FILL, DONT_CARE = 0xCAC1, 0xCAC2, 0xCAC3
MAX_RAW = 64 * 1024 * 1024  # bajtow danych na jeden chunk RAW


def is_backup_group(g, sparse_super):
    if not sparse_super or g in (0, 1):
        return True
    for base in (3, 5, 7):
        n = base
        while n < g:
            n *= base
        if n == g:
            return True
    return False


def used_blocks(f):
    f.seek(1024)
    sb = f.read(1024)
    if struct.unpack_from('<H', sb, 0x38)[0] != 0xEF53:
        sys.exit('to nie jest ext2/3/4')
    blocks_lo, = struct.unpack_from('<I', sb, 0x04)
    first_data, log_bs, bpg = struct.unpack_from('<III', sb, 0x14)[0], struct.unpack_from('<I', sb, 0x18)[0], struct.unpack_from('<I', sb, 0x20)[0]
    feat_compat, feat_incompat, feat_ro = struct.unpack_from('<III', sb, 0x5C)
    reserved_gdt, = struct.unpack_from('<H', sb, 0xCE)
    desc_size, = struct.unpack_from('<H', sb, 0xFE)
    blocks_hi, = struct.unpack_from('<I', sb, 0x150)
    is64 = bool(feat_incompat & 0x80)
    bs = 1024 << log_bs
    total = blocks_lo | ((blocks_hi << 32) if is64 else 0)
    if not is64 or desc_size < 32:
        desc_size = 32
    ngroups = (total - first_data + bpg - 1) // bpg
    sparse_super = bool(feat_ro & 0x1)
    meta_bg = bool(feat_incompat & 0x10)
    if meta_bg:
        sys.exit('meta_bg nieobslugiwane')
    gdt_blocks = (ngroups * desc_size + bs - 1) // bs
    gdt_start = first_data + 1
    used = bytearray((total + 7) // 8)  # 1 = zajety

    def mark(b0, n):
        for b in range(b0, min(b0 + n, total)):
            used[b >> 3] |= 1 << (b & 7)

    mark(0, first_data + 1 + gdt_blocks + reserved_gdt)  # boot + superblok + GDT + zarezerwowane GDT
    for g in range(ngroups):
        f.seek(gdt_start * bs + g * desc_size)
        d = f.read(desc_size)
        bb = struct.unpack_from('<I', d, 0x00)[0]
        flags = struct.unpack_from('<H', d, 0x12)[0]
        if desc_size >= 64:
            bb |= struct.unpack_from('<I', d, 0x20)[0] << 32
        g0 = first_data + g * bpg
        glen = min(bpg, total - g0)
        if flags & 0x2:  # BLOCK_UNINIT: zajete tylko metadane kopii superbloku
            if is_backup_group(g, sparse_super):
                mark(g0, 1 + gdt_blocks + reserved_gdt)
            continue
        f.seek(bb * bs)
        bmp = f.read((glen + 7) // 8)
        for i in range(glen):
            if bmp[i >> 3] >> (i & 7) & 1:
                b = g0 + i
                used[b >> 3] |= 1 << (b & 7)
    return bs, total, used


def build(src, dst):
    with open(src, 'rb') as f:
        bs, total, used = used_blocks(f)
        chunks = []  # (typ, liczba_blokow, dane)
        b = 0
        nused = 0
        while b < total:
            u = used[b >> 3] >> (b & 7) & 1
            e = b
            while e < total and (used[e >> 3] >> (e & 7) & 1) == u and (not u or (e - b) * bs < MAX_RAW):
                e += 1
            if not u:
                chunks.append((DONT_CARE, e - b, b''))
            else:
                nused += e - b
                f.seek(b * bs)
                data = f.read((e - b) * bs)
                if data.count(0) == len(data):
                    chunks.append((FILL, e - b, b'\0\0\0\0'))
                else:
                    chunks.append((RAW, e - b, data))
            b = e
    with open(dst, 'wb') as o:
        o.write(struct.pack('<IHHHHIIII', SPARSE_MAGIC, 1, 0, 28, 12, bs, total, len(chunks), 0))
        for t, n, data in chunks:
            o.write(struct.pack('<HHII', t, 0, n, 12 + len(data)))
            o.write(data)
    print(f'{dst}: blokow {total}, zajetych {nused} ({nused * bs >> 20} MiB), chunkow {len(chunks)}')


def expand(src, dst, bg=0xA5):
    with open(src, 'rb') as f, open(dst, 'wb') as o:
        magic, _, _, fhs, chs, bs, total, nch, _ = struct.unpack('<IHHHHIIII', f.read(28))
        assert magic == SPARSE_MAGIC
        f.seek(fhs)
        junk = bytes([bg]) * (bs * 256)
        for _ in range(nch):
            t, _, n, tot = struct.unpack('<HHII', f.read(chs))
            data = f.read(tot - chs)
            if t == RAW:
                o.write(data)
            elif t == FILL:
                pat = data * (bs // 4)
                for _ in range(n):
                    o.write(pat)
            elif t == DONT_CARE:
                left = n * bs
                while left:
                    k = min(left, len(junk))
                    o.write(junk[:k])
                    left -= k
            else:
                sys.exit(f'nieznany chunk {t:#x}')
        assert o.tell() == total * bs


if __name__ == '__main__':
    if len(sys.argv) == 4 and sys.argv[1] == 'build':
        build(sys.argv[2], sys.argv[3])
    elif len(sys.argv) in (4, 5) and sys.argv[1] == 'expand':
        expand(sys.argv[2], sys.argv[3], int(sys.argv[4], 16) if len(sys.argv) == 5 else 0xA5)
    else:
        sys.exit(__doc__)
