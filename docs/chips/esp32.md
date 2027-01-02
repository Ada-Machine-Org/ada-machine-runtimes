# ESP32 and ESP32-S3

These runtimes do not use ESP-IDF, FreeRTOS or the second-stage boot loader of Espressif. The boot loader in the ROM of the chip starts our own start-up code. There is no radio (WiFi, Bluetooth), because Espressif gives it out only as a binary library for ESP-IDF.

| Runtime | Chip | Tasks |
|---|---|---|
| `light_esp32` | ESP32 (WROOM, WROVER, PICO, all revisions) | no |
| `light_tasking_esp32` | ESP32 | yes, with the rules of the Jorvik profile |
| `embedded_esp32` | ESP32 | yes, with the rules of the Jorvik profile. Also [exceptions and a heap](../embedded.md) |
| `light_esp32s3` | ESP32-S3 | no |
| `light_tasking_esp32s3` | ESP32-S3 | yes, with the rules of the Jorvik profile |
| `embedded_esp32s3` | ESP32-S3 | yes, with the rules of the Jorvik profile. Also exceptions and a heap |

They do not work on the ESP32-S2 or on the chips with a RISC-V processor (C3, C6, H2, P4).

The runtimes for the ESP32 have passed the tests on an ESP32-CAM. The runtimes for the ESP32-S3 have not run on a board yet. See [STATUS.md](../STATUS.md#on-boards).

## Settings for a board

| Setting | Meaning |
|---|---|
| `CPU_MHz` | 80, 160 or 240. The default is 0, which means 240 |
| `XTAL_MHz` | ESP32 only: the frequency of the crystal, 24, 26 or 40 (default). The ESP32-S3 always has 40 |
| `Flash_MB` | Size of the flash in MB. The default is 4 |
| `Run_From` | `flash` (default) or `ram`. With `ram` the ROM copies the whole program to memory at reset. The limit is 128 KB of code on the ESP32, and about 400 KB of code and data together on the ESP32-S3 |

The defaults are right for the common ESP32 boards with a WROOM-32 module. For other boards, connect the board and run `esptool flash-id`. It shows the frequency of the crystal and the size of the flash.

With a wrong `XTAL_MHz` the program runs, but too fast or too slow. The clock may also be higher than the chip allows.

Examples:

- a module N8: `light_tasking_esp32s3.Flash_MB = 8`
- an ESP32 board with a crystal of 26 MHz: `light_esp32.XTAL_MHz = 26`

## GNAT with GCC

`light_esp32` and `light_tasking_esp32` also work with GNAT with GCC, version 16. `embedded_esp32` and the runtimes for the ESP32-S3 need gnat-llvm.

The compiler is the crate `gnat_xtensa_esp32_elf`. It takes the description of the processor from a plug-in, the file `xtensa_esp32.so` of [xtensa-dynconfig](https://github.com/espressif/xtensa-dynconfig). In a clone of this repository, build it with the C compiler of your computer, then tell GCC where it is:

```bash
ci/build-xtensa-plugin.sh ~/xtensa-plugin
export XTENSA_GNU_CONFIG=~/xtensa-plugin/xtensa_esp32.so
```

Without the variable, GCC makes code for another processor, which is big-endian. The linker then reports `compiled for a big endian system`, or the program does not start.

Do not link with `-lgcc`. The `libgcc.a` of this compiler is for that other processor. The runtime has its own support routines.

The [README](../../README.md#use-gnat-with-gcc) shows the changes in the `alire.toml` of your project.

## Writing it to the board

**1. Make the image:**

```bash
tools/esp_image.py --chip esp32s3 blinky.elf blinky.bin
```

**2. Write it to the flash:**

```bash
esptool --chip esp32s3 write-flash 0 blinky.bin
```

For an ESP32, use `--chip esp32` in both commands. If esptool finds no chip, hold BOOT, press RESET, then release BOOT.

The image contains everything from address 0 on. It replaces the boot loader, the partition table and the program of ESP-IDF or Arduino. To get them back, write one of those programs again. You cannot damage the ROM.

**Do not let esptool change how the chip reads the flash** (`--flash-mode qio`, `--flash-freq 80m`). The image asks for a slow way (DIO, 40 MHz), which works with every board. The faster ways need more set-up: four data lines need the Quad Enable bit in the flash, and 80 MHz needs a higher core voltage on the ESP32. The boot loader of ESP-IDF sets both, this runtime does not.

With a debug probe or the USB port of the ESP32-S3, the OpenOCD of Espressif can write the same file: `program_esp blinky.bin 0x0 verify reset exit`.

## Reading the console

`Ada.Text_IO` does not use a UART. It writes the text to a buffer in memory, in the format of SEGGER RTT. So `esptool`, a serial monitor or the USB socket of an ESP32 board show only the text of the ROM. There are two ways to get the text of your program:

- **With your own code.** Read the text from `Console_FIFO` and send it over a UART or USB. This is the only way for an ESP32 board without a debug probe.
- **With a debugger.** The ESP32-S3 has a debug probe built in, behind its USB pins. The ESP32 needs a JTAG adapter at GPIO 12 to 15.

OpenOCD can read the memory of these processors only while they are halted, so do not use `rtt start`. Start OpenOCD (here for the ESP32-S3), then halt the program in the debugger and look at `__console_up_data`:

```bash
openocd -f board/esp32s3-builtin.cfg
```

```
(gdb) target extended-remote :3333
(gdb) x/s &__console_up_data
```

### The line after a processor fault

A processor fault writes a line like `fault 00000009 cause 0000001c pc 4201004e address 00000000 ps ... lr ...`:

| Name | Meaning |
|---|---|
| `fault` | 8 or 9: an exception of the processor. 10: an exception inside another one. 1 to 7: an interrupt of that level without a handler |
| `cause` | the register EXCCAUSE. 0: illegal instruction, 9: unaligned access, 28: read from a forbidden address, 29: write to a forbidden address. For an interrupt without a handler it is always 4 |
| `address` | the register EXCVADDR. For an interrupt without a handler: one bit for each interrupt line that waits and is enabled |
| `pc`, `lr` | addresses in the code. `llvm-symbolizer`, from the LLVM package of your system, finds the place in your program |

The same numbers stay in memory at `__fault_area`. An interrupt of level 1 to 3 without a handler is different: `pc` and `lr` are 0, and `__fault_area` does not change.

## What the runtime uses, and what it leaves

- **Clocks**: the runtime starts the PLL, the circuit that makes the fast clock from the crystal. The processor runs as you set it, the bus (APB) at 80 MHz. `System.Clock_Status.Current` shows the result of the start. `Ada.Real_Time` is right in both of these cases:
  - `Reduced`: an ESP32 that is not made for 240 MHz runs with 160 MHz. The runtime reads this from the eFuses, the memory in the chip that can be written only once.
  - `Failed`: the PLL of an ESP32-S3 did not start. The program runs with the clock of the crystal.
- **Timer**: with tasking, the kernel uses SYSTIMER with comparator 0 (ESP32-S3) or the timer LACT of timer group 0 (ESP32). LACT counts with 64 bits. SYSTIMER has 52 bits and counts at 16 MHz, so on the ESP32-S3 `Ada.Real_Time` is right for 8.9 years after a reset. The timers T0 and T1 of both groups, LEDC and MCPWM are free.
- **Interrupts**: the names in `Ada.Interrupts.Names` are the interrupt sources of the chip. There are three priorities, `Interrupt_Priority'First` to `'Last`. The runtime connects the source of a handler to an interrupt line of the processor. Do not write to the interrupt matrix, the registers for these connections.
- **Interrupt handlers**: each source is level-triggered: the request stays until the peripheral takes it back. Your handler must make the peripheral do this, or the handler runs again forever. For GPIO, UART, SPI and similar peripherals, write to the "clear" register.
- **Watchdogs** (timers that reset the chip): the start-up code stops those that the ROM leaves running.
- **Brown-out detector** (it watches the supply voltage): it stays as the ROM has set it.
- **Code in memory**: a subprogram in a section whose name begins with `.iram1.` is in internal memory, also with `Run_From = "flash"`. Code that writes to the flash must be there, and interrupts must be off. The chip cannot read the flash during this time.

## Limits

- **One core.** The second core stays without a clock. `Max_CPUs = 2` does not compile.
- **Stack**: an interrupt saves all registers on the stack of the task that it interrupts. This needs more than 300 bytes, and more again if the interrupt leads to a task switch. Plan 600 bytes for this in small tasks. This number is an estimate.
- **Stack overflow** is not detected. The stack overwrites what is below it.
- **Local objects** can have any `Alignment`. But above 16, the subprogram must not have parameters in memory, which happens with more than six words of parameters. The compiler then reports an error.
- **Vector instructions of the ESP32-S3**: the runtime does not save their registers (Q0 to Q7 and the special ones). Use them in one task only, and not in interrupt handlers. The compiler does not generate them by itself.
- **External memory** (PSRAM) is not set up.
- **`Long_Float`** is calculated by software. Only `Float` uses the FPU, but the square root of `Float` is software too.
- **Flash encryption and secure boot** do not work with these images.
- **Errata** (errors in the chip that Espressif has documented). We know of no others that need a workaround:
  - Some errata of the ESP32 are about two cores that use the bus or the cache at the same time. They cannot occur with one core.
  - One is about PSRAM, in revisions of the ESP32 before 3. It does not matter without PSRAM.
  - Erratum 572 of the processor core: a `loop` instruction can fail while its code is in the loop buffer. The start-up code switches this buffer off, on the ESP32 and the ESP32-S3.
- **Sleep modes** are not used. An idle program waits with the instruction `waiti`, which stops only the processor.

## How it is tested

The QEMU of Espressif has both chips. Version 9.2.2 (`esp-develop-9.2.2-20260417`) runs the code of the ROM. So the tests include the header of the image, the loader, the page table and the start-up code:

```bash
RTS_QEMU=<directory>/bin/qemu-system-xtensa tools/test_all.py esp32 esp32s3
```

Give the path of the program as shown. The QEMU of a Linux distribution has a program with the same name, but without these chips.

Two tests check the register windows. The processor has more registers than a subprogram sees, and each call moves this "window".

- `tests/exceptions_deep` raises exceptions in recursions that are deeper than the number of register windows. The tasks interrupt each other while they look for a handler.
- In `tests/preemption`, tasks and nested interrupts interrupt recursions with `Float`. The test shows if a register, a register window or a stack is not kept.

QEMU does not simulate clocks, voltage, flash timing, caches or the time of an access. On a board, let the first program run for more than a minute. Only then can you see if a watchdog is still on.

## A second core later

`System.BB.CPU_Primitives` and the start-up code have only one stack table and one nesting counter. A variant with two cores needs:

- a stack table and a nesting counter for each core
- the start of core 1, with the registers that `start_chip.S` now uses to stop it
- an interrupt from core to core (`FROM_CPU_0`)
- locks with `s32c1i`
- on the ESP32, the workaround for the errata of the bus
