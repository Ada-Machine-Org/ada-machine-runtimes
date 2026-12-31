# rts_unwind

The unwinder behind `raise` in the `embedded` runtimes: LLVM's libunwind 21.1.8, compiled into `libgnat`. It reads the tables that the compiler writes, EHABI on Arm and DWARF elsewhere, and calls GNAT's personality routine (`rts_sources/gnat/embedded_only/raise-gcc.c`).

- `libunwind/`: the files of `libunwind/` in LLVM that these targets need. Seven of them have an addition for Xtensa, which LLVM lacks; `provenance.csv` marks them as modified.
- `shims/`: the few declarations of the C library it asks for. The functions are Ada units of the runtime.
- `ld/`: the symbols that lead it to DWARF tables. The linker script of the chip has to place the sections `.eh_frame_hdr`, `.eh_frame` and `.gcc_except_table`.
- `sets.toml`: which files each kind of table takes, and their switches.

It is C++, but uses no C++ library, no `malloc`, no exceptions of its own and no static constructors. Nothing has to be registered at start: it finds the tables through symbols of the linker script, `__exidx_start` and `__exidx_end` on Arm, `__eh_frame_start`, `__eh_frame_end`, `__eh_frame_hdr_start` and `__eh_frame_hdr_end` elsewhere. Several tasks may raise at the same time, because it keeps no state between calls.

## Xtensa

LLVM's tables describe the call0 ABI of the ESP8266, and the unwinder uses them as for any other processor.

With register windows (ESP32, ESP32-S3) the tables do not say where the registers of a caller are. The processor knows: when it needs a window for something else, it stores a0 to a3 of a frame in the 16 bytes below the stack pointer of the function that this frame has called, and the rest in the frame itself. So `__unw_getcontext` makes it store the windows of all callers, by four nested calls that ask for 12 registers each. A step to the caller then reads four words. The tables are still needed for the handlers of each function.

To enter a handler, `jumpto` writes the two values for the landing pad to the place of a2 and a3 of that frame, takes the stack pointer of the function which that frame has called, and returns as that function would. The processor does not find the window and loads it from the stack. Interrupts may stay on, because the processor's own window handlers do all that must not be interrupted. The registers of the floating-point unit need no care: the compiler expects that every call destroys them.

Two things end the search for a handler: the return address 0 of the first frame of a task or program, and code without tables, which is assembler, for example the entry of interrupts.
