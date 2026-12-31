# RP2040 and RP2350

The chips of the Raspberry Pi Pico and Pico 2 and of many other boards. The RP2350 runs in Arm mode (Cortex-M33); there is no runtime for its RISC-V cores.

| Runtime | Chip | Tasking |
|---|---|---|
| `light_rp2040` | RP2040, Cortex-M0+ | no |
| `light_tasking_rp2040` | RP2040 | Jorvik |
| `embedded_rp2040` | RP2040 | Jorvik, [exceptions that propagate, a heap](../embedded.md) |
| `light_rp2350` | RP2350A, RP2350B, RP2354 | no |
| `light_tasking_rp2350` | RP2350A, RP2350B, RP2354 | Jorvik |
| `embedded_rp2350` | RP2350A, RP2350B, RP2354 | Jorvik, [exceptions that propagate, a heap](../embedded.md) |

Those for the RP2040 have passed the tests on a Raspberry Pi Pico, those for the RP2350 have not run on a board yet: see [STATUS.md](../STATUS.md#on-boards).

## Settings for a board

| Variable | Meaning |
|---|---|
| `Flash_KB` | Size of the flash. Default 2048 (RP2040), 4096 (RP2350) |
| `SYSCLK_MHz` | Clock of the processor. 0 is 125 (RP2040) or 150 (RP2350), which are also the usual maximum. The RP2040 takes up to 200; above 133 the runtime raises the core voltage to 1.15 V |
| `XOSC_Hz` | Crystal. 12 MHz on nearly every board |
| `XOSC_Startup_ms` | Time for the crystal to start. The default 64 suits all boards and is part of every start; 1 is enough for a Pico |
| `Boot2` | RP2040 only: how the flash is read, see below |

| Board | Settings that differ from the defaults |
|---|---|
| Pico, Pico W, Seeed XIAO RP2040 | none |
| Adafruit ItsyBitsy RP2040, QT Py RP2040, Pimoroni Tiny 2040 (8 MB) | `Flash_KB = 8192` |
| Adafruit Feather RP2040 | `Flash_KB = 8192`, `Boot2 = "generic_03h_div4"` |
| SparkFun Pro Micro and Thing Plus RP2040, Arduino Nano RP2040 Connect | `Flash_KB = 16384` |
| Waveshare RP2040-Zero | `Boot2 = "w25q080_div4"` |
| Pico 2, Pico 2 W, Pimoroni Tiny 2350, Waveshare RP2350-Zero | none |
| Seeed XIAO RP2350 | `Flash_KB = 2048` |
| Adafruit Feather RP2350 | `Flash_KB = 8192` |
| SparkFun Pro Micro RP2350, Pimoroni Pico Plus 2 | `Flash_KB = 16384` |

The values come from the board files of the pico-sdk.

`Boot2` is the second boot stage, the first 256 bytes of an RP2040 image:

- `w25q080_div2`: four data lines, flash clock = processor clock / 2. For Winbond W25Q and compatible flash up to 133 MHz.
- `w25q080_div4`: the same with a quarter. Take it above 133 MHz, or if the board starts only sometimes.
- `generic_03h_div4`: one data line. Slow, and works with every flash.

The RP2350 needs none. Its boot ROM sets the flash up, with a divider of 3, and the runtime leaves that as it is.

## Writing it to the board

With the boot loader in the ROM, which cannot be damaged:

```bash
tools/uf2.py blinky.elf
```

Hold BOOTSEL while you plug the board in, then copy `blinky.uf2` to the drive that appears (`RPI-RP2` or `RP2350`). The board starts the program.

RP2350 files begin with a block against the chip's erratum E10. A chip of stepping A2 may write that block to the last 4 KB of the flash, so do not keep data there, or use `--no-e10` and write the file with picotool.

`picotool load -x blinky.uf2` does the same without the drive.

With a debug probe:

```bash
openocd -f interface/cmsis-dap.cfg -f target/rp2040.cfg -c "adapter speed 5000" -c "program blinky.elf verify reset exit"
```

```bash
probe-rs run --chip RP2040 blinky.elf
```

For the RP2350 the names are `target/rp2350.cfg` and `RP235x`. An older OpenOCD does not know this chip; the one of Raspberry Pi does.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show it. With OpenOCD:

```bash
openocd -f interface/cmsis-dap.cfg -f target/rp2040.cfg -c "adapter speed 5000" -c init -c 'rtt setup 0x20000000 0x42000 "SEGGER RTT"' -c "rtt start" -c "rtt server start 9090 0"
```

```bash
nc localhost 9090
```

The RP2350 has more memory: `0x82000` instead of `0x42000`. Without a probe, the application can take the text from `Console_FIFO` and send it over USB or a UART itself.

## What the runtime uses, and what it leaves

- **Clocks**: `clk_sys` and `clk_peri` as set, `clk_ref` from the crystal, `clk_usb` and `clk_adc` 48 MHz. `System.Clock_Status.Current` says whether the crystal and the PLLs came up; if not, the program still runs, slower.
- **Peripherals**: at the start they go into reset and stay there, except the timer, what reads the flash, the PLLs, SYSCFG and USB. USB is left as it was. A debugger that restarts the program does not reset it, so its driver has to put it into reset before it releases it. A driver has to release what it uses, IO_BANK0 and PADS_BANK0 for the pins included: write its bits to the clear alias of `RESETS.RESET` and wait for `RESET_DONE`.
- **Timer**: a runtime with tasking owns alarm 3 of TIMER (RP2040) or TIMER0 (RP2350) and its interrupt. Alarms 0 to 2, and TIMER1, are free. Nobody may set the time of that timer. It counts microseconds, and stops while a debugger holds core 0.
- **SysTick** is free after the start.
- **Watchdog**: it is off, with a tick of 1 microsecond, and free for the application. With `Restart_On_Fault = true` the runtime uses it to restart the chip after an unhandled exception or a fault; that overwrites its scratch register 4 and `PSM.WDSEL`.
- **Interrupts**: the names are in `Ada.Interrupts.Names`. The Cortex-M0+ can only block all interrupts at once, so the RP2040 has one level, `Interrupt_Priority'Last`. The RP2350 has 15.

## Limits

- **One core.** Core 1 stays in the boot ROM. `Max_CPUs = 2` does not compile. A program that starts core 1 itself must run code there that uses nothing of this runtime.
- **Atomic operations** of 1, 2 and 4 bytes work on both chips. The Cortex-M0+ has no instructions for them, so on the RP2040 the runtime blocks interrupts for a few cycles. That protects against tasks and interrupts of one core, not against core 1 and DMA. There are none of 8 bytes.
- **Hardware divider and interpolators** of the RP2040, the coprocessors of the RP2350 (GPIO, double precision, redundancy) and the interpolators there belong to one task: a task switch does not save them. The runtime and compiled Ada code do not use them.
- **Stack overflow**: on the RP2350 the processor stops a task or the main program that leaves its stack, and the console says `stack overflow`. The Cortex-M0+ has no such check. There, a stack that grows too far overwrites what is below it.
- **Sleep modes, partition tables, signed images** are not touched by the runtime. An image starts at the beginning of the flash.

## How it is tested

`tests/` run in [rp2040js](https://github.com/wokwi/rp2040js) and rp2350js, with a stricter model of the resets and clocks on top ([tools/rp2sim](../../tools/rp2sim)). To get the emulators, with Node.js 18 or newer:

```bash
npm ci --ignore-scripts --prefix tools/rp2sim
```

That covers start-up from the boot ROM on, the order of the clock set-up and its result, the alarm, interrupts, task switches, atomic operations and the overflow of a task's stack. The emulators know no processor faults and no watchdog. So the tests of the fault handler run only in QEMU, where the processor cores run as `test_armv6m` and `test_armv8m`, and the restart with `Restart_On_Fault = true` has not been tested at all on these chips. `run.cjs` corrects the arithmetic and the FPU of rp2350js, which otherwise loses registers at a task switch.

Only a board can show whether the crystal starts in time, the PLLs lock, the flash can be read at the chosen speed and the voltage suffices. `tools/board.py pico pico2` makes test images that show their result on the LED.

## A second core later

The parts are separate so that a variant with two cores can follow. It needs:

- Locks between cores. The RP2040 has no instruction for them, so a test-and-set under one of the hardware spinlocks, which writes only if the lock was free. The RP2350 uses exclusive accesses; the start-up code already sets `ACTLR.EXTEXCLALL`, which has to be done on each core.
- An interrupt from core to core: the FIFO on the RP2040, a doorbell on the RP2350.
- The start of core 1 through the FIFO, with a vector table and a stack of its own.
- Atomic operations on the RP2040 that take the same spinlock, plain stores included.

[The study before the port](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/docs/porting/rp2.md), section 7, has the measurements behind this.
