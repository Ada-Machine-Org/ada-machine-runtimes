# What each runtime has to do

The three profiles, so that there is something to test a runtime against. Where processors differ, the table says so. The column *Test* names the program in [`tests/`](../tests/) that checks it; "—" means that nothing does yet. It covers all chip families, also those that [have not moved here yet](../README.md); a test for them that is not in `tests/` comes with them.

## All profiles

| Subject | Requirement | Test |
|---|---|---|
| Start | Memory is initialized, the clocks run as configured, library units are elaborated, then the main program runs. A clock that does not start does not stop the program: `System.Clock_Status.Current` says what happened. | `console`; the clocks only on a board |
| End of the main program | `light`: the processor stops, as after a fault. With tasking: the other tasks go on. | `tasking` |
| Console | `Ada.Text_IO` writes to a buffer in memory (`Console_FIFO`), never to a peripheral, and never waits. What does not fit is counted in `Dropped`. With `Console_Size = 0` nothing of it is in the program. | `console` |
| Last chance handler | Writes name or place of the exception and the message to the console, disables interrupts, then stops the processor; or restarts it with `Restart_On_Fault = true`. An application can put [its own](#a-handler-of-the-application) in its place. | `last_chance`, `own_last_chance`, `own_handler`, `own_handler_light` |
| Processor fault | One line on the console with the number, the program counter and the status registers, then the processor stops or restarts. In between, an application can have [a handler of its own](#a-handler-for-faults-of-the-processor). An AVR has no faults; there it is about interrupts without a handler. | `overflow`, `overflow_main`, `faults`, `own_fault_handler*` |
| Stack of the main program | `Main_Stack_Size` bytes at the start of the memory, so an overflow leaves the memory where the chip has nothing below, and does not change data. On the ESP32 the first 8 KB below are variables of the ROM, and an overflow into them is not noticed. With tasking the stack of the interrupts lies in between: a longer overflow is detected, a short one spoils an interrupt that comes at that time. With Armv8-M the processor checks the limit. | `overflow_main` |
| Secondary stack | `Secondary_Stack_Size` bytes for each task, static. Too small a one raises `Storage_Error`. | `console` |
| Heap | What is left of the memory. `Heap_Reserve` bytes must be left, else the program does not link. In `light` and `light_tasking`, `Unchecked_Deallocation` frees nothing. | `heap_light`; `heap` and `heap_error` (`embedded`) |
| Types of C | `Interfaces.C` has the types of the C compiler. RISC-V has no `long_double`. | `c_types` |
| Atomic objects | `System.Atomic_Operations` and `Atomic` up to the size of a word. | `atomics`, `atomics_c` |

## Exceptions and finalization

| | `light`, `light_tasking` | `embedded` | Test |
|---|---|---|---|
| Run-time checks | yes | yes | `console` |
| Handler in the same subprogram | yes | yes | `console` |
| Handler in a caller | no: `No_Exception_Propagation`, last chance handler | yes | `exceptions` |
| Exception that leaves a task | last chance handler | last chance handler: it writes the exception, then the program stops. The language would only end the task, but a Jorvik task must never end. A handler of the application may decide otherwise. | `unhandled`, `own_handler` |
| Controlled types | no: `No_Finalization` | yes | `finalization` |
| Bounded and indefinite containers | no | yes | `containers` |
| Size of an object that no address can express | `Storage_Error`, last chance handler | `Storage_Error` | `allocation` |
| Pool of an access type with `Storage_Size` | — | yes, with the alignment of the type | `allocation` |

## A handler of the application

A procedure with the external name `__gnat_last_chance_handler` takes the place of the one in the runtime. It is called for every exception that nobody handles, in the main program or in a task.

In `embedded` it gets the exception:

```ada
procedure Handle (Except : Ada.Exceptions.Exception_Occurrence)
  with Export, Convention => C, No_Return,
       External_Name => "__gnat_last_chance_handler";
```

In `light` and `light_tasking` it gets the address of a text that ends with a zero, the message or the name of the source file, and the line or 0:

```ada
procedure Handle (Message : System.Address; Line : Interfaces.C.int)
  with Export, Convention => C, No_Return,
       External_Name => "__gnat_last_chance_handler";
```

Put it into a package that the main program names in a `with` clause. If the package is in a library project of its own, that project has to name `runtime_build.gpr` in a `with` clause; otherwise the linker may see the runtime first and take its handler. The handler runs in the task that raised the exception, on its stack and with its priority; `Ada.Task_Identification.Current_Task` tells which one. Interrupts and the other tasks go on, so it can bring outputs to a safe state first. It must not return. It ends in one of two ways:

- `System.Machine_Reset.Stop` stops the whole program, or restarts it with `Restart_On_Fault = true`, as the handler of the runtime does.
- An endless loop with `delay until Ada.Real_Time.Time_Last` stops only this task. The others go on, without what the task was there for.

[`tests/own_handler`](../tests/own_handler/) and [`tests/own_handler_light`](../tests/own_handler_light/) do both.

## A handler for faults of the processor

A wrong address, an illegal instruction or a stack overflow that the processor notices is not an exception, and the handler above is not called. For these an application can define a second one, in every profile:

```ada
with Fault_Reports;

package Safe_State is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C,
          External_Name => "__gnat_fault_handler";

end Safe_State;
```

The main program names the package in a `with` clause; for a library project, the same holds as above. Before the handler, the runtime writes its line to the console. The report has the numbers of that line, on every processor under the same names:

| Component | Cortex-M | RISC-V | Xtensa |
|---|---|---|---|
| `Number` | number of the exception: 3 HardFault, which includes bus faults, 4 memory protection, 6 usage. On Armv6-M always 3 | `mcause` | vector: 8 or 9 a fault, 10 one inside another |
| `Status` | `CFSR`: the reason, also for a HardFault; 0 on Armv6-M | `mtval` | `EXCCAUSE` |
| `PC` | the instruction. After a write it can be a later one | the instruction | the instruction |
| `Caller` | `LR` | `ra` | `a0` |
| `Data_Address` | if the processor knows it; never on Armv6-M | of a wrong load or store | of a wrong load or store |

What is not known is `Null_Address`. With tasking, `Ada.Task_Identification.Current_Task` tells which task it was; if an interrupt handler failed, the task that it interrupted.

The program is over when the handler begins:

- Interrupts are disabled, and no task goes on. So no `delay`, no protected objects, and nothing that waits for an interrupt. `Clock` goes on for a while, but do not rely on it.
- It runs on the stack of the main program, from its start on, as the old one may be the reason for the fault. `Main_Stack_Size` has to be enough for it. On AVR it goes on below the interrupted program.
- Variables may be wrong. The handler should use as few as possible, and it can come before the program is elaborated.
- An exception must not leave it. That would call the last chance handler, where nothing may wait either: a `delay until` or an entry call that is meant to stop only one task gives `the fault handler must not wait` on the console, and the program stops.

So it is the place to switch outputs off, to keep the report in a variable in the section `.noinit`, which a restart does not clear, or to send it over a UART by polling. When the handler returns, the runtime stops the program, or restarts it with `Restart_On_Fault = true`.

A fault in the handler does the same: the console gets `fault in the fault handler`, and the handler is not called again. There is one exception. On Armv6-M (RP2040, SAMD21, Teensy LC), a second fault after one in an interrupt handler locks the processor up, and then only a watchdog can restart it.

In `light`, an interrupt without a handler counts as a fault too: `Number` is 16 or more on Cortex-M for one of the chip, 15 for SysTick, 14 for PendSV, 11 for SVCall and 2 for NMI. On RISC-V it has its highest bit set. On Xtensa it is the level, below 8, and `Status` has the lines that wait and are enabled, one bit for each. With tasking, it raises `Program_Error` in the kernel, which is for the last chance handler. An AVR has no faults, so this is all the handler is for there, and the report is empty.

[`tests/own_fault_handler`](../tests/own_fault_handler/) and the tests with longer names next to it check this.

## Tasking: `light_tasking` and `embedded`

`pragma Profile (Jorvik)`, with the policies `FIFO_Within_Priorities` and `Ceiling_Locking`. One processor.

| Subject | Requirement | Test |
|---|---|---|
| Tasks | At library level, static, never end. Priorities `System.Priority`; a higher one preempts at once. | `tasking` |
| Stack of a task | `Default_Task_Stack_Size` or `Storage_Size`. An overflow is detected on Armv8-M only; elsewhere it changes the memory below. | `overflow_task` |
| Protected objects | Ceiling locking: a call raises the priority to the ceiling. A caller above the ceiling is an error that raises `Program_Error`. Several entries, barriers of components, literals and comparisons (`Pure_Barriers`), queues in the order of arrival. | `jorvik`, `ceiling` |
| Timing events | The handler runs in the interrupt of the kernel timer, not early, and not while a protected action of its object goes on. An exception that leaves the handler has no effect in `embedded`; in the other profiles it ends the program. | `jorvik`, `event_ceiling`, `interrupt_raise` |
| Suspension objects | `Ada.Synchronous_Task_Control` | `tasking` |
| Time | `Ada.Real_Time.Clock` never goes back and does not wrap within centuries. `delay until` never ends early, and at most one tick late if no other task runs: a tick is 1 ms where the kernel uses SysTick, else that of the timer. | `tasking`, `wake_up` |
| Interrupts | `Attach_Handler` on a protected procedure; `Interrupt_Priority` gives the priority in the interrupt controller, so handlers nest where it has several levels. Armv6-M masks all interrupts at once: no nesting. All handlers share `Interrupt_Stack_Size` bytes. A function that returns a `String` or the like uses `Interrupt_Secondary_Stack_Size` bytes that belong to the interrupts. | `tasking` (one handler, no nesting) |
| Floating point | Registers of the FPU are kept over a task switch and in handlers. | `tasking` |
| Idle | The processor sleeps (`wfi`, `sleep`). | — |

In `light`, an interrupt handler is a parameterless procedure under a name that the core knows: `__irq<number>_handler` on Cortex-M.

A setting without an implementation does not compile. A clock that the chip cannot make, for instance, is a `Compile_Time_Error`. The entries `[[refused]]` in `families/` are such settings, and CI checks that they do not compile.

## Not measured yet

`tests/timing` measures a task switch and a call of a protected procedure. The numbers are only true on a board, so there are none here yet. The time from an interrupt to its handler and the memory of an empty program are open too.
