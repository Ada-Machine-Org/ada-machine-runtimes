# ESP32-C3

`light_esp32c3`, `light_tasking_esp32c3` and [`embedded_esp32c3`](../embedded.md) run without ESP-IDF, FreeRTOS and second-stage boot loader: the boot ROM starts the program. There is no Wi-Fi and no Bluetooth, for these need Espressif's libraries on ESP-IDF.

No board has run these runtimes yet, see [STATUS.md](../STATUS.md).

## Settings

| Variable | Meaning |
|---|---|
| `Memory = "ram"` | Default. The boot ROM loads all of the program. At most 299 KB including the stacks; simple, and as fast as possible |
| `Memory = "flash"` | Code and constants stay in flash and are read through the cache. The start-up code and variables are in RAM |
| `CPU_MHz` | 160 (default), 80, or 40, which is the crystal and leaves the PLL alone |
| `Flash_MB` | Size of the flash, for `Memory = "flash"` |

Boards such as ESP32-C3-DevKitM-1, ESP32-C3-DevKitC-02, XIAO ESP32C3 and the "Super Mini" have 4 MB of flash and need no change. Chips with flash in the package (ESP32-C3FH4) too.

`Ada.Real_Time` runs from SYSTIMER at 16 MHz and does not depend on `CPU_MHz`. The counter has 52 bits: the time is right for 8.9 years after a reset.

If a board does not start, try `CPU_MHz = 40` first: setting up the PLL is the part that no simulator can check. The variable `__clock_status` says how it went: 1 as configured, 2 failed.

## Loading

[tools/esp_image.py](../../tools/esp_image.py) makes the image, [esptool](https://github.com/espressif/esptool) writes it. The image belongs at address 0, where ESP-IDF has its boot loader:

```bash
tools/esp_image.py --chip esp32c3 blinky.elf blinky.bin
```

```bash
esptool --chip esp32c3 write-flash 0x0 blinky.bin
```

This replaces the boot loader of an earlier ESP-IDF or Arduino program; flash that program again as a whole to get it back. If the board does not answer, hold BOOT (GPIO9 low) while it resets.

`esptool elf2image` cannot be used with `Memory = "flash"`. It expects a boot loader that reads its segments; here the program maps the flash itself, at the offset that the tool gives it.

For a trial without writing the flash, `Memory = "ram"` only:

```bash
esptool --chip esp32c3 --no-stub load-ram blinky.bin
```

## Reading the console

`Ada.Text_IO` writes into RAM in the format of SEGGER RTT; the UART and the USB device are not touched. The chip has a debug probe behind its USB pins (GPIO18 and GPIO19), so boards that connect these need no other. With probe-rs:

```bash
probe-rs attach --chip esp32c3 blinky.elf
```

With Espressif's OpenOCD, `board/esp32c3-builtin.cfg`:

```
rtt setup 0x3fc80000 0x5e700 "SEGGER RTT"
rtt start
rtt server start 9090 0
```

What the boot ROM writes to the UART and to USB at reset does not come from the runtime.

A fault writes one line and stops, or restarts the chip with `Restart_On_Fault = true`:

```
fault 00000007 pc 403812c4 value 3fc7fffc ra 403812f2
```

The numbers are `mcause`, `mepc`, `mtval` and the return address.

## Interrupts

`Ada.Interrupts.Names` has the 62 sources of the interrupt matrix. An ID is the number of the source in Espressif's manual plus 1, because the sources begin with 0 and an ID of GNAT does not. SYSTIMER target 0 belongs to the kernel. There are 15 interrupt priorities; handlers of the same priority share a line of the processor. A handler has to clear the request in its device.

## Limits

- `Interfaces.C` has no `long_double`: the C type has 128 bits, and no type of GNAT-LLVM for RISC-V is like it. A program that uses the name does not compile.
- The processor has no atomic instructions. The runtime supplies `__sync_*` and `__atomic_*`, which mask interrupts for a few instructions.
- The runtime turns the watchdogs off. An application that wants one turns it on.
- The voltage regulators stay as the boot ROM left them. ESP-IDF adjusts them from values in the eFuses.
- `Memory = "flash"`: while the application erases or writes the flash, no code there may run, and that includes handlers.
- Deep sleep, flash encryption and secure boot are not supported.
- Simulation needs Espressif's QEMU of 2026-04-17 or later (esp-develop-9.2.2-20260417). Older ones lose interrupts that arrive while they are masked. QEMU has no PLL, so `__clock_status` is 2 there. `RTS_QEMU` names the program for `tools/rts.py`.
