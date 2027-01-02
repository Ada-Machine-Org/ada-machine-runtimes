# Adding a chip family

Follow the example of the RP2350: [families/rp2350.toml](../families/rp2350.toml), [rts_support_rp2](../rts_support_rp2) and [rts_core_cortexm](../rts_core_cortexm).

## What a family consists of

1. `families/<family>.toml`: the description of the family. It names the architecture, the profiles, the source directories, the variables, the linker symbols and the simulator. The architecture is a table of `families/arch.toml`; its switches are in `compilers/llvm/arch.toml` and `compilers/gcc/arch.toml`. The generator [tools/gen_leaves.py](../tools/gen_leaves.py) makes the crate `leaves/<family>_rts` from this file, with a directory for each profile. The comments in the generator and `families/common.toml` explain the keys.
2. `rts_support_<family>/`: the code for the chip. `src/` is for all profiles, `tasking/` is for the kernel, `ld/` is for the linker script. `alire.toml` and `<crate>.gpr` are like those of the other crates. Copy the lines `version`, `maintainers`, `maintainers-logins` and `website` from another crate: the generator changes them when `release.toml` changes.
3. `rts_core_<processor>/`, only if the processor is new: start-up, vectors or trap entry, `System.Interrupt_Lock`, `System.Machine_Reset`, `System.Faults`, and `System.BB.CPU_Primitives` for the kernel.

## What each part has to provide

In the column *From*, "core" is `rts_core_<processor>` and "support" is `rts_support_<family>`. "Weak" means that the symbol may be missing; then the start-up code does not call it. This is only so on Cortex-M. On RISC-V and Xtensa, each support crate has to define these symbols.

| Unit or symbol | From | Meaning |
|---|---|---|
| `System.Interrupt_Lock` (body) | core | masks interrupts for a few instructions; the console uses it |
| `System.Faults` | core | The trap entry calls it. It calls `System.Fault_Handling.Start`, writes one line to the console, and calls `Finish` with a report for the handler of the application. The trap entry has to disable interrupts and use the stack of the main program from its start on. It has to leave the processor in a state in which it takes another fault |
| `System.Machine_Reset` (body) | core, or support if the chip needs its own way, as `rts_support_rp2` | `Stop`: restarts if `Rts_Config.Restart_On_Fault` is set. Otherwise it halts, and the console stays readable |
| `__gnat_clock_init` (weak on Cortex-M) | support | sets up the clocks. It is called after `.data` and `.bss` are ready and before `main`. Not on AVR |
| `__chip_early_init` (weak on Cortex-M) | support | assembler code that runs before the memory is ready: watchdog, state from the boot loader. Not on AVR |
| `__gnat_main_done` | core or `s-maidon.adb` | what happens after the main program |
| `System.BB.Parameters` | support; on AVR core | `Clock_Frequency`, `Ticks_Per_Second`, the range of interrupts, the stack sizes from `Rts_Config` |
| `System.BB.Alarm` (body) | core or support | the only timer of the kernel; the spec is in core |
| `System.BB.Board_Support` (body) | core | interrupt controller |
| `System.Chip_Reset` (body) | support, only RISC-V | how to restart the chip, because the architecture has no way to do it |
| `System.BB.Interrupt_Controller` (body) | support, or a directory of `rts_core_riscv`; only RISC-V | the interrupt controller, because the architecture does not define one |
| `Ada.Interrupts.Names` | support | generated from the description of the vendor, if there is one |

`Rts_Config` has all settings, with the same names for every crate. `Rts_Config.Cfg.<Literal>` are the literals of its enumerations.

## The embedded profile

This profile needs everything that `light_tasking` needs, and `embedded` in `profiles` of the family file. The generator adds the units of `rts_sources/machine_embedded`. For GNAT-LLVM it also adds the unwinder [rts_llvm_unwind](../rts_llvm_unwind): the code that finds the handler of an exception in a caller. GCC has an unwinder in its libgcc.

The linker script has to define:

- `__heap_start` and `__heap_end`. They may be equal. Then the program has no heap, but exceptions still work.
- on Arm: `.ARM.extab`, then `.ARM.exidx` between `__exidx_start` and `__exidx_end`. They have to be in memory that the processor can read like any other. `ld/cortexm-sections.ld` does this.
- on other processors: `.eh_frame_hdr`, `.eh_frame` and `.gcc_except_table`, also in memory that the processor can read like any other. The symbols around them come from `rts_sources/ld`.

The two linkers need different text for `.eh_frame`. With the linker of LLVM there must be no `KEEP` around it, or the linker cannot leave anything out of the image. GNU ld needs the `KEEP`. So `rts_core_riscv` has one `eh-frame.ld` for each of them, in `ld/llvm` and `ld/gcc`.

These are the default stacks for the main program and for each task. They are this large because one `raise` takes 1.5 to 6 KB:

| Processor | Default stack |
|---|---|
| Cortex-M, 32-bit RISC-V, Xtensa with the call0 ABI | 8 KB |
| Xtensa with register windows: its frames and interrupts take more | 12 KB |

Assembler code needs no tables. The search for a handler ends there, and then the last chance handler runs: the code for an exception that nobody handles.

## Two kinds of timer

`kernel` in the family file chooses the version of the kernel clock:

- `timer32` is for a counter with few bits. The kernel counts the periods of the timer and sets alarms relative to now.
- `timer64` is for a counter that never wraps. `System.BB.Alarm.Read_Clock` returns the whole counter. `Set` takes an absolute time. This time may be in the past; then the interrupt has to come at once.

AVR has a third version, `timer16`.

## RISC-V

- `rts_core_riscv` has the start-up code, the trap handler and the context switch. The files also have the code for RV64, but no runtime here uses or tests it. `core` in the family file adds the directory `atomics` for a processor without atomic instructions.
- `__chip_early_init` and `__gnat_clock_init` are not weak here. Each support crate has both.
- The number of an interrupt (`Interrupt_ID`) is never 0, because the kernel passes it on as a `Positive`.
- A linker script defines the regions `CODE`, `CONST`, `DATA` and `LOAD`, and includes the parts from `rts_core_riscv/ld`. `LOAD` is where the initial values of the variables are stored.
- There are two files `riscv-unwind.ld`: one in `unwind`, for profiles in which an exception can reach a caller, and one in `no_unwind`. The generator puts the right directory on the path.
- `Interfaces.C` comes from `rts_core_riscv`, without `long_double`. `light` is the directory for the light profiles, `embedded` is for the other one. Name it in `core`.

## Two compilers

GNAT-LLVM is the default. GNAT with GCC has to work too, for the processors that it supports. `RTS_COMPILER` in the project files chooses the compiler. A directory for LLVM only has `llvm` in its name, and a directory for GCC only has `gcc`. One exception is `rts_llvm_builtins`: its routines are from LLVM, but GCC uses them too, for the ESP32:

| | GNAT-LLVM | GNAT with GCC |
|---|---|---|
| Switches, version | `compilers/llvm` | `compilers/gcc` |
| Division, `Float` and other support routines | `rts_llvm_builtins` | libgcc; on AVR also avr-libc; on the ESP32 `rts_llvm_builtins` |
| Unwinder | `rts_llvm_unwind` | libgcc; `rts_sources/gcc_dwarf` finds the tables on RISC-V |
| Atomic operations of a processor that has none | calls `__sync_*`, from `rts_core_*` | calls `__atomic_*`: `rts_sources/gcc_atomics` makes them from `__sync_*` |

On Xtensa, GNAT with GCC works for `esp32_rts`, with the profiles `light` and `light_tasking`. There is no GNAT with GCC for the ESP32-S3 and the ESP8266. Three things are special, and `compilers/gcc/arch.toml` has a key or a switch for each:

- GPRbuild does not know how to make a library for this target. The crate has a `runtime.gcc.xml` that says it, and `gen-ada-source-path.sh` copies it to the directory of the runtime (`runtime_xml`).
- The libgcc of this compiler is for a big-endian processor. The support routines come from `rts_llvm_builtins` (`builtins`). The unwinder is in libgcc too, so there is no `embedded` with GCC (`profiles`).
- GCC joins a multiplication and an addition or subtraction into one instruction. GNAT-LLVM does not do this for Ada. The `Sqrt` of `Float` is then not exact enough, so the switch is `-ffp-contract=off`.

Assembler files and assembler in Ada have to be right for both compilers. If a test is only for one compiler, its `test.toml` says so (`compilers`) and gives the reason.

## Several chips that differ much

The example is [families/avr.toml](../families/avr.toml). One crate is for chips with different processors, vectors and memories:

- `mcu` names a variable. The compilers get its value as their processor. It is also a part of the name of the [directory for the objects](../README.md#where-the-objects-are).
- `{Device}` in a directory of `sources` stands for the value of that variable. All these directories have files with the same names.
- `[config.values]` computes a setting from constants of the chip, for example from the size of its memory.
- `values.<profile>` limits a variable to what the profile supports.
- `Device` has no `default`: the application has to choose. `example` is the value for our tools.
- The directories come from a table in the repository. The tool [tools/gen_avr_devices.py](../tools/gen_avr_devices.py) writes both.

For an `Integer` of 16 bits there are the lists `light16` and `light_tasking16`. For a timer of 16 bits there is the kernel directory `gnarl/timer16`. Some chips are too small for a console. A test for them gives its result in a variable: `result` in its `test.toml`, as in `tests/tiny`.

## Settings and profiles

A variable of a family, or of `families/common.toml`, is one setting of the crate for all profiles:

- `profiles` names the profiles that have it. In the others, a value for it does not compile.
- `default` can be a table with a value for each profile. An Alire variable has only one default. So the generator takes one that means "automatic": 0, or -1 if 0 is a value that somebody can choose. `Rts_Config` replaces it with the value of the profile.
- The generator adds these values and the profiles to the help text. `Rts_Config` has the settings of its own profile only.

## Rules

- **Output**: no unit uses a UART. Output goes to `System.Console`, that is, to memory.
- **Registers** come from the SVDs, the register descriptions, of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd). Do not write an address, mask or shift of a register by hand. `registers.toml` of a crate says which registers a unit needs. [tools/gen_registers.py](../tools/gen_registers.py) writes a private package for the unit, or a header for the start code. Registers are whole words there, with `Volatile_Full_Access`. If something is missing in the SVD, add it to the SVD.
- **Limits** from the manual of the vendor (frequency, divider, size) are a `pragma Compile_Time_Error`, so a wrong setting does not compile. Code that waits for hardware stops waiting after a time.
- **SPARK**: our own units are in SPARK wherever that is possible: `SPARK_Mode`, `Global`, `Always_Terminates`. Do not hide an unproved check with an assumption or a justification. Postconditions say everything that an application can use, even if the body cannot be proved. [PROVING.md](PROVING.md) says how such a contract is checked.
- **Memory**: the stacks are at the start of the memory. The heap is what is left at the end: `__heap_start`, `__heap_end`.
- **Source files**: `runtime.*.lst` may name only units that are needed. The compiler sees every file of a directory on the search path. So a unit that is only for some profiles needs its own directory.
- **Origin of files**: a file from another project keeps its header and gets a row in `provenance.csv`. Our own files begin with an SPDX line. If such a file is derived from another one, it says from which.
- **Comments** say what the next reader needs, in short sentences. They do not report about the work.

## Checking

1. Write the crates and build a runtime:

```bash
tools/gen_leaves.py && tools/rts.py lib light_tasking_rp2350
```

2. Look for missing units and symbols:

```bash
tools/check_closure.py out/light_tasking_rp2350/runtime/rts/light_tasking-llvm/adalib
```

3. Run a test in the simulator:

```bash
tools/rts.py run light_tasking_rp2350 tasking
```

4. Do the same with GCC. gnat-llvm must be in `PATH` for this too, because the tools use its `llvm-nm`, `llvm-readelf` and `llvm-objcopy`:

```bash
RTS_COMPILER=gcc tools/rts.py run light_tasking_rp2350 tasking
```

5. Run all tests that `tools/test_all.py` finds for the runtime. They have to pass. [PROFILES.md](PROFILES.md) says what they check.
6. Put the result into [STATUS.md](STATUS.md): built, passed in a simulator, passed on a board.
7. Write a page `docs/chips/<family>.md` for users: boards, settings, flashing and limits.

More about the tests:

- A directory `tests/<test>/<family>` or `tests/<test>/<core>` has the files that are different for a family or a core.
- If a test is only for some families, its `test.toml` names them (`families`).
- `tests/numerics` checks the support routines. Run it on every new processor.
- With `RTS_BUILD=checked` the runtime itself is compiled with checks and assertions. This finds mistakes in a new port that the tests do not show. `tools/test_all.py` does this at the end with some of the tests. On AVR it takes much more RAM, for the texts of the checks.
- The table `[simulator]` of the family file says how to start the simulator. The comment in [tools/simulate.py](../tools/simulate.py) explains its keys.
