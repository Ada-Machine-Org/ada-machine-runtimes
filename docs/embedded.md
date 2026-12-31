# The embedded profile

This profile is for chips with enough memory. It has tasking as in `light_tasking`, and also:

- exceptions that you can handle in a caller
- controlled types
- a heap
- `Ada.Containers` and `Ada.Strings.Unbounded`

A small program needs about 32 KB of flash and 11 KB of RAM, plus the stacks.

## Exceptions

An exception costs nothing as long as it is not raised. A `raise` costs much: to find the handler, it goes back call by call and reads tables (unwinding). Use exceptions for errors, not for the normal flow of the program.

A `raise` also needs stack:

| Stack that one `raise` needs | Handler | Handler with `when E :` |
|---|---|---|
| Cortex-M | 1.5 KB | 2.0 KB |
| Xtensa | 1.8 KB | 2.2 KB |
| RISC-V, 32 bits | 4.4 KB | 4.8 KB |
| RISC-V, 64 bits | 6.1 KB | 6.8 KB |

Add this to the stack that the program uses at that point. A run-time check that fails is a `raise` too. The default values of `Main_Stack_Size` and `Default_Task_Stack_Size` leave room for it.

Each exception takes about 0.5 KB from the heap until its handler ends (more on 64-bit processors). If the heap has no free memory, the memory comes from a reserve. The reserve has `Exception_Reserve` places, by default 2. So you can always handle `Storage_Error`. If the reserve is used up too, the program stops with *no memory for an exception*.

### An exception that nobody handles

This is the same in the main program and in a task. First, the objects of the task are finalized. Then the last chance handler writes to the console (the text buffer). It stops the whole program, or restarts the chip with `Restart_On_Fault = true`. You can replace it with [your own handler](PROFILES.md#a-handler-of-the-application), which may let the other tasks go on.

```
unhandled exception: UNHANDLED_TASK.LOST
message: from the task
traceback: 0x80004c5 0x8000529 0x8001537
```

The traceback is the list of the calls that led to the exception. It needs the switch `-E` of the binder in your project file:

```ada
package Binder is
   for Default_Switches ("Ada") use ("-E");
end Binder;
```

These are return addresses, so they are behind the calls. Ask for an address just before each of them, here 2 less:

```bash
llvm-addr2line -fe program.elf 0x80004c3 0x8000527 0x8001535
```

`llvm-addr2line` is not a part of gnat-llvm. It comes with the LLVM package of your system. With GCC, use `arm-eabi-addr2line` or `riscv64-elf-addr2line`.

If a task must go on after an error, put a handler with `when others` around the body of its loop.

### Exceptions in interrupt handlers

Handlers of interrupts and timing events can also raise and handle exceptions. An exception that leaves such a handler has no effect, as the Ada standard demands. The default value of `Interrupt_Stack_Size` has room for one `raise` in the handlers. If handlers can interrupt each other, add up the stack that they need.

### Calls from C or assembler

An exception must not leave a subprogram that C or assembler has called. There is no caller that could handle it.

## Heap

The heap is all memory behind the variables, up to the end of the RAM. If less than `Heap_Reserve` bytes are left, the program does not link.

- **Blocks**: the heap is one list of blocks. `new` takes the first free block that is large enough. Free blocks that are next to each other are joined when `new` needs a larger one. The time of `new` grows with the number of blocks.
- **Tasks and interrupts**: tasks may share the heap. A protected procedure that handles an interrupt may use it too, but the time of `new` is not fixed. `new` and `Unchecked_Deallocation` mask (hold back) interrupts while they look for a block.
- **Errors**: `new` raises `Storage_Error` if there is no block that is large enough. Freeing a block twice raises `Program_Error`.

## Limits

- **Containers of a class-wide type** (`Indefinite_Vectors` of `Shape'Class`) do not compile, because the runtime does not have `System.Strings.Stream_Ops`. GNAT's own embedded runtimes have this limit too. Containers of access values compile.
- **`Ada.Containers.Bounded_Holders`**: a holder is passed by reference. If a record contains a holder, a representation clause for the record must respect the alignment of the holder. An element of an unconstrained type must not be larger than `Max_Size_In_Storage_Elements`. An instance that is compiled without checks (`-gnatp`) does not notice this error.
- **Pool of an access type (`Storage_Size`)**: plan extra memory if the objects have different sizes and the alignment of their type is larger than 8 (Cortex-M, Xtensa) or 16 (RISC-V). Each object can then need extra bytes, as many as its alignment.
- **`System.Pool_Local`** aligns objects to 8, or to 16 on 64-bit processors. It does not use a larger alignment of the type.
- **Processor cores**: the runtime uses only one.
- **Tasking** follows the Jorvik profile: no `abort`, no `select`, no tasks that are created at run time.
