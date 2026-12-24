#!/usr/bin/env python3
"""mkpriv.py OUT - the privileged flash page (3Ch on the TI-84 Plus, 7Ch on
the SE): port 14h, which lets flash be written, may only be written from
there.  Two routines, called from page 0 with the page in bank A:

  4000h  unlock flash, then RAM execution limits B (port 25h), C (26h)
  4010h  RAM execution limits B, C, then lock flash

and a signature at 4100h the OS checks before it calls them (a page left
by another OS has other code there).  kernel/flash.c, platform/os/flash.s.
"""
import sys

unlock = bytes([
    0x3E, 0x01,         # ld a, 1
    0x00, 0x00,         # nop; nop   (the sequence the hardware wants)
    0xED, 0x56,         # im 1
    0xF3,               # di
    0xD3, 0x14,         # out (14h), a
    0x78, 0xD3, 0x25,   # ld a, b; out (25h), a
    0x79, 0xD3, 0x26,   # ld a, c; out (26h), a
    0xC9])              # ret
lock = bytes([
    0x78, 0xD3, 0x25,
    0x79, 0xD3, 0x26,
    0xAF,               # xor a
    0x00, 0x00, 0xED, 0x56, 0xF3,
    0xD3, 0x14,
    0xC9])
page = bytearray(b'\xff' * 0x4000)
page[0:len(unlock)] = unlock
page[0x10:0x10 + len(lock)] = lock
page[0x100:0x108] = b'LW84PRIV'
open(sys.argv[1], 'wb').write(page)
