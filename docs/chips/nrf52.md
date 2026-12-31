# nRF52832, nRF52833 and nRF52840

One crate for each profile serves all of them; the variable `Device` chooses the chip.

| Runtime | Tasking | Exceptions |
|---|---|---|
| `light_nrf52` | no | handled only in the subprogram that raises them |
| `light_tasking_nrf52` | Jorvik | as above |
| `embedded_nrf52` | Jorvik | propagated, with controlled types and a heap: see [embedded.md](../embedded.md) |

None of them has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Variable | Meaning |
|---|---|
| `Device` | `nrf52832`, `nrf52833`, `nrf52840` (default) |
| `Low_Clock` | What delays are counted with: `crystal` (32.768 kHz, default), `synthesized` (from the 32 MHz crystal, which then always runs) or `rc` (the oscillator in the chip, up to 5 % wrong) |
| `HFXO` | `true` starts the 32 MHz crystal before the main program, for exact baud rates |
| `Reset_Pin` | `true` (default): P0.18, on the nRF52832 P0.21, is the reset input |
| `NFC_Pins_As_GPIO` | `true`: the antenna pins are ordinary pins |
| `Flash_KB`, `RAM_KB` | 0 = the largest variant of the chip. Set them if yours is smaller |
| `Flash_Offset_KB` | Space for a boot loader before the program |

`Reset_Pin` and `NFC_Pins_As_GPIO` are written to a part of the flash (UICR) once, and the chip then restarts. Only erasing the UICR takes them back, alone or with the whole chip. That also clears what else is stored there, such as the address of a boot loader and the protection of the debug port.

| Board | Settings that differ from the defaults |
|---|---|
| nRF52840 DK | none |
| BBC micro:bit v2 | `Device = "nrf52833"`, `Low_Clock = "synthesized"` |
| Adafruit Feather nRF52840 | `Flash_Offset_KB = 152`, or 156 with SoftDevice 7: `INFO_UF2.TXT` on the drive of the boot loader names the version |

If the 32.768 kHz crystal does not start, the runtime takes the other one. `System.NRF52_Low_Clock.Current` says what the clock runs from.

## Writing it to the board

```bash
probe-rs run --chip nRF52840_xxAA blinky.elf
```

The micro:bit and the DK take a `.hex` file that is copied to their drive:

```bash
llvm-objcopy -O ihex blinky.elf blinky.hex
```

The boot loader of Adafruit wants UF2. Press reset twice, fast, and copy the file to the drive that appears. Microsoft's `uf2conv.py` makes it:

```bash
uf2conv.py -c -f 0xADA52840 -o blinky.uf2 blinky.hex
```

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show it. To have the text on a UART or on USB, take it from the package `Console_FIFO`.

## Limits

- The kernel uses RTC2, its interrupt and PendSV; SysTick is free once the main program runs. The clock counts, and a delay ends, in steps of 31 µs. The timer runs while the processor sleeps.
- In the light runtime nobody starts the 32.768 kHz clock; `System.NRF52_Low_Clock.Start` does it. It measures its time limits with SysTick and leaves it switched off, so set up a SysTick of your own after that.
- Nordic's SoftDevice (Bluetooth) cannot be used with it: it takes interrupts, priorities and memory for itself.
- FPU registers belong to each task and to each interrupt handler.
- After an exception without handler or a processor fault the chip stops with the message in the console, or restarts with `Restart_On_Fault = true`.
