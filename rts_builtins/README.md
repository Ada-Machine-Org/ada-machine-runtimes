# rts_builtins

Routines that compiled code calls for what a processor cannot do itself: division, 64-bit arithmetic, floating point. They become part of `libgnat`.

- `compiler-rt/`: the files of LLVM 21.1.8, `compiler-rt/lib/builtins`, that the sets below use, unchanged.
- `avr/`: routines of libgcc and avr-libc, see its [README](avr/README.md).
- `sets.toml`: which files each processor takes.

Left out on purpose: the `*v*` routines that stop the program on overflow (GNAT raises `Constraint_Error` instead).
