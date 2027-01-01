# Adding a chip family

[families/rp2350.toml](../families/rp2350.toml), [rts_support_rp2](../rts_support_rp2) and [rts_core_cortexm](../rts_core_cortexm) are the example to follow. The studies that preceded each port, with sources and measurements, are [in ada-machine](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/docs/porting).

## What a family consists of

1. `families/<family>.toml`: architecture (a table of `families/arch.toml`), profiles, source directories, variables, linker symbols, simulator. The generator [tools/gen_leaves.py](../tools/gen_leaves.py) turns it into one crate per profile; its comments and `families/common.toml` explain the keys.
2. `rts_support_<family>/`: `src/` for all profiles, `tasking/` for the kernel, `ld/` for the linker script, `alire.toml` and `<crate>.gpr` like the others.
3. If the processor is new, `rts_core_<processor>/`: start-up, vectors or trap entry, `System.Interrupt_Lock`, `System.Machine_Reset`, `System.Faults`, and `System.BB.CPU_Primitives` for the kernel.

## What each part has to provide

| Unit or symbol | From | Meaning |
|---|---|---|
| `System.Interrupt_Lock` (body) | core | masks interrupts for a few instructions; used by the console |
| `System.Faults` | core | Called by the trap entry: `System.Fault_Handling.Start`, one line on the console, then `Finish` with a report for the handler of the application. The entry has to disable interrupts, take the stack of the main program from its start on, and leave the processor so that another fault is taken |
| `System.Machine_Reset` (body) | core | `Stop`: restart if `Rts_Config.Restart_On_Fault`, else halt with the console readable |
| `__gnat_clock_init` (weak) | support | clocks; called after `.data` and `.bss` are ready and before `main`. Not on AVR |
| `__chip_early_init` (weak) | support | assembler before memory is ready: watchdog, boot loader state. Not on AVR |
| `__gnat_main_done` | core or `s-maidon.adb` | what follows the main program |
| `System.BB.Parameters` | support | `Clock_Frequency`, `Ticks_Per_Second`, interrupt range, stack sizes from `Rts_Config` |
| `System.BB.Alarm` (body) | core or support | the one timer of the kernel; the spec is that of the core |
| `System.BB.Board_Support` (body) | core | interrupt controller |
| `System.Chip_Reset` (body) | support, RISC-V only | how to restart the chip; the architecture has no way |
| `System.BB.Interrupt_Controller` (body) | support, or a directory of `rts_core_riscv`; RISC-V only | the architecture leaves the controller to the chip |
| `Ada.Interrupts.Names` | support | generated from the vendor's description where one exists |

`Rts_Config` has all settings under the same names for every crate; `Rts_Config.Cfg.<Literal>` are the literals of its enumerations.

## The embedded profile

It needs what `light_tasking` needs, and `embedded` in `profiles` of the family file. The generator adds [rts_unwind](../rts_unwind) and the units of `rts_sources/machine_embedded`. The linker script has to have:

- `__heap_start` and `__heap_end`. They may be equal; the program then has no heap, but exceptions still work.
- on Arm: `.ARM.extab`, then `.ARM.exidx` between `__exidx_start` and `__exidx_end`, in memory that is read like any other. `ld/cortexm-sections.ld` does it.
- elsewhere: `.eh_frame_hdr`, `.eh_frame` and `.gcc_except_table`, in memory that is read like any other. The symbols around them come from `rts_unwind/ld`. Do not write `KEEP` around them, or nothing can be left out of the image.

Default stacks, for the main program and for each task: 8 KB on Cortex-M, 32-bit RISC-V and Xtensa with the call0 ABI, 12 KB on Xtensa with register windows, whose frames and interrupts take more, 16 KB on 64-bit RISC-V, because one `raise` takes 1.5 to 6 KB. Assembler needs no tables: the search for a handler ends there, and the last chance handler follows.

## Two kinds of timer

For an AVR there is a third one, `timer16`.

`kernel` in the family file chooses between two versions of the kernel's clock. With a counter of few bits, the kernel counts periods of the timer and sets alarms relative to now. `timer64` is for a counter that never wraps: `System.BB.Alarm.Read_Clock` returns all of it and `Set` takes an absolute time, also one that has passed already, which has to interrupt at once.

## RISC-V

- `rts_core_riscv` has the start-up code, the trap handler and the context switch for RV32 and RV64. `core` in the family file adds directories: `plic` and `clint` for chips with these, `atomics` for a processor without atomic instructions.
- `__chip_early_init` and `__gnat_clock_init` are not weak here: each support crate has both.
- The number of an interrupt (`Interrupt_ID`) is never 0: the kernel hands it on as a `Positive`.
- A linker script defines the regions `CODE`, `CONST`, `DATA` and `LOAD` (where the initial values of the variables are stored) and includes the parts from `rts_core_riscv/ld`. `riscv-unwind.ld` exists twice, in `unwind` for profiles that propagate exceptions and in `no_unwind`; the generator puts the right directory on the path.
- Outside of the first 2 GB of a 64-bit address space the compiler's unwind tables must have addresses near the code even if nobody reads them: `riscv-tables.ld`.
- `Interfaces.C` comes from here, without `long_double`: `core` has `light` for the light profiles and `embedded` for the other one.

## Several chips that differ much

[families/avr.toml](../families/avr.toml) is the example. One crate serves chips with different processors, vectors and memories:

- `mcu` gives the value of a variable to the compilers as their processor.
- `{Device}` in a directory of `sources` is the value of that variable. All these directories hold files of the same names.
- `[config.values]` computes a setting from constants of the chip, such as the size of its memory.
- `values.<profile>` and `default.<profile>` limit a variable to what the profile supports.
- The directories come from a table that is committed, and a tool that writes both ([tools/gen_avr_devices.py](../tools/gen_avr_devices.py)).

For `Integer` of 16 bits there are the lists `light16` and `light_tasking16`, and for a timer of 16 bits the kernel directory `gnarl/timer16`. A test for chips too small for a console gives its result in a variable: `result` in its `test.toml`, as in `tests/tiny`.

## Rules

- No unit touches a UART. Output is `System.Console`, that is, memory.
- Registers come from the SVDs of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd): no address, mask or shift of a register is written by hand. `registers.toml` of a crate says which ones a unit needs, and [tools/gen_registers.py](../tools/gen_registers.py) writes a private package for the unit, or a header for the start code. Registers are whole words there, with `Volatile_Full_Access`. What the SVD lacks is added to the SVD. Only PolarFire, with the CLINT and PLIC of `rts_core_riscv`, still has addresses by hand, as its SVD is not in a release yet.
- What the vendor's manual limits (frequency, divider, size) is a `pragma Compile_Time_Error`, so that a wrong setting does not compile. Waiting for hardware ends after a time.
- Our own units are in SPARK wherever that is possible: `SPARK_Mode`, `Global`, `Always_Terminates`. Nothing is assumed or justified away. Postconditions say all that an application can use, also where the body can't be proved; [PROVING.md](PROVING.md) says how such a contract is checked.
- The stacks are at the start of the memory. The heap is what is left at the end: `__heap_start`, `__heap_end`.
- `runtime.*.lst` may name only units that are needed, and the compiler sees every file of a directory that is on the search path. A unit for some profiles only needs a directory of its own.
- Each file of others keeps its header and gets a row in `provenance.csv`. Each of ours begins with an SPDX line and, if it is derived, says from what.
- Comments say what the next reader needs, in short sentences. No reports about the work.

## Checking

```bash
tools/gen_leaves.py && tools/rts.py lib light_tasking_rp2350
```

```bash
tools/check_closure.py out/light_tasking_rp2350/runtime/adalib
```

```bash
tools/rts.py run light_tasking_rp2350 tasking
```

All tests that `tools/test_all.py` finds for a runtime have to pass ([PROFILES.md](PROFILES.md) says what they check); a directory `tests/<test>/<family>` or `<core>` holds what differs. A test for some families only names them in its `test.toml` (`families`). The result goes into [STATUS.md](STATUS.md): built, passed in a simulator, passed on a board. A page `docs/chips/<family>.md` tells users about boards, settings, flashing and limits. With `RTS_BUILD=checked` the runtime itself is compiled with checks and assertions; it finds mistakes in a new port that the tests do not show. `tools/test_all.py` does that at the end with some of the tests; on AVR it takes much more RAM, for the texts of the checks. The table `[simulator]` of the family file says how to start the simulator; the comment in [tools/simulate.py](../tools/simulate.py) explains its keys. `tests/numerics` checks the support routines; run it on every new processor.
