# SAMD21, SAMD51 and SAME5x

The crates are `samd21_rts` and `samd51_rts`. The second one is for SAMD51 and SAME5x.

| Profile | Tasking | Exceptions |
|---|---|---|
| `light` | no | you can handle them only in the subprogram that raises them |
| `light_tasking` | Jorvik | the same |
| `embedded` | Jorvik | you can also handle them in a caller. It also has controlled types and a heap: see [embedded.md](../embedded.md) |

The SAMD21 has too little memory for `embedded`, so `samd21_rts` does not have this profile. Neither crate has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Setting | Meaning |
|---|---|
| `Device` | `samd21x15` to `samd21x18` (default), or `samd51x18`, `samd51x19` (default), `samd51x20`. The last two digits are those after the letter of the package: SAMD21G18A is `samd21x18`, SAME51J19A is `samd51x19` |
| `Crystal_32K` | `true` if the board has a crystal of 32.768 kHz. Without it, times can be some percent wrong |
| `SYSCLK_MHz` | Only SAMD51: clock of the processor, 12 to 120 (default). The SAMD21 runs at 48 MHz |
| `Flash_Offset_KB` | Space for a boot loader before the program. Use 8 for the SAMD21 and 16 for the SAMD51, with the UF2 boot loader or that of Arduino. Default: 0 |

| Board | Settings that differ from the defaults |
|---|---|
| Arduino Zero, Metro M0, Feather M0, XIAO SAMD21 | `Crystal_32K = true`, `Flash_Offset_KB = 8` |
| Trinket M0 | `Flash_Offset_KB = 8` |
| Metro M4, Feather M4, ItsyBitsy M4 | `Flash_Offset_KB = 16` |

With its crystal a SAMD21 runs at 48.005 MHz. The runtime uses this number to count time. `System.Clock_Status.Current` tells you how the clocks started. `Failed` means that the fast clock did not start: a SAMD21 runs at 8 MHz, a SAMD51 at 48 MHz, and all times are wrong.

## Writing it to the board

**With the UF2 boot loader:**

1. Make a `.hex` file:

   ```bash
   llvm-objcopy -O ihex blinky.elf blinky.hex
   ```

2. Make the UF2 file with `uf2conv.py` from Microsoft. This command is for the SAMD51. For the SAMD21, use `0x68ED2B88`:

   ```bash
   uf2conv.py -c -f 0x55114460 -o blinky.uf2 blinky.hex
   ```

3. Press reset twice quickly. A drive appears.
4. Copy the UF2 file to this drive.

**Arduino Zero**, with the debugger on the board:

```bash
openocd -f board/arduino_zero.cfg -c "program blinky.elf verify reset exit"
```

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. A debug probe shows the text, for example with `probe-rs attach`. To send it to a UART or to USB, read it from the package `Console_FIFO`.

## Limits

- The kernel uses SysTick and PendSV. A delay can end up to 1 ms late.
- SAMD21: an interrupt cannot interrupt another one, because the processor can only block all of them at once.
- SAMD51: each task and each interrupt handler has its own FPU registers.
- After an unhandled exception or a processor fault, the chip stops, and the message is in the console. With `Restart_On_Fault = true` the chip restarts instead.
