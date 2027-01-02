# Runtimes

These are the Ada runtimes of [Ada Machine](https://github.com/Ada-Machine-Org/ada-machine). The default compiler is [gnat-llvm](https://github.com/Ada-Machine-Org/gnat-llvm), which has no runtimes of its own. Most runtimes also work with [GNAT with GCC](#use-gnat-with-gcc). A runtime has everything that an Ada program needs on a chip: the Ada library, the tasking kernel, support routines for the compiler, start-up code and linker scripts.

| Document | What it tells you |
|---|---|
| [docs/chips/](docs/chips/) | settings for common boards, how to write a program to a board, how to read its output |
| [docs/PROFILES.md](docs/PROFILES.md) | what each profile can do |
| [docs/embedded.md](docs/embedded.md) | more about the `embedded` profile |
| [docs/STATUS.md](docs/STATUS.md) | what was tested for each runtime, and where: in a simulator or on a board |
| [docs/PROVING.md](docs/PROVING.md) | how to use GNATprove on a program that uses a runtime |
| [docs/PORTING.md](docs/PORTING.md) | how to add a chip |

## Choose a runtime

There is one Alire crate for each family of chips. Its name is `<family>_rts`, for example `avr_rts`. Your project needs exactly one of them, and it chooses one of the profiles of this crate.

The **profile** says which Ada features you can use:

| Profile | Tasks | Exceptions | Controlled types |
|---|---|---|---|
| `light` | no | you can handle an exception only in the subprogram that raises it | no |
| `light_tasking` | yes, with the rules of the Jorvik profile | same as `light` | no |
| `embedded` | yes, with the rules of the Jorvik profile | you can also handle an exception in a caller | yes |

The **family** is a group of similar chips:

| Crate | Chips |
|---|---|
| `avr_rts` | ATmega and ATtiny; no `embedded` |
| `esp8266_rts`, `esp32_rts`, `esp32s3_rts`, `esp32c3_rts` | the Espressif chip with this name |
| `imxrt1062_rts` | NXP i.MX RT1062, as on the Teensy 4.0, 4.1 and MicroMod |
| `mk20_rts` | NXP MK20DX256, as on the Teensy 3.1 and 3.2 |
| `mk6x_rts` | NXP MK64FX512 and MK66FX1M0, as on the Teensy 3.5 and 3.6 |
| `mkl26_rts` | NXP MKL26Z64, as on the Teensy LC; no `embedded` |
| `nrf52_rts` | nRF52832, nRF52833, nRF52840 |
| `rp2040_rts`, `rp2350_rts` | the Raspberry Pi chip with this name |
| `samd21_rts` | SAMD21; no `embedded` |
| `samd51_rts` | SAMD51 and SAME5x |
| `stm32f4_rts` | STM32F401, F405, F407, F411, F446 |

With `avr_rts`, `light_tasking` is only for ATmega chips with at least 4 KB of RAM; [docs/chips/avr.md](docs/chips/avr.md) lists them. The `test_*_rts` crates are only for our own tests in simulators.

## Use a runtime

**1. Get the compiler.** It is the crate `gnat_llvm` in the [index of Ada Machine](https://github.com/Ada-Machine-Org/ada-machine-index). Add this index to Alire:

```bash
alr index --add=git+https://github.com/Ada-Machine-Org/ada-machine-index --name=ada_machine
```

**2. Change the `alire.toml` of your project.** Name the runtime, and choose the profile and the chip:

```toml
[[depends-on]]
gnat_llvm = "^16.1.7"
avr_rts = "=2027.1.1"

[gpr-set-externals]
RTS_PROFILE = "light_tasking"

[configuration.values]
avr_rts.Device = "atmega2560"
avr_rts.Console_Size = 256
```

Write the exact version of a [release](https://github.com/Ada-Machine-Org/ada-machine-runtimes/releases). `RTS_PROFILE` has no default: without it, the build stops with a message that lists the profiles of the crate.

**3. Get the runtime.** If the release is in the index of Ada Machine, Alire does this for you. If it is not there yet, or if you want to change a runtime, clone this repository next to your project. Then tell Alire where the runtime is:

```toml
[[pins]]
avr_rts = { path = "../ada-machine-runtimes/leaves/avr_rts" }
```

With a pin, write `avr_rts = "*"` in `[[depends-on]]`. Several projects can use the same clone. You can build two of them at the same time if their profiles are different and their settings are the same. Else build them one after the other: a clone has only one set of settings. [Where the objects are](#where-the-objects-are) says what is built again then.

The `alire.toml` of each runtime lists all settings and explains them: for example the chip, the clock, and the size of the stacks. Some settings are only for some of the profiles, and some have a different default for each profile; the text says so. If the chip or the profile does not support a value, the build stops with an error.

**4. Change the project file:**

```ada
with "runtime_build.gpr";
with "ravenscar_build.gpr";
with "target_options.gpr";

project Blinky is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Object_Dir use "obj";
   for Main use ("blinky.adb");
   ...
   package Builder  renames Target_Options.Builder;
   package Compiler renames Target_Options.Compiler;
   package Linker   renames Target_Options.Linker;
   package Clean    renames Target_Options.Clean;
end Blinky;
```

This is the same for every profile. In `light`, `ravenscar_build.gpr` is empty. The package `Clean` is for `alr clean`, see [Where the objects are](#where-the-objects-are).

### Use GNAT with GCC

The runtimes for AVR, Arm and RISC-V chips also work with GNAT with GCC, version 16. So does `esp32_rts` with the profiles `light` and `light_tasking`. Its profile `embedded`, `esp8266_rts` and `esp32s3_rts` work only with gnat-llvm.

Use one of these crates from the normal index of Alire:

| Chips | Crate of the compiler |
|---|---|
| ATmega, ATtiny | `gnat_avr_elf` |
| Arm: NXP, nRF52, RP2040, RP2350, SAMD, STM32 | `gnat_arm_elf` |
| RISC-V: ESP32-C3 | `gnat_riscv64_elf` |
| Xtensa: ESP32 | `gnat_xtensa_esp32_elf` |

The compiler for the ESP32 also needs a plug-in. [docs/chips/esp32.md](docs/chips/esp32.md#gnat-with-gcc) says how to get it.

In the `alire.toml` of your project, name this crate in place of `gnat_llvm`, and set `RTS_COMPILER`:

```toml
[[depends-on]]
gnat_avr_elf = "^16.1.0"
avr_rts = "=2027.1.1"

[gpr-set-externals]
RTS_PROFILE = "light_tasking"
RTS_COMPILER = "gcc"
```

The project file is the same for both compilers. Where a page names `llvm-objcopy` or another `llvm-` program, use the program of your compiler: `avr-objcopy`, `arm-eabi-objcopy`, `riscv64-elf-objcopy` or `xtensa-esp32-elf-objcopy`. [docs/STATUS.md](docs/STATUS.md#gnat-with-gcc) says what was tested with GCC, and what is different.

### A library that needs tasks

A library does not choose the runtime or its profile. It only says what it needs. All runtimes also have the name `ada_machine_rts`. So the `alire.toml` of a library that needs tasks says:

```toml
[[depends-on]]
ada_machine_rts = "*"

[gpr-set-externals]
RTS_NEEDS_TASKS = "true"
```

A library that needs exceptions which reach a caller, or controlled types, sets `RTS_NEEDS_EXCEPTIONS = "true"`. Several libraries can set the same one. If the profile of the program does not have what a library needs, the build stops with a message that lists the profiles which have it.

## Text output: no default UART

`Ada.Text_IO` does not use a UART. It writes the text to a buffer in memory. This is the main difference from other GNAT runtimes. There are two ways to get the text:

- **With a debug probe.** The buffer has the format of SEGGER RTT, so a tool for RTT can show the text while the program runs.
- **With your own code.** Read the text from the package `Console_FIFO` and send it to a UART, to USB or to any other place.

Writing never waits. If the buffer is full, new text is lost, and `Console_FIFO.Dropped` counts the lost characters. With `Console_Size = 0` there is no buffer and no output.

## Errors at run time

If nobody handles an exception, or if the processor reports a fault, the runtime writes one line to the same buffer. Then the program stops. With `Restart_On_Fault = true` the chip restarts instead. You can write your own handler [for exceptions](docs/PROFILES.md#a-handler-of-the-application) and [for processor faults](docs/PROFILES.md#a-handler-for-faults-of-the-processor).

## What is in this repository

| Directory | Content |
|---|---|
| `leaves/<family>_rts` | the runtime crates that a project uses. Each has a directory for each profile. A tool writes these files: do not edit them |
| `rts_support_<family>` | code for one chip family, or for several similar ones: memory, clocks, timers, interrupts |
| `rts_core_<processor>` | code for one kind of processor: interrupt vectors, start-up, context switch |
| `rts_sources` | the Ada library, the tasking kernel, the text buffer |
| `rts_llvm_builtins` | for gnat-llvm, and for the ESP32 also with GCC: routines that the compiler calls, for example for division (from LLVM, and for AVR from libgcc and avr-libc) |
| `rts_llvm_unwind` | only for gnat-llvm: code that finds the handler of an exception in a caller (from LLVM) |
| `release.toml` | the version and the maintainer of all crates |
| `compilers/` | the version and the switches of each compiler |
| `families/*.toml` | the description of each family, input for the tool that writes `leaves/` |
| `tests/`, `boards/` | test programs, and the boards that can run them |
| `proof/`, `proof_clients/` | what GNATprove checks |

Only the crates in `leaves/` are compiled. They take their source files from the `rts_*` directories. If two of these directories have the same unit, the more special one is used: first `rts_support_*`, then `rts_core_*`, then `rts_sources`.

## Where the objects are

Each runtime crate builds into its own directory `rts/`. The object files and the libraries are in a directory there. Its name has some of the settings:

```text
rts/[<build>/]<profile>-<compiler>[-<device>]/
```

**The rule:** a setting is a part of this name if it changes the switches for all files, or which source files are taken. All other settings are not.

| Setting | In the name | Example |
|---|---|---|
| `RTS_PROFILE` | always | `rts/light_tasking-llvm` |
| `RTS_COMPILER` | always | `rts/light_tasking-gcc` |
| `avr_rts.Device` | always, because each AVR chip has its own instructions | `rts/light-llvm-atmega2560` |
| `RTS_BUILD`: how the runtime itself is compiled | only `debug` (not optimized) and `checked` (with checks); `release` is the default | `rts/checked/light-llvm` |
| `Device` of the other families, and all other settings in `[configuration.values]`, such as clocks and sizes | no | |
| `RTS_NEEDS_TASKS`, `RTS_NEEDS_EXCEPTIONS` | no: they only check the profile | |

The reason: `gprbuild` looks at the source files, and sees a change of the switches only with `-s`. If the chip were not in the name, a runtime for another AVR chip would keep old objects. The other settings are constants in a source file, or values for the linker. If you change one of them, only the few files that use it are built again.

**Clean:** `alr clean` in your project deletes the objects and libraries of the runtime too: those of all profiles, compilers, chips and builds in this crate, not only of the one that is chosen now. Your project file needs this line for it:

```ada
   package Clean renames Target_Options.Clean;
```

Without the line, `alr clean` deletes only what belongs to the settings that are chosen now.

If your project has a package `Clean` of its own, add your names to the list. If you write a list without the names of `Target_Options`, it replaces them:

```ada
   package Clean extends Target_Options.Clean is
      for Artifacts_In_Object_Dir use
        Target_Options.Clean'Artifacts_In_Object_Dir & ("*.map");
   end Clean;
```

The package deletes all files `*.o`, `*.ali`, `*.d`, `*.cswi`, `*.stdout`, `*.stderr`, `*.bexch`, `*.lexch`, `libgnat.a` and `libgnarl.a` in these directories:

- the object directory of your project, and of each project that it uses. Without `Object_Dir`, this is the directory of the project file.
- the directory of each abstract project that your project uses.

So do not keep files of your own with such a name there.

`alr clean` needs the files that `alr build` writes to `rts/`. Run `alr build` once after you clone or update this repository, or delete a directory in `rts/`. Before that, `alr clean` can stop with an error.

More about this directory:

- Alire writes the settings to `gnat_config/`, and the crate copies them to `rts/config/`. Both are only there once.
- From the index, the runtime is in the cache of Alire. There, Alire makes a copy of the crate for each set of settings, and for each version of the compiler. So projects with different settings do not disturb each other. `alr clean` only deletes in the copy for the settings that are chosen now.
- In a clone, use `alr clean` after a new version of the compiler: `gprbuild` does not see this. You can also delete `rts/` at any time: the next `alr build` makes it again.
- Your project has its own objects. `alr build` uses `-s`. If you call `gprbuild` yourself, add `-s`, so that a change of the chip or the profile builds them again.

If you port a runtime, follow the same rule: if a new setting changes the switches or the source files, it must be in the name. `tools/gen_leaves.py` does this for the variable in `mcu` or in a source directory. It allows only one.

## Tools

| Tool | What it does |
|---|---|
| `tools/rts.py run RUNTIME TEST` | builds a runtime with one program from `tests/`, runs it in a simulator and checks the output. `RUNTIME` is `<profile>_<family>`, for example `light_tasking_rp2040` |
| `tools/test_all.py [FAMILY...]` | does the same for all runtimes and tests of a family. CI uses it. With `RTS_COMPILER=gcc` in the environment, both tools use GNAT with GCC. They need gnat-llvm in `PATH` for this too, because they use its `llvm-nm`, `llvm-readelf` and `llvm-objcopy` |
| `tools/board.py [BOARD...]` | builds the tests for real boards. The LED shows the result, see [boards/](boards/) |
| `tools/avr_all.py [DEVICE...]` | builds and tests the runtimes for every AVR chip |
| `tools/avr_sim.py --device DEVICE ELF` | runs a program in our own AVR simulator |
| `tools/prove.py` | runs GNATprove. `proof/unproved.txt` lists the checks that are not proved yet |
| `tools/gen_leaves.py [--check]` | writes `leaves/`, and the version and the maintainer in all crates. Run it after a change in `families/` or `release.toml`, and after you add or remove a source file |
| `tools/gen_registers.py [--check] [CRATE...]` | writes the register definitions. They come from the release of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd) that `tools/svd.toml` names. The file `registers.toml` of a crate lists the registers it needs |
| `tools/gen_avr_devices.py [--check]` | writes the files for each AVR chip, from the same release. It needs the `clang` of gnat-llvm |
| `tools/gen_boot2.py [--check]` | writes the second boot stage for the RP2040 |
| `tools/gen_irq_names.py` | writes `Ada.Interrupts.Names` from the header files of the chip vendor |
| `tools/uf2.py ELF` | makes a UF2 file for the boot loader of RP2040 and RP2350 |
| `tools/teensy_hex.py IMAGE` | checks a program for a Teensy board and makes the file for its loader |
| `tools/esp_image.py --chip CHIP ELF IMAGE` | makes the flash image for an Espressif chip |
| `tools/release.py OUT INDEX` | makes the files of a release, and the files for the index |
| `tools/test_release.py OUT INDEX WORK` | builds programs with the files of a release, as a project with Alire does |
| `tools/check_closure.py ADALIB` | finds units and symbols that are missing in a runtime |
| `tools/provenance.py` | checks `provenance.csv`, the list of all files that come from other projects |

With `--check` a tool changes nothing. It only tells you if a file is out of date.

## Releases

A version is a date and a number: `yyyy.mm.nnn`, for example `2027.01.001`. The number begins again with each month. Alire writes a version without the zeros in front, so the crates of this release have the version `2027.1.1`. A version says nothing about compatibility. A runtime works only with the `rts_*` crates of the same release.

To make a release:

1. Write the new version in `release.toml` and in the examples of this page. Run `tools/gen_leaves.py`, and commit the result to `main`.
2. Start the workflow `release` on `main`, with `publish`. It runs all tests, makes an archive of each crate, and builds programs with these crates and Alire. Then it makes the tag and the release. Without `publish` it only makes the files and builds the programs.
3. Download the artifact `index` of this run. Copy its content to the directory `index` of the [index of Ada Machine](https://github.com/Ada-Machine-Org/ada-machine-index), and open a pull request there.

The `alire.toml` files in this repository have pins: paths to the other crates. In a release there are no pins. Alire gets the other crates from the index.

## Licence

The runtimes are under the GPL 3 with the [GCC Runtime Library Exception](COPYING.RUNTIME). With this exception, your program can have any licence.

Some parts have other licences:

| Part | Licence | Must your program include the notice? |
|---|---|---|
| with gnat-llvm: `rts_llvm_unwind` (without `gnat/`). With gnat-llvm, and for the ESP32 also with GCC: the routines from LLVM in `rts_llvm_builtins` | Apache 2.0 with the LLVM exception | no |
| for AVR: the routines from avr-libc, with gnat-llvm in `rts_llvm_builtins`, with GCC from the compiler | [modified BSD](rts_llvm_builtins/avr/LICENSE.avr-libc) | yes |
| the [second boot stage](rts_support_rp2/boot2/LICENSE.TXT) in every program for the RP2040, from the pico-sdk | BSD, Raspberry Pi | yes |
| the [window vectors](rts_core_xtensa/windowed/window_vectors.S) in every program for ESP32 and ESP32-S3, from Cadence | MIT | yes |
| the register definitions | Apache 2.0 or BSD, see the first lines of each file | they contain only names, addresses and bits |

Some specifications are those of the Ada Reference Manual, which allows copies if changes are marked. The texts of Apache 2.0 and BSD for the register definitions are in [LICENSES](LICENSES). `provenance.csv` has the licence of each file that comes from another project.
