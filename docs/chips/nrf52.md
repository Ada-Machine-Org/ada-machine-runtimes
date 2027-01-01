# nRF52832, nRF52833 and nRF52840

There is one crate for each profile. It works for all three chips. Choose the chip with the setting `Device`.

| Runtime | Tasking | Exceptions |
|---|---|---|
| `light_nrf52` | no | you can handle them only in the subprogram that raises them |
| `light_tasking_nrf52` | Jorvik | the same |
| `embedded_nrf52` | Jorvik | you can also handle them in a caller. It also has controlled types and a heap: see [embedded.md](../embedded.md) |

None of them has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Setting | Meaning |
|---|---|
| `Device` | `nrf52832`, `nrf52833`, `nrf52840` (default) |
| `Low_Clock` | The clock that counts delays. `crystal` (default): the 32.768 kHz crystal. `synthesized`: made from the 32 MHz crystal, which then always runs. `rc`: the oscillator in the chip, up to 5 % wrong |
| `HFXO` | `true`: the 32 MHz crystal starts before the main program, for exact baud rates |
| `Reset_Pin` | `true` (default): P0.18 is the reset input. On the nRF52832 it is P0.21 |
| `NFC_Pins_As_GPIO` | `true`: the antenna pins are normal pins |
| `Flash_KB`, `RAM_KB` | 0 means the largest variant of the chip. Set them if your chip has less |
| `Flash_Offset_KB` | Space for a boot loader before the program |

| Board | Settings that differ from the defaults |
|---|---|
| nRF52840 DK | none |
| BBC micro:bit v2 | `Device = "nrf52833"`, `Low_Clock = "synthesized"` |
| Adafruit Feather nRF52840 | `Flash_Offset_KB = 152`, or 156 with SoftDevice 7. The file `INFO_UF2.TXT` on the drive of the boot loader names the version |

**`Reset_Pin` and `NFC_Pins_As_GPIO` stay in the chip.** The runtime writes them once to a special part of the flash, the UICR. Then the chip restarts. To undo them, you must erase the UICR, alone or with the whole chip. This also erases other data in the UICR, such as the address of a boot loader and the protection of the debug port.

If the 32.768 kHz crystal does not start, the runtime uses the 32 MHz crystal. If that one does not start either, it uses the oscillator in the chip, which can be 5 % wrong. `System.NRF52_Low_Clock.Current` tells you which source the clock uses.

## Writing it to the board

**With a debug probe:**

```bash
probe-rs run --chip nRF52840_xxAA blinky.elf
```

**micro:bit and DK:** make a `.hex` file and copy it to the drive of the board:

```bash
llvm-objcopy -O ihex blinky.elf blinky.hex
```

**Boot loader of Adafruit:** it needs a UF2 file.

1. Make the `.hex` file as above.
2. Make the UF2 file with `uf2conv.py` from Microsoft:

   ```bash
   uf2conv.py -c -f 0xADA52840 -o blinky.uf2 blinky.hex
   ```

3. Press reset twice quickly. A drive appears.
4. Copy the UF2 file to this drive.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show the text. To send it to a UART or to USB, read it from the package `Console_FIFO`.

## Limits

- The kernel uses RTC2, its interrupt and PendSV. SysTick is free after the main program has started.
- The clock counts in steps of 31 µs. A delay can end only at one of these steps. The timer also runs while the processor sleeps.
- The `light` runtime does not start the 32.768 kHz clock. Call `System.NRF52_Low_Clock.Start` if you need it. This procedure uses SysTick to measure time limits, and then switches SysTick off. So set up your own SysTick after this call.
- You cannot use the SoftDevice of Nordic (Bluetooth) with these runtimes. It needs interrupts, priorities and memory for itself.
- Each task and each interrupt handler has its own FPU registers.
- After an unhandled exception or a processor fault, the chip stops, and the message is in the console. With `Restart_On_Fault = true` the chip restarts instead.
