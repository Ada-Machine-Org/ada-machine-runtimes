# i.MX RT1062: Teensy 4.0, 4.1 and MicroMod

The NXP i.MX RT1062 has a Cortex-M7 core with 600 MHz and a double-precision FPU. It has no flash of its own, so the runtimes depend on the flash of the board. They are for the boards Teensy 4.0, 4.1 and MicroMod of PJRC.

| Runtime | Tasking |
|---|---|
| `light_imxrt1062` | no |
| `light_tasking_imxrt1062` | Jorvik |
| `embedded_imxrt1062` | Jorvik, with exceptions handled in a caller, controlled types and a heap |

None of them has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings

| Board | Settings |
|---|---|
| Teensy 4.1 | none |
| Teensy 4.0 | `Board = "teensy40"` |
| Teensy MicroMod | `Board = "teensy_micromod"` |

| Setting | Meaning |
|---|---|
| `CPU_MHz` | Clock of the processor: 600, 528, 480, 450, 396 or another number that the PLL can make. (The PLL makes the fast clock from the crystal.) The compiler refuses all other numbers. Above 528 the core voltage is 1.25 V. From 460 to 528 it is 1.175 V, and below 460 it is 1.15 V. At a lower voltage the chip stays cooler |
| `Code_Memory` | Where the program runs. `flash`: in the flash, through the cache. `itcm` and `ocram`: the start-up code copies the program to this memory. In ITCM each instruction always takes the same time |
| `ITCM_KB` | How much of the 512 KB of tightly coupled memory is for code (ITCM). It must be a multiple of 32. The rest is main memory (DTCM), for stacks and variables |
| `OCRAM_Cached` | Set it to `false` if DMA uses the OCRAM and you do not want to clean and invalidate the cache |
| `Temperature_Limit` | In degrees Celsius. The program stops when the chip gets hotter. 0 turns this off |
| `Alarm_Timer` | `gpt1` or `gpt2`: the timer for `Ada.Real_Time` |

## Writing it to the board

1. Make the file for the loader. This tool also checks the boot blocks of the program. It writes `blinky.hex` and prints the command for step 2:

   ```bash
   tools/teensy_hex.py blinky.elf
   ```

2. Start the loader. The names of the boards are `TEENSY40`, `TEENSY41` and `TEENSY_MICROMOD`:

   ```bash
   teensy_loader_cli --mcu=TEENSY41 -w -v blinky.hex
   ```

3. Press the button on the board. The loader waits for this. Then it writes the program, and the program starts.

The Teensy Loader with a window takes the same file.

**The button** belongs to a second chip, the boot loader. It always works, whatever your program does. No program can overwrite the boot loader.

- A short press stops the program and waits for the loader. Nothing is erased until the loader sends a new program.
- Hold the button for 15 seconds, until the red LED flashes. This erases the flash and writes the LED program of the factory. Do this if the computer cannot see the board because of your program.

The instruction `bkpt #251` in a program does the same as a short press. So do not leave `bkpt` in a program.

**The On/Off pin** switches the power of the chip off after 5 seconds. A short pulse switches it on again. This is a function of the chip, and the runtime does not change it.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory. The boards have no connector for a debug probe, so nothing can read the buffer from outside. Your program must read the text and send it to a place of your choice:

```ada
Console_FIFO.Read (Buffer, Last);
```

The message of an unhandled exception or of a processor fault also stays in memory. For a product, write your own handlers [for exceptions](../PROFILES.md#a-handler-of-the-application) and [for processor faults](../PROFILES.md#a-handler-for-faults-of-the-processor). They must bring the board into a safe state.

For a first test, `tools/board.py teensy41` makes images that show their result on the orange LED.

## Memory

| Section | Where | For |
|---|---|---|
| normal code and constants | `Code_Memory` | |
| `.itcm`, `.ramfunc` | ITCM at 0 | routines that must be fast, or that run while the flash is written. An exception must not leave these routines, wherever the program runs. They have no tables for exceptions, so the exception ends there as an unhandled one |
| normal variables, stacks, heap | DTCM at `0x20000000` | never cached, so DMA can use it without extra steps |
| `.ocram` | OCRAM at `0x20200000`, 512 KB | large buffers. It is not set to zero at the start |

```ada
Samples : array (1 .. 100_000) of Interfaces.Unsigned_16
  with Linker_Section => ".ocram.samples";
```

**DMA buffers in the OCRAM.** With `OCRAM_Cached = true` you must do this:

- Align the buffer to 32 bytes, the size of a cache line.
- Do not put other data into the last cache line of the buffer.
- Clean the cache before the DMA reads the buffer. This writes the data from the cache to the memory.
- Invalidate the cache before the program reads what the DMA wrote. This discards the old data in the cache.

**Memory protection.** The memory protection unit allows access only to memory that exists. The program stops with a fault if it uses a null pointer, writes to the flash, or runs code in a data section.

**PSRAM.** You can solder 8 MB or 16 MB of PSRAM to a Teensy 4.1. The runtime does not set it up. If your program does so, it must describe the PSRAM in one of the regions 9 to 15 of the memory protection unit.

## What the runtime uses, and what it leaves

- **Clocks**:
  - The processor and the buses use the ARM PLL. The timers GPT and PIT use the crystal with 24 MHz.
  - The clock of the buses is the processor clock divided by 1 to 4, at most 150 MHz. `System.BB.Board_Parameters.IPG_Clock_Frequency` has the value.
  - The PLLs for USB, audio and video stay as the boot ROM left them.
  - The symbol `__clock_status` is 1 if the clocks are right. If not, the processor stays at 24 MHz, but times are still right.
- **Timer**: a runtime with tasking uses the GPT that you choose with `Alarm_Timer`. The other GPT, the PIT and SysTick are free.
- **Temperature**: the runtime uses the panic alarm of the sensor, and interrupt 64. The high and low alarms are free.
- **Watchdogs**: all three are off when the program starts. You can turn them on. The power-down counter of WDOG1 and WDOG2 is also off.
- **Interrupts**: the names are in `Ada.Interrupts.Names`. There are 15 priority levels.
- **Fuses** (OCOTP): the runtime reads them, but never writes them.

## Limits

- If the chip gets too hot, the program stops as after a fault, with the number `00000050` (vector 80). If this happens at the load that your program needs, set `CPU_MHz = 528` or less, or use a heat sink. Do not raise the limit.
- There are no tests with a program that is locked by the security fuses (Lockable Teensy). The runtime makes only unsigned images.

## How it is tested

The tests run in the simulator Renode. We add models of the clock controller, the voltage converter, the FlexRAM, the temperature sensor and the watchdogs. These models report every step that the chip does not allow ([tools/renode/imxrt1062.cs](../../tools/renode/imxrt1062.cs)). The tests start at the address to which the boot ROM jumps. They do not cover the boot ROM, the caches and the speed of the memories.

The processor core also runs in QEMU, as `test_armv7em_dp`. With `Restart_On_Fault = true` the runtimes are only built: see [STATUS.md](../STATUS.md#what-the-simulators-cannot-show).
