# Adding a chip family

[families/avr.toml](../families/avr.toml), [rts_support_avr](../rts_support_avr) and [rts_core_avr](../rts_core_avr) are what is here so far. It is a special case: one crate for [several chips that differ much](#several-chips-that-differ-much). For a family of one or few chips, those that have not moved here yet are the better example, such as [stm32f4](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/families/stm32f4.toml) with its [support crate](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/rts_support_stm32f4) and the [core for Cortex-M](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/rts_core_cortexm); [the same page there](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/docs/PORTING.md) has what is special about RISC-V and the profile `embedded`. The studies that preceded each port, with sources and measurements, are [there](https://github.com/Ada-Machine-Org/ada-machine/tree/41073b53e48f94ff795f4460a4e903f9fd0b9c31/runtimes/docs/porting) as well.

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
| `Ada.Interrupts.Names` | support | generated from the vendor's description where one exists |

`Rts_Config` has all settings under the same names for every crate; `Rts_Config.Cfg.<Literal>` are the literals of its enumerations.

## Two kinds of timer

For an AVR there is a third one, `timer16`, and it is the only one here so far. The other two come with the first family that needs them.

`kernel` in the family file chooses between two versions of the kernel's clock. With a counter of few bits, the kernel counts periods of the timer and sets alarms relative to now. `timer64` is for a counter that never wraps: `System.BB.Alarm.Read_Clock` returns all of it and `Set` takes an absolute time, also one that has passed already, which has to interrupt at once.

## Several chips that differ much

One crate serves chips with different processors, vectors and memories:

- `mcu` gives the value of a variable to the compilers as their processor.
- `{Device}` in a directory of `sources` is the value of that variable. All these directories hold files of the same names.
- `[config.values]` computes a setting from constants of the chip, such as the size of its memory.
- `values.<profile>` and `default.<profile>` limit a variable to what the profile supports.
- The directories come from a table that is committed, and a tool that writes both ([tools/gen_avr_devices.py](../tools/gen_avr_devices.py)).

For `Integer` of 16 bits there are the lists `light16` and `light_tasking16`, and for a timer of 16 bits the kernel directory `gnarl/timer16`. A test for chips too small for a console gives its result in a variable: `result` in its `test.toml`, as in `tests/tiny`.

## Rules

- No unit touches a UART. Output is `System.Console`, that is, memory.
- Registers are whole words: `Interfaces.Unsigned_32` objects with `Volatile, Import, Address`, and masks. No records with component clauses over registers unless they have `Volatile_Full_Access`.
- What the vendor's manual limits (frequency, divider, size) is a `pragma Compile_Time_Error`, so that a wrong setting does not compile. Waiting for hardware ends after a time.
- Our own units are in SPARK wherever that is possible: `SPARK_Mode`, `Global`, `Always_Terminates`. Nothing is assumed or justified away. Postconditions say all that an application can use, also where the body can't be proved; [PROVING.md](PROVING.md) says how such a contract is checked.
- The stacks are at the start of the memory. The heap is what is left at the end: `__heap_start`, `__heap_end`.
- `runtime.*.lst` may name only units that are needed, and the compiler sees every file of a directory that is on the search path. A unit for some profiles only needs a directory of its own.
- Each file of others keeps its header and gets a row in `provenance.csv`. Each of ours begins with an SPDX line and, if it is derived, says from what.
- Comments say what the next reader needs, in short sentences. No reports about the work.

## Checking

```bash
tools/gen_leaves.py && tools/rts.py lib light_tasking_avr
```

```bash
tools/check_closure.py out/light_tasking_avr/runtime/adalib
```

```bash
tools/rts.py run light_tasking_avr tasking
```

All tests that `tools/test_all.py` finds for a runtime have to pass ([PROFILES.md](PROFILES.md) says what they check); a directory `tests/<test>/<family>` or `<core>` holds what differs. A test for some families only names them in its `test.toml` (`families`). The result goes into [STATUS.md](STATUS.md): built, passed in a simulator, passed on a board. A page `docs/chips/<family>.md` tells users about boards, settings, flashing and limits. With `RTS_BUILD=checked` the runtime itself is compiled with checks and assertions; it finds mistakes in a new port that the tests do not show. `tools/test_all.py` does that at the end with some of the tests; on AVR it takes much more RAM, for the texts of the checks. The table `[simulator]` of the family file says how to start the simulator; the comment in [tools/simulate.py](../tools/simulate.py) explains its keys. `tests/numerics` checks the support routines; run it on every new processor.
