# Runtimes

The Ada runtimes of [Ada Machine](https://github.com/Ada-Machine-Org/ada-machine), for [gnat-llvm](https://github.com/Ada-Machine-Org/gnat-llvm). That compiler comes without a runtime for any target, so everything a program needs is here: the Ada library, the tasking kernel, the compiler's support routines, start-up code and linker scripts. [docs/STATUS.md](docs/STATUS.md) says for each runtime what has been tested, and where; [docs/PROFILES.md](docs/PROFILES.md) what each profile has to do; [docs/PROVING.md](docs/PROVING.md) what GNATprove can prove about a program that uses them. Boards, settings and flashing: [docs/chips/](docs/chips/).

The runtimes come from the branch [`rts` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/tree/rts/runtimes), where the history of all files is up to the move.

## Using one

A project depends on one runtime crate, named `<profile>_<chip>`:

| Profile | Tasking | Exceptions | Controlled types |
|---|---|---|---|
| `light` | no | handled only in the subprogram that raises them | no |
| `light_tasking` | Jorvik | as in `light` | no |
| `embedded` | Jorvik | propagated | yes |

The AVR chips, SAMD21 and Teensy LC have no `embedded` runtime; [docs/embedded.md](docs/embedded.md) describes that profile. [docs/chips/](docs/chips/) has the settings for common boards, how to write a program to them and how to read its output.

```toml
[[depends-on]]
light_tasking_avr = "*"

[configuration.values]
light_tasking_avr.Device = "atmega2560"
light_tasking_avr.Console_Size = 256
```

```ada
with "runtime_build.gpr";
with "ravenscar_build.gpr";    --  not for a light runtime
with "target_options.gpr";

project Blinky is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Main use ("blinky.adb");
   ...
   package Builder  renames Target_Options.Builder;
   package Compiler renames Target_Options.Compiler;
   package Linker   renames Target_Options.Linker;
end Blinky;
```

The runtime crates are in no index yet. Until they are, take a copy of this repository and tell Alire where it is:

```toml
[[pins]]
light_tasking_avr = { path = "../ada-machine-runtimes/leaves/light_tasking_avr" }
```

The compiler, the crate `gnat_llvm`, comes from the [index of Ada Machine](https://github.com/Ada-Machine-Org/ada-machine-index):

```bash
alr index --add=git+https://github.com/Ada-Machine-Org/ada-machine-index --name=ada_machine
```

The index is empty until its [first pull request](https://github.com/Ada-Machine-Org/ada-machine-index/pull/1) is merged. Until then add `#gnat_llvm-16.1.7+am.1`, the branch of that pull request, to the address.

The `alire.toml` of each crate lists its variables with their meaning: the chip, the clock, the sizes of the stacks and of the console. The runtime is compiled with them, and the compiler or the linker refuses values the chip cannot have.

## No default UART

`Ada.Text_IO` writes into a buffer in memory and touches no peripheral. That is the main difference from other GNAT runtimes. The buffer has the layout of SEGGER RTT, so a debug probe that can read the memory shows the text while the program runs. An application that wants the text on a UART or on USB takes it from the package `Console_FIFO` and sends it where it likes. Writing never waits; what does not fit is counted in `Console_FIFO.Dropped`. `Console_Size = 0` removes all of it.

An unhandled exception and a processor fault write a line there too, and then stop the program, or restart it with `Restart_On_Fault = true`. An application can have its own handler for each: [for exceptions](docs/PROFILES.md#a-handler-of-the-application) and [for faults](docs/PROFILES.md#a-handler-for-faults-of-the-processor).

## How it is built

```
leaves/<profile>_<family>   the crates to depend on; generated, committed
rts_support_<family>        memory, clocks, timers, interrupts of a chip family
rts_core_<processor>        vectors, start-up, context switch of a processor family
                            The linker script is in one of these two
rts_sources                 the Ada library, the tasking kernel, the console
rts_builtins                routines the compiler calls (LLVM's compiler-rt)
rts_unwind                  unwinder for exceptions that propagate (LLVM's libunwind)
families/*.toml             what the generator needs to know about a family
```

Only a leaf is compiled; the others are sources. A unit is taken from the first directory that has it, in the order of the list above, so a chip can replace a unit of the common part.

| Tool | Purpose |
|---|---|
| `tools/gen_leaves.py [--check]` | writes `leaves/` from `families/`, after each change there or in the file lists |
| `tools/rts.py run LEAF TEST` | builds a runtime with a program of `tests/`, runs it in a simulator and checks what it wrote |
| `tools/test_all.py [FAMILY...]` | the same for all crates and tests of a family; what CI runs |
| `tools/board.py [BOARD...]` | builds the tests as images for real boards, with the result on the LED; see [boards/](boards/) |
| `tools/avr_all.py [DEVICE...]` | builds and tests the runtimes for every AVR chip |
| `tools/avr_sim.py --device DEVICE ELF` | runs a program in our own simulator of the AVR chips |
| `tools/gen_registers.py [--check] [CRATE...]` | writes the register files of the crates, which their `registers.toml` lists, from the release of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd) that `tools/svd.toml` names |
| `tools/gen_avr_devices.py [--check]` | writes the files for each AVR chip, from the same release. Needs the `clang` of the compiler, which knows the architecture of a chip |
| `tools/uf2.py ELF` | writes a program as UF2, for the boot loader of RP2040 and RP2350 |
| `tools/teensy_hex.py IMAGE` | checks a program for a Teensy board and makes the file for its loader |
| `tools/esp_image.py --chip CHIP ELF IMAGE` | makes the flash image for a chip of Espressif |
| `tools/gen_boot2.py [--check]` | writes the second boot stages of the RP2040 |
| `tools/gen_irq_names.py` | writes `Ada.Interrupts.Names` from the device headers of the vendor |
| `tools/prove.py` | runs GNATprove on the units of `proof/projects.toml`, and on the small applications in `proof_clients/`; `proof/unproved.txt` lists the checks that are still open |
| `tools/check_closure.py ADALIB` | finds units and symbols that a runtime lacks |
| `tools/provenance.py` | checks `provenance.csv`, which names the origin of each file that others wrote |

## Licence

GPL 3 with the [GCC Runtime Library Exception](COPYING.RUNTIME), so programs may have any licence. Those support routines in `rts_builtins` that come from LLVM, and `rts_unwind`, are under Apache 2.0 with the LLVM exception, those from avr-libc under the [modified BSD licence](rts_builtins/avr/LICENSE.avr-libc). The second boot stage, which is part of every program for the RP2040, comes from the pico-sdk and is under the [BSD licence of Raspberry Pi](rts_support_rp2/boot2/LICENSE.TXT). The [window vectors](rts_core_xtensa/windowed/window_vectors.S), part of every program for ESP32 and ESP32-S3, come from Cadence and are under the MIT licence. The notices of these three have to go with a program that contains the code. The register files have the licence and the copyright notice of the SVD they come from in their first lines: Apache 2.0 or BSD; they hold only names, addresses and bits. The texts are in [LICENSES](LICENSES). Some specifications are those of the Ada Reference Manual, which allows copies if changes are marked. `provenance.csv` has the licence of each file that others wrote.
