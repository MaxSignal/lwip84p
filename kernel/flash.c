/* flash.c - writing flash pages the OS image leaves free (for data that
 * must outlast the batteries).
 *
 * Port 14h, which lets flash be written, may only be set from the
 * privileged page (3Ch, 7Ch on the SE: tools/mkpriv.py, in the OS upgrade
 * as page 1Ch: tools/upgrade_rom.py); the flash chip cannot be read while
 * it programs or erases, so the work is done from RAM with interrupts off
 * (platform/os/flash.s).
 *
 * A mark in extended RAM (kept through a reset) while that happens: if it
 * is still there at start, writing flash reset the calculator (this
 * hardware does it otherwise), and it is not tried again, rather than
 * resetting at every start.  Batteries out clear it. */
#include <string.h>
#include "hw.h"
#include "kernel.h"

#ifdef TI84P_APP
uint8_t k_flash_ok(void)
{
    return 0;                           /* TI-OS keeps flash to itself */
}

void k_flash_program(uint8_t page, uint16_t addr, const void *src, uint16_t len)
{
    (void)page;
    (void)addr;
    (void)src;
    (void)len;
}

void k_flash_erase(uint8_t page)
{
    (void)page;
}
#else
extern uint8_t fl_op, fl_page, fl_priv;
extern uint16_t fl_addr, fl_src, fl_n;
void flash_go(void);

static uint8_t state;                   /* 0 not checked, 1 ok, 2 not */
static const char mark[4] = {'F', 'L', 'S', 'H'};

uint8_t k_flash_ok(void)
{
    if (!state) {
        char sig[8];
        fl_priv = (port_hw_type & 1) ? 0x7C : 0x3C;
        far_read(fl_priv, 0x4100, sig, 8);
        state = memcmp(sig, "LW84PRIV", 8) == 0 ? 1 : 2;
        xram_read(XRAM_FLASH_MARK, sig, 4);
        if (memcmp(sig, mark, 4) == 0)
            state = 2;
    }
    return state == 1;
}

static void go(void)
{
    static const char none[4] = {0, 0, 0, 0};
    if (!k_flash_ok())
        return;
    xram_write(XRAM_FLASH_MARK, mark, 4);
    flash_go();
    xram_write(XRAM_FLASH_MARK, none, 4);
}

void k_flash_program(uint8_t page, uint16_t addr, const void *src, uint16_t len)
{
    fl_op = 0;
    fl_page = page;
    fl_addr = addr;
    fl_src = (uint16_t)src;
    fl_n = len;
    go();
}

void k_flash_erase(uint8_t page)
{
    fl_op = 1;
    fl_page = page;
    fl_addr = 0x4000;
    go();
}
#endif
