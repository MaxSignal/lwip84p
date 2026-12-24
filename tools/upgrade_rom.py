#!/usr/bin/env python3
"""upgrade_rom.py IN.rom PAGES.txt PRIV OUT.rom OUTPAGES.txt - the boot code
writes a page sent as 10h-1Fh to the top 16 pages of flash (30h-3Fh on the
TI-84 Plus), so the privileged page PRIV goes in the OS upgrade as page
PRIV - (pages - 20h): a copy of the image with it there."""
import sys

src, pl, priv, dst, opl = sys.argv[1:]
rom = bytearray(open(src, 'rb').read())
priv = int(priv, 16)
pages = len(rom) // 0x4000
sent = priv - (pages - 0x20)
assert 0x10 <= sent <= 0x1F
rom[sent * 0x4000:(sent + 1) * 0x4000] = rom[priv * 0x4000:(priv + 1) * 0x4000]
open(dst, 'wb').write(rom)
lst = sorted(set(int(p, 16) for p in open(pl).read().split()) - {priv} | {sent})
open(opl, 'w').write(' '.join('%02X' % p for p in lst) + '\n')
