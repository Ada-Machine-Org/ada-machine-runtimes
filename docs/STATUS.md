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
| `light_esp32c3`, `light_tasking_esp32c3`, `embedded_esp32c3` | yes | Espressif's QEMU `esp32c3`, esp-develop-9.2.2-20260417 (`ram` and `flash`); it has no PLL, so the set-up of the clock has not been tested. `containers` does not fit into `ram` | no |
| `light_esp32`, `light_tasking_esp32`, `embedded_esp32` | yes, but `allocation`, `containers`, `library` and `contracts_numerics_embedded` do not fit with `Run_From = "ram"` | QEMU `esp32` of Espressif, from the ROM on. It has no clocks. A crystal of 26 MHz and 16 MB of flash only built | [ESP32-CAM](#on-boards) |
| `light_esp32s3`, `light_tasking_esp32s3`, `embedded_esp32s3` | yes | QEMU `esp32s3` of Espressif, from the ROM on. It has no clocks: the set-up of clock and voltage has not been tested. 8 MB of flash only built | no |
| `light_esp8266`, `light_tasking_esp8266`, `embedded_esp8266` | yes, but `allocation`, `containers`, `library` and `contracts_numerics_embedded` do not fit | QEMU with [our machine `esp8266`](chips/esp8266.md#how-it-is-tested), from the boot ROM on | [ESP-F DevKit](#on-boards) |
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
| ESP-F DevKit v4 (ESP8266), images `esp8266_nodemcu` | 27: `light` 4, `light_tasking` 8, `embedded` 15 | [`e024eb7` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/e024eb7b66326040b666e26530d32831e8032775) | `light-console` by the LED. All of them with the code for the LED changed, so that the serial line follows the LED; a computer measured the flashes |
| ESP32-CAM on its USB adapter, images `esp32_devkit` | 33: `light` 5, `light_tasking` 10, `embedded` 18 | [`b33631b` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/b33631b12c6d8a9488bf8a76131d7621499f6888), not by CI | As on the ESP8266; the board has no LED at GPIO 2 |

- **Counter-checks**: on the Uno an image with a wrong initial value makes the LED show check 1. On the Teensy a crash instead of the pass does not bring the boot loader back. On the ESP8266 an image with a wrong expected value in check 4 was read as "check 4 failed", and so was one on the ESP32.
- **Pico, not among the 31 images**: `wake_up`, `own_fault_handler` and its variants `_event`, `_instruction`, `_line`, `_raise` and `_task`, 15 runs in the three profiles, built outside of CI from an earlier state of the fault handler, before its last corrections. With the old context switch a wake-up was late until the next alarm, up to 2 s.
- **ESP8266, clock**: in `light_tasking` and `embedded` the flashes came 1.00 s apart, measured with the clock of the computer over a few seconds. So the processor runs at its 160 MHz.
- **ESP8266, `exceptions_deep`** takes 11 minutes, with the LED on all the time; the Teensy needs 20 s. One task interrupts the other after a fixed time, so a slow chip has hardly any time left for the other one.
- **ESP32, found on the board**: up to [`e2711b4` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/e2711b450977d0b0146eb7638756da963addbe72) every program with tasking stopped at its first delay, because the chip takes the alarm "never" for one that has passed. QEMU does not. The images of `light` were not affected. The 33 images that passed have the correction, with a limit of 2 ** 62 ticks for the alarm. QEMU needs a lower one, so it is 2 ** 50 since then, which has not run on the board. The images were built with a GNAT-LLVM 16.1.8-dev on macOS, not with the compiler of CI.
- **Not run on any board**: the other fault handler tests, and the images `contracts_*`, which are newer than these runs. The images ran only until their result was read, most of them for less than a minute.

## Size

`tests/console` for the STM32F407 with the default settings, built with `gnat_llvm` 16.1.7+am.1, in bytes. The stacks are for the main program and, in `embedded`, 4 KB for interrupts.

| Runtime | Code, constants and tables for exceptions | data | bss | Stacks |
|---|---|---|---|---|
| `light_stm32f4` | 8 780 | 84 | 2 116 | 4 096 |
| `light_tasking_stm32f4` | 10 736 | 108 | 2 608 | 4 096 |
| `embedded_stm32f4` | 31 184 | 984 | 9 696 | 12 288 |
