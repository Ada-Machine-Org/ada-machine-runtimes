# What has been tested

The table has three columns for the tests:

- *Built*: the runtime and the test programs compile and link.
- *Simulator*: the test programs pass in the simulator that the table names.
- *Board*: the test programs pass on the hardware. Only this makes a runtime ready for production. [boards/](../boards/) has the images for it.

The table is for GNAT-LLVM, the default compiler.

| Runtime | Built | Simulator | Board |
|---|---|---|---|
| `light_avr` | all 203 chips | `tools/avr_sim.py`: all chips. QEMU: ATmega168, 328P, 1280, 2560. simavr: 33 chips, some of them the same as in QEMU | [Uno](#on-boards), only ATmega328P |
| `light_tasking_avr` | all 40 chips | `tools/avr_sim.py`: all chips. QEMU: ATmega1280, 2560. simavr: ATmega128, 128RFA1, 128RFR2, 644, 644P, 1281, 1284, 1284P | no |
| `light_rp2040`, `light_tasking_rp2040`, `embedded_rp2040` | yes | rp2040js with our model of clocks and resets; [no faults](#what-the-simulators-cannot-show) | [Pico](#on-boards) |
| `light_rp2350`, `light_tasking_rp2350`, `embedded_rp2350` | yes | rp2350js with our model of clocks and resets; [no faults](#what-the-simulators-cannot-show) | no |
| `light_stm32f4`, `light_tasking_stm32f4`, `embedded_stm32f4` | yes | QEMU `netduinoplus2` (F405, F407). It has no clock controller, so the clock set-up is not tested. F401, F411 and F446 are only built | no |
| `light_nrf52`, `light_tasking_nrf52`, `embedded_nrf52` | yes | Renode (nRF52840) with our model of the RTC, the timer of the kernel. It does not simulate the errata of the chip (known hardware bugs), its UICR (registers for the chip configuration) or a crystal that fails. What the start-up code does about these is not tested. nRF52832 and nRF52833 are only built | no |
| `light_samd51`, `light_tasking_samd51`, `embedded_samd51` | yes | Renode (SAMD51x19 at 120 MHz). It has no clock controller, so the clock set-up is not tested. x18, x20 and other settings are only built | no |
| `light_samd21`, `light_tasking_samd21` | x17 and x18 | Renode (SAMD21x18). It has no clock controller, so the clock set-up is not tested. x17 and the setting for a crystal are only built | no |
| `light_mpfs`, `light_tasking_mpfs`, `embedded_mpfs` | yes | QEMU `microchip-icicle-kit` (harts, that is cores, 1 to 4; `lim`, `envm`, `ddr`) and `sifive_u` (FU540). They have no clock controller, so the set-up of the divider for `mtime` is not tested. The settings for the scratchpad (cache that is used as memory) are only built | no |
| `light_mkl26`, `light_tasking_mkl26` | yes | Renode with our models of clock, watchdog and timer | no |
| `light_mk20`, `light_tasking_mk20`, `embedded_mk20` | yes | Renode with our models of clock, watchdog and timer | [Teensy 3.2](#on-boards) |
| `light_mk6x`, `light_tasking_mk6x`, `embedded_mk6x` | yes | Renode with our models of clock, watchdog and timer (Teensy 3.5, 3.6) | no |
| `light_imxrt1062`, `light_tasking_imxrt1062`, `embedded_imxrt1062` | yes | Renode with our models of clock, voltage, memory and watchdog | no |

The families `test_*` are QEMU boards. We use them to test a processor core. They are not runtimes for a product.

## GNAT with GCC

CI also builds the runtimes for AVR, Arm and RISC-V with GNAT with GCC 16.1. It runs the same tests in the same simulators, except `allocation_size` and `avr_atomic_objects`, and for AVR it does not use QEMU. The list below says why. No image from GCC has run on a board yet.

What is different with GCC:

- **AVR, aspect `Atomic`**: GCC allows it only for objects of 8 bits. For 16 and 32 bits you have two ways. You can import the intrinsic functions `__atomic_load_n` and `__atomic_store_n`; [tests/avr_interrupt](../tests/avr_interrupt) shows this. Or you can use a protected object.
- **Size of an object that no address can express**: GCC checks this for arrays, but not for a record that contains an array of variable length. For such a record there is no `Storage_Error`, and the program writes over other memory.
- **AVR, QEMU**: sometimes an instruction skips the `ret` instruction after it. QEMU 8.2 executes some of these `ret` instructions, which is wrong. GCC writes such code, LLVM does not. So images from GCC run only in simavr and `tools/avr_sim.py`.

## What the simulators cannot show

**RP2040 and RP2350**: the simulators have no processor faults. So the tests of the fault handler and of an overflow of the main stack run in QEMU, as `test_armv6m` and `test_armv8m`. With `Restart_On_Fault = true` these two chips restart with their watchdog, a timer that can reset the chip. This is not tested, neither in a simulator nor on a board.

**Chips that are tested in Renode**: `Restart_On_Fault = true` is only built, because Renode cannot show the restart. The processor core does this reset, with the same code for all of these chips. The code runs in QEMU as `test_armv6m`, `test_armv7em_soft` and `test_armv7em_dp`.

**PolarFire SoC**: `Restart_On_Fault = true` is only built, because QEMU does not have the reset register of the chip.

## On boards

On 2026-12-30, all images that [boards/](../boards/) made for these boards passed. The runtimes have changed since then, and there are more images now. The new images have not run on a board. We used one board of each kind, with the default settings of its file in `boards/`. Other settings, clocks and memory sizes have not run.

| Board | Images | How the result was read |
|---|---|---|
| Arduino Uno | 4: `light` | LED |
| Raspberry Pi Pico | 31: `light`, `light_tasking`, `embedded` | The text of the test, read from the memory after a reset into the boot loader |
| Teensy 3.2 | 30: `light` 4, `light_tasking` 9, `embedded` 17 | `light-console` by the LED. All images also with three changed instructions: the board goes back to the boot loader only if the test passes |

- **Images with an error on purpose**: we used them to check that a failure is visible. On the Uno, the LED shows check 1 for an image with a wrong initial value. On the Teensy, a crash in place of the pass does not bring the boot loader back.
- **Pico, more tests**: `wake_up`, and `own_fault_handler` with its variants `_event`, `_instruction`, `_line`, `_raise` and `_task`, are not part of the 31 images. There were 15 runs of them in the three profiles. They were built outside of CI, from an earlier state of the fault handler, before its last corrections. With the old context switch, a task woke up too late: only at the next alarm, up to 2 s later.
- **Not run on any board**: the other tests of the fault handler, and the images `contracts_*`, which are newer than these runs. Each image ran only until its result was read, most of them for less than a minute.

## Size

This is the size of `tests/console` for the STM32F407 in bytes, with the default settings and `gnat_llvm` 16.1.7+am.1. *data* is for variables with an initial value, *bss* is for variables that start with zero. *Stacks* is for the main program and, in `embedded`, also 4 KB for interrupts.

| Runtime | Code, constants and tables for exceptions | data | bss | Stacks |
|---|---|---|---|---|
| `light_stm32f4` | 8 780 | 84 | 2 116 | 4 096 |
| `light_tasking_stm32f4` | 10 736 | 108 | 2 608 | 4 096 |
| `embedded_stm32f4` | 31 184 | 984 | 9 696 | 12 288 |
