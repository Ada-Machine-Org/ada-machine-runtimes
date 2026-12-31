# SAMD21, SAMD51 and SAME5x

| Runtime | Tasking | Exceptions |
|---|---|---|
| `light_samd21`, `light_samd51` | no | handled only in the subprogram that raises them |
| `light_tasking_samd21`, `light_tasking_samd51` | Jorvik | as above |
| `embedded_samd51` | Jorvik | propagated, with controlled types and a heap: see [embedded.md](../embedded.md) |

The SAMD21 has too little memory for `embedded`. None of the runtimes has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Variable | Meaning |
|---|---|
| `Device` | `samd21x15` to `samd21x18` (default), or `samd51x18`, `samd51x19` (default), `samd51x20`. The digits after the letter of the package: SAMD21G18A is `samd21x18`, SAME51J19A is `samd51x19` |
| `Crystal_32K` | `true` if the board has a crystal of 32.768 kHz. Without it, times can be some percent wrong |
| `SYSCLK_MHz` | SAMD51 only: 12 to 120 (default). The SAMD21 runs at 48 MHz |
| `Flash_Offset_KB` | Space for a boot loader before the program: 8 for the SAMD21, 16 for the SAMD51, with UF2 or that of Arduino. Default 0 |

| Board | Settings that differ from the defaults |
|---|---|
| Arduino Zero, Metro M0, Feather M0, XIAO SAMD21 | `Crystal_32K = true`, `Flash_Offset_KB = 8` |
| Trinket M0 | `Flash_Offset_KB = 8` |
| Metro M4, Feather M4, ItsyBitsy M4 | `Flash_Offset_KB = 16` |

With its crystal a SAMD21 runs at 48.005 MHz, and the runtime counts with that number. `System.Clock_Status.Current` says how the clocks came up.

## Writing it to the board

With the UF2 boot loader: press reset twice, fast, and copy the file to the drive that appears. Microsoft's `uf2conv.py` makes it, here for the SAMD51; the family of the SAMD21 is `0x68ED2B88`.

```bash
llvm-objcopy -O ihex blinky.elf blinky.hex
```

```bash
uf2conv.py -c -f 0x55114460 -o blinky.uf2 blinky.hex
```

Arduino Zero, through the debugger on the board:

```bash
openocd -f board/arduino_zero.cfg -c "program blinky.elf verify reset exit"
```

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. A debug probe shows it, for example with `probe-rs attach`. To have the text on a UART or on USB, take it from the package `Console_FIFO`.

## Limits

- The kernel uses SysTick and PendSV. A delay can end up to 1 ms late.
- SAMD21: an interrupt does not interrupt another one, because the processor can only mask all of them at once.
- SAMD51: FPU registers belong to each task and to each interrupt handler.
- After an exception without handler or a processor fault the chip stops with the message in the console, or restarts with `Restart_On_Fault = true`.
