# PolarFire SoC and FU540

The runtimes are `light_mpfs`, `light_tasking_mpfs` and `embedded_mpfs`. They run without an operating system, in machine mode, on one U54 hart. A hart is a RISC-V processor core. The other harts sleep, or other software uses them.

PolarFire SoC and the FU540 of SiFive have the same harts, the same interrupt controller (PLIC) and the same timer (CLINT). The kernel uses the timer of the hart. `Ada.Real_Time` counts microseconds.

These runtimes have not run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for boards

These settings are right for an Icicle Kit on which the HSS runs. HSS means Hart Software Services. It is the normal boot loader of this board.

```toml
[configuration.values]
light_tasking_mpfs.Hart = 1
light_tasking_mpfs.Memory = "lim"
light_tasking_mpfs.Memory_KB = 512
light_tasking_mpfs.Reference_Clock_Hz = 125_000_000
```

All values except `Memory_KB` are the defaults. Without `Memory_KB` the program takes 1920 KB, the size after a reset, and the start-up code clears memory that the cache uses.

On another board, look in its design for the reference clock of the MSS (the processor part of the chip). It must be a whole number of MHz.

For the HiFive Unleashed, set `Device = "fu540"` and `Memory = "lim"` or `"ddr"` (see the next section). A program for `ddr` needs a boot loader there too, and `Boot_Role = "secondary"`. Otherwise it resets the interrupt controller for all harts.

## Where the program is

| `Memory` | Code | Variables | Started by |
|---|---|---|---|
| `lim` | L2-LIM, 0x08000000 | L2-LIM | a debugger |
| `envm` | eNVM, 0x20220100, 128 KB less 256 bytes | L2-LIM | reset |
| `ddr` | DDR, 0x80000000 | DDR | a boot loader, normally the HSS |
| `envm_scratchpad`, `lim_scratchpad` | eNVM or LIM | scratchpad of the L2 cache, 0x0A000000 | a boot loader that has made a scratchpad |

The LIM and the scratchpad are parts of the L2 cache that work as normal memory. The eNVM is flash memory in the chip. The DDR is external memory.

Start with `lim`: it needs only a debugger.

**`Boot_Role`** says what the program may change:

- `"primary"`: the program owns the chip. It sets up the whole PLIC and starts the counter `mtime`.
- `"secondary"`: the program changes only what belongs to its hart.

DDR and scratchpad need `Boot_Role = "secondary"`. If a program uses the DDR before a boot loader has set it up, the hart hangs. After a reset there is no scratchpad. For PolarFire SoC, DDR or scratchpad with `"primary"` does not compile. For the FU540 it does compile, so set `"secondary"` there yourself. The FU540 has no eNVM, so `envm` and `envm_scratchpad` never compile for it.

**`mtime` needs the PLL of the chip**, which makes its fast clock. The runtime does not set up this PLL. So a program with tasks needs the HSS, or another boot loader that does the same. Without one, the program stops with `fault: mtime does not count`. This is also true for `envm`. `light` does not need `mtime`. On an Icicle Kit in boot mode 0, `mtime` did not count with any value in its divider. This was measured in July 2026 with another runtime. `mtime` counts after the HSS has run.

**The HSS changes the size of the LIM.** The L2 cache has 16 ways (parts) of 128 KB. After a reset, 15 of them are LIM: 1920 KB. The HSS of the Icicle Kit uses twelve ways as a cache. Four are left as LIM: 512 KB. So set `Memory_KB = 512`, also for the variables of an `envm` program.

`Memory_KB`, `Memory_Offset_KB` and `Code_Offset_KB` give a program only a part of a memory. Use them, for example, if each hart runs its own program.

## Loading

**With a debugger.** Use an OpenOCD that knows the board. SoftConsole of Microchip has one. Then, in GDB on the chosen hart:

```
load
set $pc = _start
continue
```

**Into the eNVM.** Write the ELF file with the boot mode programmer of Microchip, in boot mode 1 (non-secure, from eNVM). The first 256 bytes of the eNVM stay free for the boot header. All harts start at the same address. The runtime lets the other harts sleep.

**As a payload of the HSS.** `hss-payload-generator` puts the ELF file into a payload. The payload must start:

- in machine mode
- on the hart of the setting `Hart`
- at the entry point of the ELF file. This is not the start of the memory, because the stacks come first. `llvm-readelf -h` shows the address.

```yaml
hart-entry-points: {u54_1: '0x80002000'}
payloads:
  blinky.elf: {owner-hart: u54_1, priv-mode: PRV_M}
```

If the HSS uses the start of the DDR for something else, move the program with `Memory_Offset_KB`.

## Reading the console

`Ada.Text_IO` writes to a buffer in RAM, in the format of SEGGER RTT with 64-bit addresses. Only a recent version of OpenOCD can read this form:

```
rtt setup 0x08000000 0x1E0000 "SEGGER RTT"
rtt start
rtt server start 9090 0
```

With an older version, show the buffer in GDB: `x/s (char *) &__console_up_data`.

After a fault, the runtime writes one line. Then the program stops. With `Restart_On_Fault = true` the chip resets instead (only PolarFire SoC, `"primary"`).

```
fault 0000000000000007 pc 0000000008002228 value 0000000007ffffc0 ra 0000000008002256
```

The numbers are `mcause` (the cause), `mepc` (the address of the instruction), `mtval` (more about the fault) and the return address.

**Stack overflow.** The stacks are at the start of the memory. Without tasking, a main stack that overflows leaves the memory, and you see a fault like this one. With tasking, the stack of the interrupts is below the main stack. Then the overflow is only detected after it has also used up the stack of the interrupts.

## Interrupts

`Ada.Interrupts.Names` has the names of the interrupt sources of PolarFire SoC. They have the numbers 1 to 186, as in its manual. The FU540 has 53 other sources: use the numbers of its manual. The last ID is one more than the number of sources. It is the timer of the hart and belongs to the kernel. There are seven interrupt priorities. A handler must clear the request in its device.

## Limits

- `Interfaces.C` has no `long_double`. The C type has 128 bits, and GNAT for RISC-V has no such type. A program that uses the name does not compile.
- One program uses one hart. To use several harts, give each its own program with its own memory. Only one program may be `"primary"`.
- The runtime does not change clocks, L2 cache, PMP (memory protection) and DDR. So after a reset the clock is slow.
- The runtime does not change the watchdogs of the MSS. If a watchdog runs, a boot loader or your program must serve it.
- The LIM and the scratchpad have error correction. Memory there must be written before it is read. The start-up code does this, except for objects in the sections `.noinit*`.
- QEMU (`microchip-icicle-kit`, `sifive_u`) has no scratchpad, no reset register, no clock controller and no error correction. So the two scratchpad settings and `Restart_On_Fault = true` are only built. In QEMU `mtime` always counts, so the set-up of its divider has not been tested.
