# MKL26, MK20, MK64 and MK66: Teensy LC and Teensy 3

These are chips of NXP (Kinetis). The runtimes are for the boards Teensy LC, 3.1, 3.2, 3.5 and 3.6 of PJRC. Another board must have a crystal of 16 MHz, as these boards have.

| Crate | Chip | Board | Profiles |
|---|---|---|---|
| `mkl26_rts` | MKL26Z64, Cortex-M0+, 48 MHz, 8 KB of memory | Teensy LC | `light`, `light_tasking` |
| `mk20_rts` | MK20DX256, Cortex-M4 without FPU, 72 MHz | Teensy 3.1, 3.2 | `light`, `light_tasking`, [`embedded`](../embedded.md) |
| `mk6x_rts` | MK64FX512, MK66FX1M0, Cortex-M4F, 120 and 180 MHz | Teensy 3.5, 3.6 | `light`, `light_tasking`, [`embedded`](../embedded.md) |

All profiles of `mk20_rts` have passed the tests on a Teensy 3.2. The others have not run on a board yet. See [STATUS.md](../STATUS.md#on-boards). The Teensy 3.0 has another chip and does not work with these runtimes.

## Settings

| Board | Settings |
|---|---|
| Teensy LC, 3.1, 3.2, 3.6 | none |
| Teensy 3.5 | `Device = "mk64fx512"` |
| Teensy 3.6 at 180 MHz | `CPU_MHz = 180` |

`CPU_MHz` is the only other setting for the chip. The compiler refuses a number that the PLL cannot make. (The PLL makes the fast clock from the crystal.) It also refuses a number that the data sheet does not allow. For example, the Arduino menu has 96 MHz for a Teensy 3.2, but this is too much for the chip.

All values in this table are in MHz:

| `CPU_MHz` | Clock of the buses | Clock of the flash |
|---|---|---|
| 48 (LC) | 24 | 24 |
| 72 (3.2) | 36 | 24 |
| 120 (3.5, 3.6) | 60 | 24 |
| 180 (3.6) | 60 | 25.7 |

Above 120 MHz the chip of the Teensy 3.6 is in its high-speed run mode. In this mode it cannot write its flash or EEPROM. The runtimes with tasking also sleep in this mode when no task runs (instruction WFI). This has not been tried on a board.

## Writing it to the board

1. Make the file for the loader. This tool also checks the program. It writes `blinky.hex` and prints the command for step 2:

   ```bash
   tools/teensy_hex.py --board teensy32 blinky.elf
   ```

2. Start the loader. For a Teensy 3.1, use `teensy32` in step 1. The names of the boards are `TEENSYLC`, `TEENSY31`, `TEENSY32`, `TEENSY35` and `TEENSY36`:

   ```bash
   teensy_loader_cli --mcu=TEENSY32 -w -v blinky.hex
   ```

3. Press the button on the board. The loader waits for this. Then it writes the program, and the program starts.

The Teensy Loader with a window takes the same file.

**The button** belongs to a second chip, the boot loader. It always works, whatever your program does. No program can overwrite the boot loader.

**The security bytes.** At each reset these chips read 16 bytes at address `0x400`. Wrong bytes lock the chip, and one combination locks it forever. The linker script writes the bytes with the values of PJRC. `teensy_hex.py` refuses a file with other values. So follow these two rules:

- Write to a board only files that `teensy_hex.py` has made.
- Never write to this page of the flash from a program.

On a Teensy 3.x the instruction `bkpt` in a program also starts the loader. So do not leave `bkpt` in a program.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory. The chip of the boot loader is connected to the debug pins. So a debug probe does not work with these boards, unless you change the board. Your program must read the text and send it to a place of your choice:

```ada
Console_FIFO.Read (Buffer, Last);
```

The message of an unhandled exception or of a processor fault also stays in memory. For a product, write your own handlers [for exceptions](../PROFILES.md#a-handler-of-the-application) and [for processor faults](../PROFILES.md#a-handler-for-faults-of-the-processor). They must bring the board into a safe state.

For a first test, `tools/board.py teensy32` makes images that show their result on the orange LED.

## What the runtime uses, and what it leaves

- **Clocks**: the PLL uses the crystal of 16 MHz. The internal oscillators, the RTC and the clock selection of USB stay as they are after a reset. The symbol `__clock_status` is 1 if the clocks are right. If not, the processor runs at 16 or 21 MHz, and all times are too long.
- **Timer**: a runtime with tasking uses channels 0 and 1 of the timer PIT. They count the clock of the buses. If you change this clock, `Ada.Real_Time` is wrong. Channels 2 and 3 are free on Teensy 3.x, but your program must not write `PIT_MCR`. The Teensy LC has only two channels. SysTick is free.
- **Watchdog**: it is off when the program starts. On Teensy 3.x a program can turn it on. On the Teensy LC it can be set only once after a reset. The start-up code has already done that, so it stays off.
- **Memory protection** (SYSMPU) of the Teensy 3.5 and 3.6 is off. So the DMA of USB and Ethernet can reach the memory.
- **Cache** for the flash is on in the Teensy 3.6. A program that writes the flash must invalidate the cache.
- **Interrupts**: the names are in `Ada.Interrupts.Names`. Teensy 3.x has 15 priority levels. The Teensy LC has one level, because the Cortex-M0+ can only block all interrupts at once.

## Limits

- The memory begins below the address `0x20000000` and ends above it. The processor cannot make a misaligned access across this address. The compiler makes none. Your own machine code must not make one either.
- **Teensy LC**: it has 8 KB of memory. With tasking, the defaults are 640 bytes for the stack of a task, 512 for interrupts, 1024 for the main program and 384 for the console. There is room for three tasks with these defaults. Nothing detects a task that leaves its stack.
- On the Teensy LC the last 2 KB of flash are free, because the libraries of PJRC keep settings there.
- `Long_Float` is computed in software on all of these chips. `Float` is computed in software on the Teensy LC, 3.1 and 3.2.

## How it is tested

The tests run in the simulator Renode. We add models of the clock generator, the power modes, the watchdogs and the PIT. These models report every step that the chip does not allow ([tools/renode/kinetis.cs](../../tools/renode/kinetis.cs)). They do not cover the speed of the flash and the time that a crystal needs to start.

The processor cores also run in QEMU, as `test_armv7em_soft` and `test_armv6m`. With `Restart_On_Fault = true` the runtimes are only built: see [STATUS.md](../STATUS.md#what-the-simulators-cannot-show).
