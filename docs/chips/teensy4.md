# Teensy 4.0, 4.1 and MicroMod

The boards of PJRC with the NXP i.MX RT1062, a Cortex-M7 with 600 MHz and a double-precision FPU.

| Runtime | Tasking |
|---|---|
| `light_teensy4` | no |
| `light_tasking_teensy4` | Jorvik |
| `embedded_teensy4` | Jorvik, with exceptions that propagate, controlled types and a heap |

Neither has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings

| Board | Settings |
|---|---|
| Teensy 4.1 | none |
| Teensy 4.0 | `Device = "teensy40"` |
| Teensy MicroMod | `Device = "teensy_micromod"` |

| Variable | Meaning |
|---|---|
| `CPU_MHz` | 600, 528, 480, 450, 396 or another number that the PLL can give; the compiler refuses the rest. Up to 528 the core gets 1.175 V, below 460 1.15 V, instead of 1.25 V, and stays cooler |
| `Code_Memory` | Where the program runs. `flash`: in the flash, through the cache. `itcm` and `ocram`: the start-up code copies it there. In ITCM each instruction takes the same time, always |
| `ITCM_KB` | Part of the 512 KB of tightly coupled memory for code, a multiple of 32. The rest is main memory, with stacks and variables |
| `OCRAM_Cached` | `false` if DMA uses the OCRAM and you do not want to clean and invalidate the cache |
| `Temperature_Limit` | The program stops when the chip gets hotter, in degrees Celsius. 0 turns that off |
| `Alarm_Timer` | `gpt1` or `gpt2`, the timer behind `Ada.Real_Time` |

## Writing it to the board

```bash
tools/teensy_hex.py blinky.elf
```

checks the boot blocks of the program, writes `blinky.hex` and prints the command for the loader:

```bash
teensy_loader_cli --mcu=TEENSY41 -w -v blinky.hex
```

The names are `TEENSY40`, `TEENSY41` and `TEENSY_MICROMOD`. The command waits until you press the button on the board, and the program starts when it is done. The Teensy Loader with its window takes the same file.

**The button** belongs to a second chip, the boot loader. It works whatever the program does, and no program can overwrite it:

- A short press stops the program and waits for the loader. It erases nothing until the loader sends a new program.
- 15 seconds, until the red LED flashes: the flash is erased and gets the LED program of the factory. That is the way out if a program stops the computer from seeing the board.

A program can ask for the same as a short press with the instruction `bkpt #251`. So do not leave `bkpt` in a program.

**The On/Off pin** switches the power of the chip off after 5 seconds, and on again after a short pulse. That is a function of the chip, and the runtime leaves it as it is.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory. The boards have no connector for a debug probe, so nothing reads the buffer from outside. The application has to take the text and send it where it likes:

```ada
Console_FIFO.Read (Buffer, Last);
```

That also means that the message of an unhandled exception or of a processor fault stays in memory. For a product, define [handlers of your own](../PROFILES.md#a-handler-of-the-application) for both that bring the board into a safe state. For a first test, `tools/board.py teensy41` makes images that show their result on the orange LED.

## Memory

| Section | Where | For |
|---|---|---|
| ordinary code and constants | `Code_Memory` | |
| `.itcm`, `.ramfunc` | ITCM at 0 | routines that must be fast or run while the flash is written. An exception must not leave them, wherever the program runs: they have no tables for it, so it ends there as an unhandled one |
| ordinary variables, stacks, heap | DTCM at `0x20000000` | never cached, so DMA can use it without more ado |
| `.ocram` | OCRAM at `0x20200000`, 512 KB | large buffers; not set to zero at the start |

```ada
Samples : array (1 .. 100_000) of Interfaces.Unsigned_16
  with Linker_Section => ".ocram.samples";
```

A cache line has 32 bytes. With `OCRAM_Cached = true` align a DMA buffer there to 32 and let nothing else share its last line; clean the cache before the DMA reads, invalidate it before the program reads what the DMA wrote.

The memory protection unit allows only what exists. A null pointer, a write to the flash and code in a data section stop the program with a fault. The 8 MB or 16 MB of PSRAM that can be soldered to a Teensy 4.1 are not set up; a program that does so has to describe them in one of the regions 9 to 15.

## What the runtime uses, and what it leaves

- **Clocks**: processor and buses from the ARM PLL, GPT and PIT from the crystal with 24 MHz. The buses get the processor clock divided by 1 to 4, 150 MHz at most; `System.BB.Board_Parameters.IPG_Clock_Frequency` has the value. The USB, audio and video PLLs stay as the boot ROM left them. The symbol `__clock_status` is 1 if all went well; otherwise the processor stays at 24 MHz, and times are still right.
- **Timer**: a runtime with tasking owns the GPT that `Alarm_Timer` names. The other one, the PIT and SysTick are free.
- **Temperature**: the runtime owns the panic alarm of the sensor and interrupt 64. The high and low alarms are free.
- **Watchdogs**: all three are off when the program starts, and can be turned on. The power-down counter of WDOG1 and WDOG2 is off, too.
- **Interrupts**: names in `Ada.Interrupts.Names`, 15 levels.
- **Fuses** (OCOTP) are read, never written.

## Limits

- Overheating stops the program like a fault, with number `00000050` (vector 80). If that happens at the load the program needs, take `CPU_MHz = 528` or less, or a heat sink, not a higher limit.
- No tests with the program locked by the security fuses (Lockable Teensy). The runtime makes unsigned images only.

## How it is tested

In Renode, with models of the clock controller, the voltage converter, the FlexRAM, the temperature sensor and the watchdogs that report every step the chip does not allow ([tools/renode/imxrt1062.cs](../../tools/renode/imxrt1062.cs)). The tests start where the boot ROM jumps to. They do not cover the boot ROM, the caches and the speed of the memories. The processor core also runs in QEMU, as `test_armv7em_dp`. With `Restart_On_Fault = true` the runtimes are only built: see [STATUS.md](../STATUS.md#what-the-simulators-cannot-show).
