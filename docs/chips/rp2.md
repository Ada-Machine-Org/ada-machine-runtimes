# RP2040 and RP2350

These are the chips of the Raspberry Pi Pico and Pico 2, and of many other boards. The RP2350 runs in Arm mode (Cortex-M33). There is no runtime for its RISC-V cores.

| Runtime | Chip | Tasking |
|---|---|---|
| `light_rp2040` | RP2040, Cortex-M0+ | no |
| `light_tasking_rp2040` | RP2040 | Jorvik |
| `embedded_rp2040` | RP2040 | Jorvik, [exceptions handled in a caller, a heap](../embedded.md) |
| `light_rp2350` | RP2350A, RP2350B, RP2354 | no |
| `light_tasking_rp2350` | RP2350A, RP2350B, RP2354 | Jorvik |
| `embedded_rp2350` | RP2350A, RP2350B, RP2354 | Jorvik, [exceptions handled in a caller, a heap](../embedded.md) |

The runtimes for the RP2040 have passed the tests on a Raspberry Pi Pico. The runtimes for the RP2350 have not run on a board yet. See [STATUS.md](../STATUS.md#on-boards).

## Settings for a board

| Setting | Meaning |
|---|---|
| `Flash_KB` | Size of the flash. Default: 2048 (RP2040), 4096 (RP2350) |
| `SYSCLK_MHz` | Clock of the processor. 0 means 125 (RP2040) or 150 (RP2350). This is also the usual maximum. The RP2040 takes up to 200. Above 133 the runtime raises the core voltage to 1.15 V |
| `XOSC_Hz` | Frequency of the crystal. It is 12 MHz on nearly every board |
| `XOSC_Startup_ms` | Time for the crystal to start. Every start of the chip takes this time. The default 64 is right for all boards. 1 is enough for a Pico |
| `Boot2` | Only RP2040: how the chip reads the flash, see below |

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

`Boot2` chooses the second boot stage. This is a small program in the first 256 bytes of an RP2040 image:

- `w25q080_div2`: uses four data lines. The flash clock is the processor clock divided by 2. It is for Winbond W25Q and compatible flash, up to 133 MHz.
- `w25q080_div4`: the same, but the clock is divided by 4. Use it above 133 MHz, or if the board starts only sometimes.
- `generic_03h_div4`: uses one data line. It is slow, but works with every flash.

The RP2350 does not need this stage. Its boot ROM sets up the flash with a divider of 3. The runtime does not change that.

## Writing it to the board

### With the boot loader

The boot loader is in the ROM of the chip, so you cannot damage it.

1. Make a UF2 file:

   ```bash
   tools/uf2.py blinky.elf
   ```

2. Hold BOOTSEL while you plug the board in. A drive appears (`RPI-RP2` or `RP2350`).
3. Copy `blinky.uf2` to this drive. The board starts the program.

`picotool load -x blinky.uf2` does the same without the drive.

**RP2350:** the UF2 file begins with an extra block. It is there because of erratum E10, a fault of the chip. A chip of stepping (version) A2 may write this block to the last 4 KB of the flash. So do not keep data there. Or use `--no-e10` and write the file with picotool.

### With a debug probe

Use OpenOCD or probe-rs:

```bash
openocd -f interface/cmsis-dap.cfg -f target/rp2040.cfg -c "adapter speed 5000" -c "program blinky.elf verify reset exit"
```

```bash
probe-rs run --chip RP2040 blinky.elf
```

For the RP2350 the names are `target/rp2350.cfg` and `RP235x`. An older OpenOCD does not know this chip. The OpenOCD of Raspberry Pi does.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show the text. With OpenOCD, use two terminals:

```bash
openocd -f interface/cmsis-dap.cfg -f target/rp2040.cfg -c "adapter speed 5000" -c init -c 'rtt setup 0x20000000 0x42000 "SEGGER RTT"' -c "rtt start" -c "rtt server start 9090 0"
```

```bash
nc localhost 9090
```

The RP2350 has more memory: use `0x82000` instead of `0x42000`.

Without a probe, your program can read the text from `Console_FIFO` and send it over USB or a UART.

## What the runtime uses, and what it leaves

- **Clocks**: `clk_sys` and `clk_peri` have the frequency that you set. `clk_ref` comes from the crystal. `clk_usb` and `clk_adc` have 48 MHz. `System.Clock_Status.Current` tells you if the crystal and the PLLs started. (A PLL makes a fast clock from the crystal.) If they did not, the program still runs, but slower. Without the crystal all times are wrong. Without its PLL, USB may not work.
- **Peripherals**: at the start, the runtime puts them into reset, and they stay there. This does not apply to the timer, the units that read the flash, the PLLs, SYSCFG and USB.
  - A driver must release every unit that it uses. This includes IO_BANK0 and PADS_BANK0 for the pins. To release a unit, write its bits to the clear alias of `RESETS.RESET` and wait for `RESET_DONE`.
  - The runtime leaves USB as it was. A debugger that restarts the program does not reset USB. So a USB driver must put USB into reset first, and then release it.
- **Timer**: a runtime with tasking uses alarm 3 of TIMER (RP2040) or TIMER0 (RP2350), and its interrupt. Alarms 0 to 2 and TIMER1 are free. Do not set the time of the timer that the runtime uses. It counts microseconds. It stops while a debugger holds core 0.
- **SysTick** is free after the start.
- **Watchdog**: it is off and free for your program. Its tick is 1 microsecond. With `Restart_On_Fault = true` the runtime uses it to restart the chip after an unhandled exception or a fault. This overwrites scratch register 4 of the watchdog, and `PSM.WDSEL`.
- **Interrupts**: the names are in `Ada.Interrupts.Names`. The RP2040 has one priority level, `Interrupt_Priority'Last`, because the Cortex-M0+ can only block all interrupts at once. The RP2350 has 15 levels.

## Limits

- **One core.** Core 1 stays in the boot ROM. `Max_CPUs = 2` does not compile. Your program can start core 1 itself, but the code on core 1 must not use anything of this runtime.
- **Atomic operations** of 1, 2 and 4 bytes work on both chips. There are none of 8 bytes. The Cortex-M0+ has no instructions for atomic operations. So on the RP2040 the runtime blocks interrupts for a few cycles. This protects against tasks and interrupts of the same core, but not against core 1 and DMA.
- **Special hardware for one task only.** A task switch does not save the hardware divider and the interpolators of the RP2040. It also does not save the interpolators and the coprocessors of the RP2350 (GPIO, double precision, redundancy). So only one task may use each of them. The runtime and compiled Ada code do not use them.
- **Stack overflow**: on the RP2350 the processor stops a task or the main program that leaves its stack. The console says `stack overflow`. The Cortex-M0+ has no such check. On the RP2040, a stack that grows too far overwrites the memory below it.
- **Sleep modes, partition tables, signed images**: the runtime does nothing with them. An image starts at the beginning of the flash.

## How it is tested

The programs in `tests/` run in the emulators [rp2040js](https://github.com/wokwi/rp2040js) and rp2350js. We add a stricter model of the resets and clocks ([tools/rp2sim](../../tools/rp2sim)). To install the emulators, you need Node.js 18 or newer:

```bash
npm ci --ignore-scripts --prefix tools/rp2sim
```

These tests cover:

- the start-up, from the boot ROM on
- the order of the clock set-up, and its result
- the alarm, interrupts and task switches
- atomic operations
- the overflow of the stack of a task

The emulators have no processor faults and no watchdog. So the tests of the fault handler run only in QEMU, with the processor cores as `test_armv6m` and `test_armv8m`. The restart with `Restart_On_Fault = true` has not been tested at all on these chips.

`run.cjs` corrects the arithmetic and the FPU of rp2350js. Without this correction, rp2350js loses registers at a task switch.

Only a board can show these things:

- The crystal starts in time.
- The PLLs lock (reach a stable frequency).
- The chip can read the flash at the chosen speed.
- The voltage is high enough.

`tools/board.py pico pico2` makes test images that show their result on the LED.

## A second core later

The parts of the runtime are separate, so that a version for two cores is possible later. It needs:

- **Locks between cores.** The RP2040 has no instruction for them. It needs a test-and-set under one of the hardware spinlocks, which writes only if the lock was free. The RP2350 uses exclusive accesses. The start-up code already sets `ACTLR.EXTEXCLALL`, and each core must do this.
- **An interrupt from core to core**: the FIFO on the RP2040, a doorbell on the RP2350.
- **The start of core 1** through the FIFO, with its own vector table and its own stack.
- **Atomic operations** on the RP2040 that take the same spinlock. This includes plain stores.

