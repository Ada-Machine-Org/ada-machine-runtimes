# PolarFire SoC and FU540

`light_mpfs`, `light_tasking_mpfs` and `embedded_mpfs` run on one U54 hart in machine mode, without an operating system. The other harts sleep, or belong to somebody else. PolarFire SoC and SiFive's FU540 have the same harts, interrupt controller (PLIC) and timer (CLINT). The kernel uses the timer of the hart; `Ada.Real_Time` counts microseconds.

No board has run these runtimes yet, see [STATUS.md](../STATUS.md).

## Where the program is

| `Memory` | Code | Variables | Started by |
|---|---|---|---|
| `lim` | L2-LIM, 0x08000000 | L2-LIM | a debugger |
| `envm` | eNVM, 0x20220100, 128 KB less 256 bytes | L2-LIM | reset |
| `ddr` | DDR, 0x80000000 | DDR | a boot loader, normally the Hart Software Services (HSS) |
| `envm_scratchpad`, `lim_scratchpad` | eNVM or LIM | scratchpad of the L2 cache, 0x0A000000 | a boot loader that has made a scratchpad |

`lim` needs a debugger only and is the place to begin. DDR hangs the hart before it is trained and there is no scratchpad after reset, so these need `Boot_Role = "secondary"`. For PolarFire SoC other settings do not compile. For the FU540 they do: set it there yourself.

`Boot_Role = "primary"` means that the program owns the chip: it sets up the whole PLIC and lets `mtime` count. With `"secondary"` it touches only what belongs to its hart.

**`mtime` needs the PLL of the chip.** On an Icicle Kit in boot mode 0, `mtime` stood still whatever was written to its divider (measured in July 2026 with another runtime). It counts after the HSS has run. The runtime does not set up this PLL, so a program with tasks needs the HSS, or another boot loader that does the same; without one it stops with `fault: mtime does not count`. `light` does not need it. This holds for `envm` as well.

**The HSS changes the size of the LIM.** After a reset it has 1920 KB. The HSS of the Icicle Kit turns twelve ways of 128 KB into a cache and leaves 512 KB: set `Memory_KB = 512`, also for the variables of an `envm` program.

`Memory_KB`, `Memory_Offset_KB` and `Code_Offset_KB` give a program a part of a memory, for example if each hart runs its own.

## Settings for boards

```toml
[configuration.values]
light_tasking_mpfs.Hart = 1
light_tasking_mpfs.Memory = "lim"
light_tasking_mpfs.Memory_KB = 512
light_tasking_mpfs.Reference_Clock_Hz = 125_000_000
```

These are right for an Icicle Kit on which the HSS runs. All but `Memory_KB` are the defaults; without it the program takes the 1920 KB of a chip after a reset, and the start-up code then clears memory that the cache uses. On another board look up the reference clock of the MSS in its design. It has to be a whole number of MHz.

For the HiFive Unleashed: `Device = "fu540"`, `Memory = "lim"` or `"ddr"`. A program for `ddr` needs a boot loader there too, and `Boot_Role = "secondary"`: otherwise it resets the interrupt controller for all harts.

## Loading

**Debugger.** An OpenOCD that knows the board (Microchip's SoftConsole has one), then in GDB on the chosen hart:

```
load
set $pc = _start
continue
```

**eNVM.** Program the ELF file with Microchip's boot mode programmer, boot mode 1 (non-secure, from eNVM). The first 256 bytes of the eNVM stay free for the boot header. All harts start at the same address; the runtime lets the others sleep.

**HSS payload.** `hss-payload-generator` puts the ELF file into a payload. It has to start in machine mode, on the hart of the setting `Hart`, at the entry point of the ELF file, which is not the start of the memory: the stacks come first. `llvm-readelf -h` shows the address.

```yaml
hart-entry-points: {u54_1: '0x80002000'}
payloads:
  blinky.elf: {owner-hart: u54_1, priv-mode: PRV_M}
```

If the HSS uses the start of the DDR for something else, move the program with `Memory_Offset_KB`.

## Reading the console

`Ada.Text_IO` writes into RAM in the format of SEGGER RTT. This is the form with 64-bit addresses, which OpenOCD understands only since a recent version:

```
rtt setup 0x08000000 0x1E0000 "SEGGER RTT"
rtt start
rtt server start 9090 0
```

Without that, GDB shows the buffer: `x/s (char *) &__console_up_data`.

A fault writes one line and stops, or resets the chip with `Restart_On_Fault = true` (PolarFire SoC, primary):

```
fault 0000000000000007 pc 0000000008002228 value 0000000007ffffc0 ra 0000000008002256
```

The numbers are `mcause`, `mepc`, `mtval` and the return address. The stacks are at the start of the memory, so without tasking an overflow of the main stack leaves the memory and ends like this. With tasking the stack of the interrupts lies below it: an overflow is only detected after that is used up as well.

## Interrupts

`Ada.Interrupts.Names` has the 186 sources of PolarFire SoC with the numbers of its manual. The FU540 has 53 others: use the numbers of its manual. The last ID, one more than the number of sources, is the timer of the hart and belongs to the kernel. There are seven interrupt priorities. A handler has to clear the request in its device.

## Limits

- `Interfaces.C` has no `long_double`: the C type has 128 bits, and no type of GNAT-LLVM for RISC-V is like it. A program that uses the name does not compile.
- One hart. To use several, give each its own program with its own memory; only one may be `primary`.
- Clocks, L2 cache, PMP and DDR stay as they are. After reset that means a slow clock.
- The watchdogs of the MSS are not touched. A boot loader or the application has to serve those that run.
- The LIM and the scratchpad have error correction and must be written before they are read. The start-up code does that, except for objects in the sections `.noinit*`.
- QEMU (`microchip-icicle-kit`, `sifive_u`) has no scratchpad, no reset register, no clock controller and no error correction. The two scratchpad settings and `Restart_On_Fault = true` are only built. `mtime` always counts there, so the set-up of its divider has not been tested.
