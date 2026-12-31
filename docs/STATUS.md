# What has been tested

*Built*: the runtime and the test programs compile and link. *Simulator*: they pass in the named simulator. *Board*: they pass on the hardware. Only the last makes a runtime ready for production; [boards/](../boards/) has the images for it.

| Runtime | Built | Simulator | Board |
|---|---|---|---|
| `light_avr` | all 203 chips | `tools/avr_sim.py`, all chips. QEMU: ATmega168, 328P, 1280, 2560. simavr: 33 more or the same | [Uno](#on-boards), ATmega328P only |
| `light_tasking_avr` | all 40 chips | `tools/avr_sim.py`, all chips. QEMU: ATmega1280, 2560. simavr: ATmega128, 128RFA1, 128RFR2, 644, 644P, 1281, 1284, 1284P | no |
| `light_rp2040`, `light_tasking_rp2040`, `embedded_rp2040` | yes | rp2040js with our clock and reset model; [no faults](#what-the-simulators-cannot-show) | [Pico](#on-boards) |
| `light_rp2350`, `light_tasking_rp2350`, `embedded_rp2350` | yes | rp2350js with our clock and reset model; [no faults](#what-the-simulators-cannot-show) | no |
| `light_stm32f4`, `light_tasking_stm32f4`, `embedded_stm32f4` | yes | QEMU `netduinoplus2` (F405, F407), which has no clock controller: the clock set-up has not been tested. F401, F411 and F446 only built | no |
| `light_nrf52`, `light_tasking_nrf52`, `embedded_nrf52` | yes | Renode (nRF52840) with our model of the RTC. It has no errata, no UICR and no crystal that fails: what the start-up does about these has not been tested. nRF52832 and nRF52833 only built | no |
| `light_samd51`, `light_tasking_samd51`, `embedded_samd51` | yes | Renode (SAMD51x19 at 120 MHz), which has no clock controller: the clock set-up has not been tested. x18, x20 and other settings only built | no |
| `light_samd21`, `light_tasking_samd21` | x17 and x18 | Renode (SAMD21x18), which has no clock controller: the clock set-up has not been tested. x17 and the setting for a crystal only built | no |
| `light_mpfs`, `light_tasking_mpfs`, `embedded_mpfs` | yes | QEMU `microchip-icicle-kit` (harts 1 to 4; `lim`, `envm`, `ddr`) and `sifive_u` (FU540). They have no clock controller: the set-up of the divider for `mtime` has not been tested. The scratchpad settings only built | no |
| `light_teensylc`, `light_tasking_teensylc` | yes | Renode with our clock, watchdog and timer models | no |
| `light_teensy32`, `light_tasking_teensy32`, `embedded_teensy32` | yes | Renode with our clock, watchdog and timer models | [Teensy 3.2](#on-boards) |
| `light_teensy3x`, `light_tasking_teensy3x`, `embedded_teensy3x` | yes | Renode with our clock, watchdog and timer models (Teensy 3.5, 3.6) | no |
| `light_teensy4`, `light_tasking_teensy4`, `embedded_teensy4` | yes | Renode with our clock, voltage, memory and watchdog models | no |

The families `test_*` are QEMU boards for our tests of a processor core. They are not runtimes for a product.

## What the simulators cannot show

The emulators of RP2040 and RP2350 know no processor faults. The tests of the fault handler and of the overflow of the main stack run for these processors as `test_armv6m` and `test_armv8m` in QEMU. `Restart_On_Fault = true` restarts these two chips with their watchdog; that has not been tested, neither in a simulator nor on a board.

The chips tested in Renode: `Restart_On_Fault = true` is only built for them, because Renode cannot show the restart. It is a reset by the processor core, the same code for all of these chips, and runs in QEMU as `test_armv6m`, `test_armv7em_soft` and `test_armv7em_dp`.

PolarFire SoC: `Restart_On_Fault = true` is only built, because QEMU does not have its reset register.

## On boards

The images that [boards/](../boards/) made for these boards at the commit in the table have all passed, on 2026-12-30. There are more now. One board of each kind was used, with the default settings of its file in `boards/`; other settings, clocks and memory sizes have not run.

| Board | Images | Built from | How the result was read |
|---|---|---|---|
| Arduino Uno | 4: `light` | [`adbf57d` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/adbf57dbf94c55a367124476da9b7573fc98ec45) | LED |
| Raspberry Pi Pico | 31: `light`, `light_tasking`, `embedded` | the same | Text of the test, read from the memory after a reset into the boot loader |
| Teensy 3.2 | 30: `light` 4, `light_tasking` 9, `embedded` 17 | [`e024eb7` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/e024eb7) | `light-console` by the LED. All of them with three instructions changed, so that a pass, and only that, brings the boot loader back |

- **Counter-checks**: on the Uno an image with a wrong initial value makes the LED show check 1. On the Teensy a crash instead of the pass does not bring the boot loader back.
- **Pico, not among the 31 images**: `wake_up`, `own_fault_handler` and its variants `_event`, `_instruction`, `_line`, `_raise` and `_task`, 15 runs in the three profiles, built outside of CI from an earlier state of the fault handler, before its last corrections. With the old context switch a wake-up was late until the next alarm, up to 2 s.
- **Not run on any board**: the other fault handler tests, and the images `contracts_*`, which are newer than these runs. The images ran only until their result was read, most of them for less than a minute.

## Size

`tests/console` for the STM32F407 with the default settings, built with `gnat_llvm` 16.1.7+am.1, in bytes. The stacks are for the main program and, in `embedded`, 4 KB for interrupts.

| Runtime | Code, constants and tables for exceptions | data | bss | Stacks |
|---|---|---|---|---|
| `light_stm32f4` | 8 780 | 84 | 2 116 | 4 096 |
| `light_tasking_stm32f4` | 10 736 | 108 | 2 608 | 4 096 |
| `embedded_stm32f4` | 31 184 | 984 | 9 696 | 12 288 |
