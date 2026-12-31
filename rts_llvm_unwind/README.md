# rts_llvm_unwind

This crate has the unwinder for `raise` in the `embedded` runtimes with GNAT-LLVM: the code that finds the handler of an exception in a caller. It is libunwind 21.1.8 of LLVM, compiled into `libgnat`. GNAT with GCC uses the unwinder of libgcc; `rts_sources/gcc_dwarf` has what that one needs on RISC-V.

The unwinder reads the tables that the compiler writes. Their format is EHABI on Arm and DWARF on other processors. For each caller, it calls the personality routine of GNAT (`rts_sources/gnat/embedded_only/raise-gcc.c`), which looks for a handler there.

- `libunwind/`: the files of `libunwind/` in LLVM that these processors need. Seven of them have an addition for Xtensa, which LLVM does not have. `provenance.csv` marks them as modified.
- `gnat/unwind-pe.h`: how the personality routine of GNAT reads the tables with clang.
- `sets.toml`: which files each kind of table needs, and their switches.

Outside of this crate:

- `rts_sources/c_shims`: the few declarations of the C library that the unwinder needs. The functions are Ada units of the runtime.
- `rts_sources/ld`: the symbols that lead the unwinder to DWARF tables. The linker script of the chip has to place the sections `.eh_frame_hdr`, `.eh_frame` and `.gcc_except_table`.

The unwinder is written in C++, but it uses no C++ library, no `malloc`, no exceptions of its own and no static constructors. Nothing has to be registered at start. The unwinder finds the tables through symbols of the linker script: `__exidx_start` and `__exidx_end` on Arm, `__eh_frame_start`, `__eh_frame_end`, `__eh_frame_hdr_start` and `__eh_frame_hdr_end` on other processors. It keeps no state between calls, so several tasks may raise an exception at the same time.

## Xtensa

**ESP8266.** The tables of LLVM describe its call0 ABI, the calling convention without register windows. The unwinder uses them as on any other processor.

**ESP32 and ESP32-S3.** These processors have register windows: each subprogram sees its own part of a larger set of registers. The tables do not say where the registers of a caller are, but the processor knows. When it needs a window for something else, it stores the registers on the stack. The frame of a call is its part of the stack. The processor stores a0 to a3 of a frame in the 16 bytes below the stack pointer of the function that this frame has called. It stores the rest in the frame itself.

To find a handler:

1. `__unw_getcontext` makes the processor store the windows of all callers, with four nested calls that ask for 12 registers each.
2. For each step to a caller, the unwinder reads four words. It still needs the tables for the handlers of each function.

To enter a handler, `jumpto` does this:

1. It writes the two values for the landing pad, the start of the handler code, to the place of a2 and a3 of that frame.
2. It takes the stack pointer of the function that this frame has called.
3. It returns as that function would. The processor does not find the window and loads it from the stack.

Interrupts may stay on, because the window handlers of the processor do everything that must not be interrupted. The registers of the floating-point unit need no care, because the compiler expects that every call destroys them.

Two things end the search for a handler:

- the return address 0 of the first frame of a task or program
- code without tables, that is, assembler code, for example the entry of interrupts.
