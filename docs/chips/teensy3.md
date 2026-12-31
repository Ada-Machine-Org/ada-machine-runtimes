# Teensy LC, 3.1, 3.2, 3.5 and 3.6

The boards of PJRC with Kinetis chips of NXP.

| Runtime | Board | Chip |
|---|---|---|
| `light_teensylc`, `light_tasking_teensylc` | Teensy LC | MKL26Z64, Cortex-M0+, 48 MHz, 8 KB of memory |
| `light_teensy32`, `light_tasking_teensy32`, `embedded_teensy32` | Teensy 3.1, 3.2 | MK20DX256, Cortex-M4 without FPU, 72 MHz |
| `light_teensy3x`, `light_tasking_teensy3x`, `embedded_teensy3x` | Teensy 3.5, 3.6 | MK64FX512, MK66FX1M0, Cortex-M4F, 120 and 180 MHz |

The three for the Teensy 3.2 have passed the tests on a board, the others have not run on one yet: see [STATUS.md](../STATUS.md#on-boards). The Teensy 3.0 has another chip and does not work with these.

## Settings

| Board | Settings |
|---|---|
| Teensy LC, 3.1, 3.2, 3.6 | none |
| Teensy 3.5 | `Device = "teensy35"` |
| Teensy 3.6 at 180 MHz | `CPU_MHz = 180` |

`CPU_MHz` is the only other setting of the chip. The compiler refuses what the PLL cannot give and what the data sheet does not allow: 96 MHz on a Teensy 3.2, as in the Arduino menu, is too much for the chip.

| `CPU_MHz` | Clock of the buses | Clock of the flash |
|---|---|---|
| 48 (LC) | 24 | 24 |
| 72 (3.2) | 36 | 24 |
| 120 (3.5, 3.6) | 60 | 24 |
| 180 (3.6) | 60 | 25.7 |

Above 120 MHz the chip of the Teensy 3.6 is in its high-speed run mode. It cannot write its flash or EEPROM then. The tasking runtimes sleep in this mode when nothing runs (WFI); that has not been tried on a board.

## Writing it to the board

```bash
tools/teensy_hex.py --board teensy32 blinky.elf
```

checks the program, writes `blinky.hex` and prints the command for the loader:

```bash
teensy_loader_cli --mcu=TEENSY32 -w -v blinky.hex
```

The names are `TEENSYLC`, `TEENSY31`, `TEENSY32`, `TEENSY35` and `TEENSY36`. The command waits until you press the button on the board, and the program starts when it is done. The Teensy Loader with its window takes the same file.

**The button** belongs to a second chip, the boot loader. It works whatever the program does, and no program can overwrite it.

**The security bytes.** At each reset these chips read 16 bytes at address `0x400`. Wrong ones lock the chip, and a certain combination locks it for good. The linker script writes them itself, with the values of PJRC, and `teensy_hex.py` refuses a file with other ones. Write to a board only what went through `teensy_hex.py`, and never write to that page of the flash from a program.

A Teensy 3.x can also be asked for its loader by the program, with the instruction `bkpt`. So do not leave that in a program.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory. The boot loader chip is connected to the debug pins, so a debug probe does not work with these boards as they are. The application has to take the text and send it where it likes:

```ada
Console_FIFO.Read (Buffer, Last);
```

That also means that the message of an unhandled exception or of a processor fault stays in memory. For a product, define [handlers of your own](../PROFILES.md#a-handler-of-the-application) for both that bring the board into a safe state. For a first test, `tools/board.py teensy32` makes images that show their result on the orange LED.

## What the runtime uses, and what it leaves

- **Clocks**: the PLL from the crystal of 16 MHz. The internal oscillators, the RTC and the clock selection of USB stay as they are after a reset. The symbol `__clock_status` is 1 if all went well; otherwise the processor runs at 16 or 21 MHz, and all times are too long.
- **Timer**: a runtime with tasking owns channels 0 and 1 of the PIT. They count the clock of the buses, so changing that clock makes `Ada.Real_Time` wrong. Channels 2 and 3 are free on Teensy 3.x, but must not write `PIT_MCR`. The Teensy LC has only two channels. SysTick is free.
- **Watchdog**: off when the program starts. On Teensy 3.x a program can turn it on. On the Teensy LC it can be set only once after a reset, and the start-up code has done that: it stays off.
- **Memory protection** (SYSMPU) of the Teensy 3.5 and 3.6 is off, so that the DMA of USB and Ethernet can reach the memory.
- **Cache** for the flash is on in the Teensy 3.6. A program that writes the flash has to invalidate it.
- **Interrupts**: names in `Ada.Interrupts.Names`. 15 levels on Teensy 3.x. The Cortex-M0+ can only block all interrupts at once, so the Teensy LC has one level.

## Limits

- The memory begins below `0x20000000` and ends above. The processor cannot make a misaligned access across that address. The compiler makes none; machine code of your own must not, either.
- **Teensy LC**: 8 KB of memory. With tasking, the defaults are 640 bytes for the stack of a task, 512 for interrupts, 1024 for the main program and 384 for the console. Three tasks fit with that. Nothing notices when a task leaves its stack.
- The last 2 KB of flash of the Teensy LC are left free, because PJRC's libraries keep settings there.
- `Long_Float` is computed in software on all of them, `Float` on the Teensy LC, 3.1 and 3.2.

## How it is tested

In Renode, with models of the clock generator, the power modes, the watchdogs and the PIT that report every step the chip does not allow ([tools/renode/kinetis.cs](../../tools/renode/kinetis.cs)). They do not cover the speed of the flash and the time a crystal needs. The processor cores also run in QEMU, as `test_armv7em_soft` and `test_armv6m`. With `Restart_On_Fault = true` the runtimes are only built: see [STATUS.md](../STATUS.md#what-the-simulators-cannot-show).
