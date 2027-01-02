# What has been tested

The table has three columns for the tests:

- *Built*: the runtime and the test programs compile and link.
- *Simulator*: the test programs pass in the simulator that the table names.
- *Board*: the test programs pass on the hardware. Only this makes a runtime ready for production. [boards/](../boards/) has the images for it.

The table is for GNAT-LLVM, the default compiler.

| Crate | Profiles | Built | Simulator | Board |
|---|---|---|---|---|
| `avr_rts` | `light` | all 203 chips | `tools/avr_sim.py`: all chips. QEMU: ATmega168, 328P, 1280, 2560. simavr: 33 chips, some of them the same as in QEMU | [Uno](#on-boards), only ATmega328P |
| `avr_rts` | `light_tasking` | all 40 chips | `tools/avr_sim.py`: all chips. QEMU: ATmega1280, 2560. simavr: ATmega128, 128RFA1, 128RFR2, 644, 644P, 1281, 1284, 1284P | no |
| `rp2040_rts` | `light`, `light_tasking`, `embedded` | yes | rp2040js with our model of clocks and resets; [no faults](#what-the-simulators-cannot-show) | [Pico](#on-boards) |
| `rp2350_rts` | `light`, `light_tasking`, `embedded` | yes | rp2350js with our model of clocks and resets; [no faults](#what-the-simulators-cannot-show) | no |
| `stm32f4_rts` | `light`, `light_tasking`, `embedded` | yes | QEMU `netduinoplus2` (F405, F407). It has no clock controller, so the clock set-up is not tested. F401, F411 and F446 are only built | no |
| `nrf52_rts` | `light`, `light_tasking`, `embedded` | yes | Renode (nRF52840) with our model of the RTC, the timer of the kernel. It does not simulate the errata of the chip (known hardware bugs), its UICR (registers for the chip configuration) or a crystal that fails. What the start-up code does about these is not tested. nRF52832 and nRF52833 are only built | no |
| `samd51_rts` | `light`, `light_tasking`, `embedded` | yes | Renode (SAMD51x19 at 120 MHz). It has no clock controller, so the clock set-up is not tested. x18, x20 and other settings are only built | no |
| `samd21_rts` | `light`, `light_tasking` | x17 and x18 | Renode (SAMD21x18). It has no clock controller, so the clock set-up is not tested. x17 and the setting for a crystal are only built | no |
| `esp32c3_rts` | `light`, `light_tasking`, `embedded` | yes | QEMU `esp32c3` of Espressif, esp-develop-9.2.2-20260417 (`ram` and `flash`). It has no PLL (the circuit that makes the fast clock), so the clock set-up is not tested. `containers` does not fit into `ram` | no |
| `esp32_rts` | `light`, `light_tasking`, `embedded` | yes, but `allocation`, `containers`, `library` and `contracts_numerics_embedded` do not fit with `Run_From = "ram"` | QEMU `esp32` of Espressif, starting in the ROM. It has no clocks. The settings for a crystal of 26 MHz and for 16 MB of flash are only built | [ESP32-CAM](#on-boards) |
| `esp32s3_rts` | `light`, `light_tasking`, `embedded` | yes | QEMU `esp32s3` of Espressif, starting in the ROM. It has no clocks, so the set-up of clock and voltage is not tested. The setting for 8 MB of flash is only built | no |
| `esp8266_rts` | `light`, `light_tasking`, `embedded` | yes, but `allocation`, `containers`, `library` and `contracts_numerics_embedded` do not fit | QEMU with [our machine `esp8266`](chips/esp8266.md#how-it-is-tested), starting in the boot ROM | [ESP-F DevKit](#on-boards) |
| `mkl26_rts` | `light`, `light_tasking` | yes | Renode with our models of clock, watchdog and timer | no |
| `mk20_rts` | `light`, `light_tasking`, `embedded` | yes | Renode with our models of clock, watchdog and timer | [Teensy 3.2](#on-boards) |
| `mk6x_rts` | `light`, `light_tasking`, `embedded` | yes | Renode with our models of clock, watchdog and timer (Teensy 3.5, 3.6) | no |
| `imxrt1062_rts` | `light`, `light_tasking`, `embedded` | yes | Renode with our models of clock, voltage, memory and watchdog | no |

The crates `test_*_rts` are for QEMU boards. We use them to test a processor core. They are not runtimes for a product. A name such as `light_tasking_rp2040` in a report of our tools is a profile and a family: the crate `rp2040_rts` with the profile `light_tasking`.

## GNAT with GCC

CI also builds the runtimes for AVR, Arm and RISC-V, and `light_esp32` and `light_tasking_esp32`, with GNAT with GCC 16.1. It runs the same tests in the same simulators, except `allocation_size` and `avr_atomic_objects`, and for AVR it does not use QEMU. The list below says why. Only images for the ESP32 have run on a board: [see below](#images-from-gcc-on-an-esp32).

What is different with GCC:

- **ESP32**: `light` and `light_tasking` work. The compiler needs [a plug-in](chips/esp32.md#gnat-with-gcc). `embedded` does not work, because the unwinder is in the libgcc of the compiler, and that is for a big-endian processor.
- **ESP8266, ESP32-S3**: not possible. There is no GNAT with GCC for these chips.
- **AVR, aspect `Atomic`**: GCC allows it only for objects of 8 bits. For 16 and 32 bits you have two ways. You can import the intrinsic functions `__atomic_load_n` and `__atomic_store_n`; [tests/avr_interrupt](../tests/avr_interrupt) shows this. Or you can use a protected object.
- **Size of an object that no address can express**: GCC checks this for arrays, but not for a record that contains an array of variable length. For such a record there is no `Storage_Error`, and the program writes over other memory.
- **AVR, QEMU**: sometimes an instruction skips the `ret` instruction after it. QEMU 8.2 executes some of these `ret` instructions, which is wrong. GCC writes such code, LLVM does not. So images from GCC run only in simavr and `tools/avr_sim.py`.

## What the simulators cannot show

**RP2040 and RP2350**: the simulators have no processor faults. So the tests of the fault handler and of an overflow of the main stack run in QEMU, as `test_armv6m` and `test_armv8m`. With `Restart_On_Fault = true` these two chips restart with their watchdog, a timer that can reset the chip. This is not tested, neither in a simulator nor on a board.

**Chips that are tested in Renode**: `Restart_On_Fault = true` is only built, because Renode cannot show the restart. The processor core does this reset, with the same code for all of these chips. The code runs in QEMU as `test_armv6m`, `test_armv7em_soft` and `test_armv7em_dp`.

## On boards

On 2026-12-30, all images that [boards/](../boards/) made for these boards passed. The runtimes have changed since then, and there are more images now. The new images have not run on a board. We used one board of each kind, with the default settings of its file in `boards/`. Other settings, clocks and memory sizes have not run.

| Board | Images | How the result was read |
|---|---|---|
| Arduino Uno | 4: `light` | LED |
| Raspberry Pi Pico | 31: `light`, `light_tasking`, `embedded` | The text of the test, read from the memory after a reset into the boot loader |
| Teensy 3.2 | 30: `light` 4, `light_tasking` 9, `embedded` 17 | `light-console` by the LED. All images also with three changed instructions: the board goes back to the boot loader only if the test passes |
| ESP-F DevKit v4 (ESP8266), images `esp8266_nodemcu` | 27: `light` 4, `light_tasking` 8, `embedded` 15 | `light-console` by the LED. All images also with changed code for the LED: the serial line follows the LED, and a computer measured the flashes |
| ESP32-CAM on its USB adapter, images `esp32_devkit` | 33: `light` 5, `light_tasking` 10, `embedded` 18 | As on the ESP8266. The board has no LED at GPIO 2 |

- **Images with an error on purpose**: we used them to check that a failure is visible. On the Uno, the LED shows check 1 for an image with a wrong initial value. On the Teensy, a crash in place of the pass does not bring the boot loader back. On the ESP8266 and the ESP32, an image with a wrong expected value in check 4 was read as "check 4 failed".
- **Pico, more tests**: `wake_up`, and `own_fault_handler` with its variants `_event`, `_instruction`, `_line`, `_raise` and `_task`, are not part of the 31 images. There were 15 runs of them in the three profiles. They were built outside of CI, from an earlier state of the fault handler, before its last corrections. With the old context switch, a task woke up too late: only at the next alarm, up to 2 s later.
- **ESP8266, clock**: in `light_tasking` and `embedded` the time between two flashes was 1.00 s. The clock of the computer measured this over a few seconds. So the processor runs at its 160 MHz.
- **ESP8266, `exceptions_deep`**: this test takes 11 minutes, and the LED is on all the time. The Teensy needs 20 s. In this test, one task interrupts the other after a fixed time. On a slow chip, the other task has almost no time left.
- **ESP32, an error that only the board showed**: in an earlier version, every program with tasking stopped at its first delay. The reason: for the chip, the alarm "never" is an alarm in the past. For QEMU it is not. The images of `light` did not have this error.
- **ESP32, the correction**: the 33 images that passed have a limit of 2 ** 62 ticks for the alarm. QEMU needs a lower limit, so the limit is now 2 ** 50. This value has not run on the board. The images were built with a GNAT-LLVM 16.1.8-dev on macOS, not with the compiler of CI.
- **Not run on any board**: the other tests of the fault handler, and the images `contracts_*`, which are newer than these runs. Each image ran only until its result was read, most of them for less than a minute.

### Images from GCC on an ESP32

On 2027-01-02, 53 images from GNAT with GCC 16.1.0 ran on an ESP32-2432S028R, a board with a display: 21 of `light`, 32 of `light_tasking`, with the default settings. For these runs only, `System.Console` also wrote to UART0, and a computer checked the text with the rules in `test.toml`.

- **45 passed**, among them `tasking`, `jorvik`, `preemption`, `contracts_numerics` and `faults`. `timing` measured 3136 ns for a task switch and 1254 ns for a protected call.
- **8 did not pass**: `own_fault_handler` and `own_fault_handler_restart` in both profiles, and `own_fault_handler_event`, `_interrupt`, `_raise` and `_task`. They read the address `16#F000_0000#` and expect a fault. In QEMU this is a fault, on the chip it is not. The reason is not the compiler: four such images from GNAT-LLVM 16.1.7 gave the same result on this board.

## Size

This is the size of `tests/console` with `stm32f4_rts` for the STM32F407 in bytes, with the default settings and `gnat_llvm` 16.1.7+am.2. *data* is for variables with an initial value, *bss* is for variables that start with zero. *Stacks* is for the main program and, in `embedded`, also 4 KB for interrupts.

| Profile | Code, constants and tables for exceptions | data | bss | Stacks |
|---|---|---|---|---|
| `light` | 8 780 | 84 | 2 116 | 4 096 |
| `light_tasking` | 10 736 | 108 | 2 608 | 4 096 |
| `embedded` | 31 184 | 984 | 9 696 | 12 288 |
