# ESP32 and ESP32-S3

Bare metal: no ESP-IDF, no FreeRTOS, no second-stage boot loader of Espressif. The boot loader in the ROM of the chip starts our own start code. There is no radio (WiFi, Bluetooth), because Espressif ships it only as a binary library for ESP-IDF.

| Runtime | Chip | Tasking |
|---|---|---|
| `light_esp32` | ESP32 (WROOM, WROVER, PICO, all revisions) | no |
| `light_tasking_esp32` | ESP32 | Jorvik |
| `embedded_esp32` | ESP32 | Jorvik, with [exceptions and a heap](../embedded.md) |
| `light_esp32s3` | ESP32-S3 | no |
| `light_tasking_esp32s3` | ESP32-S3 | Jorvik |
| `embedded_esp32s3` | ESP32-S3 | Jorvik, with exceptions and a heap |

They do not fit the ESP32-S2 or the chips with a RISC-V processor (C3, C6, H2, P4). Those for the ESP32 have passed the tests on an ESP32-CAM, those for the ESP32-S3 have not run on a board yet: see [STATUS.md](../STATUS.md#on-boards).

## Settings for a board

| Variable | Meaning |
|---|---|
| `CPU_MHz` | 80, 160 or 240; 0, the default, is 240 |
| `XTAL_MHz` | ESP32 only: the crystal, 24, 26 or 40 (default). The ESP32-S3 always has 40 |
| `Flash_MB` | Size of the flash, default 4 |
| `Run_From` | `flash` (default), or `ram`: the ROM copies the whole program to memory at reset. At most 128 KB of code on the ESP32; about 400 KB of code and data together on the ESP32-S3 |

`esptool flash-id` prints the crystal and the size of the flash of a board that is connected. The defaults are right for the common ESP32 boards with a WROOM-32 module. With a wrong `XTAL_MHz` the program runs, but too fast or too slow, and possibly beyond what the chip can do.

Examples: `light_tasking_esp32s3.Flash_MB = 8` for a module N8; `light_esp32.XTAL_MHz = 26` for a board with that crystal.

## Writing it to the board

```bash
tools/esp_image.py --chip esp32s3 blinky.elf blinky.bin
```

```bash
esptool --chip esp32s3 write-flash 0 blinky.bin
```

The image contains everything from address 0 on, so it replaces what was there: boot loader, partition table and program of ESP-IDF or Arduino. Writing one of those again brings them back. The ROM cannot be damaged. If esptool finds no chip, hold BOOT, press RESET, release BOOT.

The header asks for the slowest way to read the flash (DIO, 40 MHz), which works with every board. Do not let esptool change it (`--flash-mode qio`, `--flash-freq 80m`): four lines need the Quad Enable bit in the flash, and 80 MHz need a higher core voltage on the ESP32. The boot loader of ESP-IDF sets both, this runtime does not.

With a debug probe or the USB port of the ESP32-S3, OpenOCD of Espressif writes the same file: `program_esp blinky.bin 0x0 verify reset exit`.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (layout of SEGGER RTT), not to a UART: `esptool`, a serial monitor or the USB socket of an ESP32 board show only what the ROM prints. Two ways lead to the text:

- The application takes it from `Console_FIFO` and sends it over a UART or USB itself. That is the only way for an ESP32 board without a debug probe.
- A debugger. The ESP32-S3 has one built in, behind its USB pins; the ESP32 needs a JTAG adapter at GPIO 12 to 15. OpenOCD can read the memory of these processors only while they are halted, so do not use `rtt start` there. In a debugger, halt the program and look at `__console_up_data`:

```bash
openocd -f board/esp32s3-builtin.cfg
```

```
(gdb) target extended-remote :3333
(gdb) x/s &__console_up_data
```

A processor fault writes a line like `fault 00000009 cause 0000001c pc 4201004e address 00000000 ps ... lr ...`. `fault` is 8 or 9 for an exception, 10 for one inside another, 1 to 7 for an interrupt of that level without a handler; `cause` is EXCCAUSE and `address` EXCVADDR of the processor (0: illegal instruction, 9: unaligned access, 28: read from a forbidden address, 29: write to one). `llvm-symbolizer` finds the place for `pc` and `lr`. The same numbers stay in memory at `__fault_area`.

## What the runtime uses, and what it leaves

- **Clocks**: PLL, processor as set, bus (APB) 80 MHz. `System.Clock_Status.Current` says how it came up. `Reduced`: an ESP32 whose eFuses say that it is not made for 240 MHz runs with 160. `Failed`: the PLL of an ESP32-S3 did not start; the program runs from the crystal. `Ada.Real_Time` is right in both cases.
- **Timer**: with tasking, SYSTIMER with comparator 0 (ESP32-S3) or the timer LACT of timer group 0 (ESP32). LACT counts in 64 bits. SYSTIMER has 52 bits and counts 16 MHz: on the ESP32-S3 `Ada.Real_Time` is right for 8.9 years after a reset. The timers T0 and T1 of both groups, LEDC and MCPWM are free.
- **Interrupts**: the names in `Ada.Interrupts.Names` are the interrupt sources of the chip. There are three priorities, `Interrupt_Priority'First` to `'Last`. The runtime connects the source of a handler to a line of the processor by itself; do not write to the interrupt matrix. Each source is level-triggered: the handler has to make the peripheral withdraw its request, or it runs again for ever. For GPIO, UART, SPI and the like that is a write to the "clear" register.
- **Watchdogs**: the start code stops those that the ROM leaves running. The brown-out detector stays as the ROM has set it.
- **Code in memory**: subprograms in a section whose name begins with `.iram1.` are in internal memory also with `Run_From = "flash"`. Code that writes to the flash has to be there, with interrupts off, because the flash cannot be read meanwhile.

## Limits

- **One core.** The second one stays without a clock. `Max_CPUs = 2` does not compile.
- **Stack**: an interrupt stores all registers on the stack of the task it interrupts: more than 300 bytes, and more again when it leads to a task switch. Allow 600 for small tasks; this number is an estimate. A stack that overflows is not detected; it overwrites what is below.
- **Local objects** may have any `Alignment`, but above 16 only in a subprogram without parameters in memory (more than six words); the compiler reports an error there.
- **Vector instructions of the ESP32-S3**: their registers (Q0 to Q7 and the special ones) are not saved. Use them in one task only and in no interrupt handler. The compiler does not generate them by itself.
- **External memory** (PSRAM) is not set up.
- **Long_Float** is computed by software; only `Float` uses the FPU. The square root of `Float` is software too.
- **Flash encryption and secure boot** do not work with these images.
- **ESP32 errata**: the ones about two cores that use the bus or the cache at the same time cannot occur with one core. The one of PSRAM in revisions before 3 does not matter without PSRAM. No other needs a workaround that we know of.
- **Sleep modes** are not used. An idle program waits with `waiti`, which stops only the processor.

## How it is tested

QEMU of Espressif has both chips. Version 9.2.2 (`esp-develop-9.2.2-20260417`) runs the ROM, so header, loader, page table and start code are part of the test:

```bash
RTS_QEMU=<directory>/bin/qemu-system-xtensa tools/test_all.py esp32 esp32s3
```

The name is given that way because the QEMU of a Linux distribution has a program of the same name without these chips.

`tests/exceptions_deep` raises in recursions with more frames than there are register windows, in tasks that interrupt each other while they look for a handler. `tests/preemption` lets tasks and nested interrupts interrupt recursions with `Float`, so that a register, a register window or a stack that is not kept shows up. QEMU does not simulate clocks, voltage, flash timing, caches or the time an access takes. On a board, let the first program run for more than a minute: a watchdog that is still on shows only then.

## A second core later

System.BB.CPU_Primitives and the start code keep the stack table and the nesting counter in one place each. A variant with two cores needs them for each core, the start of core 1 by the registers that `start_chip.S` now uses to stop it, an interrupt from core to core (`FROM_CPU_0`), locks with `s32c1i`, and on the ESP32 the workaround for the bus errata. [docs/porting/espressif.md](https://github.com/Ada-Machine-Org/ada-machine/blob/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/docs/porting/espressif.md) has more.
