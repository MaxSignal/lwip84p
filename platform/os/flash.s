;; flash.s - programming and erasing flash (kernel/flash.c).
;; The flash chip cannot be read while it programs or erases, so the work is
;; done by a routine copied to RAM, with interrupts off; port 14h must allow
;; flash writes meanwhile, and only the privileged page may set it (and
;; the RAM execution limits, ports 25h/26h): tools/mkpriv.py.
;;
;; flash_go(): fl_op 0 programs fl_n bytes from fl_src (RAM) to fl_page:fl_addr
;; (4000h-7FFFh, not past the page), fl_op 1 erases the sector of
;; fl_page:fl_addr.  fl_priv is the privileged page.
	.module flash
	.globl	_flash_go
	.globl	_fl_op, _fl_page, _fl_addr, _fl_src, _fl_n, _fl_priv

	.area	_DATA
_fl_op::	.ds	1
_fl_page::	.ds	1
_fl_addr::	.ds	2
_fl_src::	.ds	2
_fl_n::		.ds	2
_fl_priv::	.ds	1
fl_old25:	.ds	1
fl_old26:	.ds	1
fl_ram:		.ds	ram_end - ram_code

	.area	_HOME
_flash_go::
	ld	a, i			; P/V: interrupts were on
	push	af
	di
	in	a, (0x06)
	push	af
	ld	hl, #ram_code
	ld	de, #fl_ram
	ld	bc, #ram_end - ram_code
	ldir
	;; the RAM chip's 1 KiB block of fl_ram: C000h- is RAM page 0,
	;; 8000h-BFFFh RAM page 1 (crt0.s)
	ld	a, #>fl_ram
	cp	#0xC0
	jr	c, 1$
	sub	#0xC0
	jr	2$
1$:	sub	#0x40
2$:	srl	a
	srl	a
	ld	b, a
	ld	c, a
	inc	c			; the routine may cross into the next block
	in	a, (0x25)
	ld	(fl_old25), a
	in	a, (0x26)
	ld	(fl_old26), a
	ld	a, (_fl_priv)
	out	(0x06), a
	call	0x4000			; unlock, limits B, C
	call	fl_ram
	ld	a, (_fl_priv)
	out	(0x06), a
	ld	a, (fl_old25)
	ld	b, a
	ld	a, (fl_old26)
	ld	c, a
	call	0x4010			; limits back, lock
	pop	af
	out	(0x06), a
	pop	af
	ret	po
	ei
	ret

;; copied to fl_ram: relative jumps only
ram_code:
	ld	a, (_fl_page)
	out	(0x06), a
	ld	hl, (_fl_addr)
	ld	a, (_fl_op)
	or	a
	jr	nz, 5$
	ld	de, (_fl_src)
	ld	bc, (_fl_n)
3$:	ld	a, b
	or	c
	ret	z
	ld	a, (de)
	inc	a
	jr	z, 6$			; FFh: nothing to program
	ld	a, #0xAA
	ld	(0x0AAA), a
	ld	a, #0x55
	ld	(0x0555), a
	ld	a, #0xA0
	ld	(0x0AAA), a
	ld	a, (de)
	ld	(hl), a
4$:	ld	a, (de)			; done when bit 7 reads as written
	xor	(hl)
	and	#0x80
	jr	z, 6$
	ld	a, (hl)
	bit	5, a			; timed out?
	jr	z, 4$
	ld	a, (de)
	xor	(hl)
	and	#0x80
	jr	z, 6$
	ld	a, #0xF0		; failed: back to reading
	ld	(hl), a
6$:	inc	hl
	inc	de
	dec	bc
	jr	3$
5$:	ld	a, #0xAA
	ld	(0x0AAA), a
	ld	a, #0x55
	ld	(0x0555), a
	ld	a, #0x80
	ld	(0x0AAA), a
	ld	a, #0xAA
	ld	(0x0AAA), a
	ld	a, #0x55
	ld	(0x0555), a
	ld	a, #0x30
	ld	(hl), a
7$:	ld	a, (hl)			; done when bit 7 reads 1
	bit	7, a
	ret	nz
	bit	5, a
	jr	z, 7$
	ld	a, (hl)
	bit	7, a
	ret	nz
	ld	a, #0xF0
	ld	(hl), a
	ret
ram_end:
