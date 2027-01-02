# rts_llvm_builtins

A processor cannot do every operation itself: for example division, 64-bit arithmetic or floating point. For these, compiled code calls the routines in this crate. With GNAT-LLVM they become part of `libgnat`, because GNAT-LLVM has no library for them. GNAT with GCC uses the routines of its libgcc, except for the ESP32: the libgcc of that compiler is for a big-endian processor, so the routines of this crate become part of `libgnat` there too.

- `compiler-rt/`: files of LLVM 21.1.8 (`compiler-rt/lib/builtins`), unchanged. Only the files that the sets below use are here.
- `compiler-rt-patched/addsf3.S`: the version for Thumb-1 (Armv6-M processors) from the main branch of LLVM. The version in 21.1.8 gives wrong results for some operands.
- `avr/`: routines of libgcc and avr-libc, see its [README](avr/README.md).
- `sets.toml`: which files each processor uses.

Two groups are left out on purpose:

- the `*v*` routines, which stop the program on overflow. GNAT raises `Constraint_Error` instead.
- the `__sync_*` routines for Arm, which need Linux.
