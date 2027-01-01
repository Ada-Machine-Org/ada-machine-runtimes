# What each runtime has to do

This page says what you can expect from a runtime with each profile: `light`, `light_tasking` and `embedded`. Your project chooses the profile with [`RTS_PROFILE`](../README.md#use-a-runtime). Where processors differ, the page says so. The column *Test* names the programs in [`tests/`](../tests/) that check this; "—" means that no test checks it yet.

Two terms are used often:

- The **last chance handler** is the procedure that the runtime calls for an exception that nobody handles.
- The **console** is the output of `Ada.Text_IO`: a buffer in memory. See [Text output](../README.md#text-output-no-default-uart).

## All profiles

| Subject | What the runtime does | Test |
|---|---|---|
| Start | It sets up the memory and the clocks as configured, and elaborates (initializes) the library units. Then the main program runs. If a clock does not start, the program still runs: `System.Clock_Status.Current` says what happened. | `console`; the clocks only on a board |
| End of the main program | `light`: the processor stops, as after a fault. With tasking: the other tasks go on. | `tasking` |
| Console | `Ada.Text_IO` writes to a buffer in memory (`Console_FIFO`), never to a peripheral. It never waits. `Dropped` counts the characters that do not fit. With `Console_Size = 0`, no part of the console is in the program. | `console` |
| Last chance handler | It writes the name or the place of the exception, and the message, to the console. It disables interrupts. Then it stops the processor, or restarts it with `Restart_On_Fault = true`. You can write [your own](#a-handler-of-the-application). | `last_chance`, `own_last_chance`, `own_handler`, `own_handler_light` |
| Processor fault | It writes one line to the console: the number, the program counter and the status registers. Then the processor stops or restarts. Before that, [your own handler](#a-handler-for-faults-of-the-processor) can run. An AVR has no faults; there this is about interrupts without a handler. | `overflow`, `overflow_main`, `faults`, `own_fault_handler*` |
| Stack of the main program | It has `Main_Stack_Size` bytes at the start of the memory. See [below](#overflow-of-the-main-stack) for what an overflow does. | `overflow_main` |
| Secondary stack | This is memory for results of unknown size, such as `String`. Each task has `Secondary_Stack_Size` bytes, and the size is fixed. If it is too small, the program gets `Storage_Error`. | `console` |
| Heap | It is all the memory that is left. If less than `Heap_Reserve` bytes are left, the program does not link. In `light` and `light_tasking`, `Unchecked_Deallocation` frees nothing. | `heap_light`; `heap` and `heap_error` (`embedded`) |
| Types of C | `Interfaces.C` has the types of the C compiler. RISC-V has no `long_double`. | `c_types` |
| Atomic objects | `System.Atomic_Operations` and `Atomic` work up to the size of a word. | `atomics`, `atomics_c` |

### Overflow of the main stack

A stack grows down, to lower addresses. An overflow means that the program uses memory below its stack:

- If the chip has no memory below the stack, an overflow goes outside the memory and does not change data.
- On the ESP32, the first 8 KB below the stack are variables of the ROM. An overflow into them is not noticed.
- With tasking, the stack of the interrupts is between the main stack and the start of the memory. A long overflow is detected. A short one disturbs an interrupt that comes at that time.
- With Armv8-M, the processor checks the limit of the stack.

## Exceptions and finalization

| | `light`, `light_tasking` | `embedded` | Test |
|---|---|---|---|
| Run-time checks | yes | yes | `console` |
| Handler in the same subprogram | yes | yes | `console` |
| Handler in a caller | no (`No_Exception_Propagation`): the last chance handler is called | yes | `exceptions` |
| Exception that leaves a task | last chance handler | The last chance handler writes the exception, then the program stops. Standard Ada would only end the task, but a Jorvik task must never end. Your own handler may do something else. | `unhandled`, `own_handler` |
| Controlled types | no (`No_Finalization`) | yes | `finalization` |
| Bounded and indefinite containers | no | yes | `containers` |
| Object that is larger than any address can express | `Storage_Error`, last chance handler | `Storage_Error`; with GCC only for arrays, not for records that contain an array | `allocation_size` |
| Pool of an access type with `Storage_Size` | — | yes, with the alignment of the type | `allocation` |

## A handler of the application

You can replace the last chance handler of the runtime. Write a procedure with the external name `__gnat_last_chance_handler`. The runtime calls it for every exception that nobody handles, in the main program or in a task.

In `embedded` it gets the exception:

```ada
procedure Handle (Except : Ada.Exceptions.Exception_Occurrence)
  with Export, Convention => C, No_Return,
       External_Name => "__gnat_last_chance_handler";
```

In `light` and `light_tasking` it gets two values. `Message` is the address of a text that ends with a zero: the message or the name of the source file. `Line` is the line, or 0:

```ada
procedure Handle (Message : System.Address; Line : Interfaces.C.int)
  with Export, Convention => C, No_Return,
       External_Name => "__gnat_last_chance_handler";
```

To add the handler to your program:

1. Put it into a package.
2. Name this package in a `with` clause of the main program.
3. If the package is in its own library project, name `runtime_build.gpr` in a `with` clause of that project. Otherwise the linker may see the runtime first and take the handler of the runtime.

The handler runs in the task that raised the exception, on the stack of this task and with its priority. `Ada.Task_Identification.Current_Task` tells you which task it is. Interrupts and the other tasks go on, so the handler can first bring outputs to a safe state.

The handler must not return. It ends in one of two ways:

- `System.Machine_Reset.Stop` stops the whole program, or restarts it with `Restart_On_Fault = true`. The handler of the runtime does the same.
- An endless loop with `delay until Ada.Real_Time.Time_Last` stops only this task. The other tasks go on, but the work of this task is no longer done.

[`tests/own_handler`](../tests/own_handler/) and [`tests/own_handler_light`](../tests/own_handler_light/) show both ways.

## A handler for faults of the processor

Some errors are not exceptions: a wrong address, an illegal instruction, or a stack overflow that the processor notices. For these processor faults, the handler above is not called. You can write a second handler for them, in every profile:

```ada
with Fault_Reports;

package Safe_State is

   procedure Handle (Report : Fault_Reports.Report)
     with Export, Convention => C,
          External_Name => "__gnat_fault_handler";

end Safe_State;
```

Name the package in a `with` clause of the main program. For a library project, the same rule holds as above.

The runtime writes its line to the console before it calls the handler. The report has the numbers of that line. The names are the same on every processor:

| Component | Cortex-M | RISC-V | Xtensa |
|---|---|---|---|
| `Number` | number of the exception: 3 is HardFault, which includes bus faults, 4 is memory protection, 6 is usage. On Armv6-M it is always 3 | `mcause` | number of the vector: 8 or 9 is a fault, 10 is a fault inside another one |
| `Status` | `CFSR`: the reason, also for a HardFault; 0 on Armv6-M | `mtval` | `EXCCAUSE` |
| `PC` | the instruction. After a write it can be a later one | the instruction | the instruction |
| `Caller` | `LR` | `ra` | `a0` |
| `Data_Address` | if the processor knows it; never on Armv6-M | of a wrong load or store | of a wrong load or store |

An address that is not known is `Null_Address`. With tasking, `Ada.Task_Identification.Current_Task` tells you which task had the fault. If an interrupt handler had the fault, it is the task that was interrupted.

### What the handler can do

Use the handler for one of these:

- switch outputs off
- keep the report in a variable in the section `.noinit`, which a restart does not clear
- send the report over a UART by polling (without interrupts)

When the handler returns, the runtime stops the program, or restarts it with `Restart_On_Fault = true`.

### Limits of the handler

The program is over when the handler begins:

- **Do not wait.** Interrupts are disabled, and no task goes on. So do not use `delay`, protected objects, or anything that waits for an interrupt. `Clock` goes on for a while, but do not rely on it.
- **Stack.** The handler runs on the stack of the main program, from the start of this stack. The reason is that the old stack may have caused the fault. `Main_Stack_Size` must be large enough for the handler. On AVR, the handler uses the stack below the interrupted program.
- **Variables may be wrong.** Use as few as possible. The handler can also run before the program is elaborated.
- **An exception must not leave the handler.** It would call the last chance handler, which must not wait here either. If the last chance handler uses `delay until` or an entry call to stop only one task, the console gets `the fault handler must not wait`, and the program stops.

If there is a fault in the handler, the program also stops or restarts. The console gets `fault in the fault handler`, and the handler is not called again. There is one exception, on Armv6-M (RP2040, SAMD21, Teensy LC). If the first fault was in an interrupt handler, a second fault locks up the processor. Then only a watchdog can restart it.

### Interrupts without a handler

In `light`, an interrupt without a handler counts as a fault too. The report then has these values:

- **Cortex-M**: `Number` is 16 or more for an interrupt of the chip, 15 for SysTick, 14 for PendSV, 11 for SVCall and 2 for NMI.
- **RISC-V**: the highest bit of `Number` is set.
- **Xtensa**: `Number` is the level, below 8. `Status` has one bit for each interrupt line that waits and is enabled.
- **AVR**: the report is empty. An AVR has no faults, so the handler is only for these interrupts.

With tasking, such an interrupt raises `Program_Error` in the kernel, and the last chance handler is called.

[`tests/own_fault_handler`](../tests/own_fault_handler/) and the tests next to it with longer names check this.

## Tasking: `light_tasking` and `embedded`

These profiles use `pragma Profile (Jorvik)`, a set of rules from the Ada standard that limits what tasks can do. They use it with the policies `FIFO_Within_Priorities` and `Ceiling_Locking`. Only one processor is used.

| Subject | What the runtime does | Test |
|---|---|---|
| Tasks | Tasks are at library level, static, and never end. Their priorities are in `System.Priority`. A task with a higher priority interrupts a lower one at once. | `tasking` |
| Stack of a task | It has `Default_Task_Stack_Size` bytes, or `Storage_Size`. An overflow is detected only on Armv8-M. On other processors it changes the memory below. | `overflow_task` |
| Protected objects | A call raises the priority to the ceiling (ceiling locking). If the priority of the caller is above the ceiling, this is an error and raises `Program_Error`. An object can have several entries. Barriers can use components, literals and comparisons (`Pure_Barriers`). Queues are in the order of arrival. | `jorvik`, `ceiling` |
| Timing events | The handler runs in the interrupt of the kernel timer. It does not run early, and not during a protected action of its object. An exception that leaves the handler has no effect in `embedded`; in `light_tasking` it ends the program. | `jorvik`, `event_ceiling`, `interrupt_raise` |
| Suspension objects | `Ada.Synchronous_Task_Control` | `tasking` |
| Time | `Ada.Real_Time.Clock` never goes back, and does not start again from 0 within centuries. `delay until` never ends early. It ends at most one tick late if no other task runs. A tick is 1 ms where the kernel uses SysTick, otherwise it is the tick of the timer. | `tasking`, `wake_up` |
| Interrupts | Use `Attach_Handler` on a protected procedure. `Interrupt_Priority` sets the priority in the interrupt controller. If the controller has several levels, a handler can interrupt another one. Armv6-M masks (holds back) all interrupts at once, so there it cannot. All handlers share `Interrupt_Stack_Size` bytes. Functions that return a `String` or similar use `Interrupt_Secondary_Stack_Size` bytes, which belong to the interrupts. | `tasking` (one handler, not interrupted by another) |
| Floating point | The registers of the FPU (floating-point unit) are kept over a task switch and in handlers. | `tasking` |
| Idle | The processor sleeps (`wfi`, `sleep`). | — |

In `light`, an interrupt handler is a procedure without parameters. Its name is one that the core knows: `__irq<number>_handler` on Cortex-M.

A setting that is not implemented does not compile. For example, a clock that the chip cannot make is a `Compile_Time_Error`, and so is a setting that the profile does not have. The entries `[[refused]]` in `families/` are such settings. CI checks that they do not compile.

## Not measured yet

`tests/timing` measures a task switch and a call of a protected procedure. The numbers are only true on a board, so this page has none yet. Two more values are not measured yet: the time from an interrupt to its handler, and the memory of an empty program.
