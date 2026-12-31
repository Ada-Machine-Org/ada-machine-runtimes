# STM32F401, F405, F407, F411 and F446

There is one crate for each profile. It works for all of these chips. Choose the chip with the setting `Device`.

| Runtime | Tasking | Exceptions |
|---|---|---|
| `light_stm32f4` | no | you can handle them only in the subprogram that raises them |
| `light_tasking_stm32f4` | Jorvik | the same |
| `embedded_stm32f4` | Jorvik | you can also handle them in a caller. It also has controlled types and a heap: see [embedded.md](../embedded.md) |

None of them has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Setting | Meaning |
|---|---|
| `Device` | `stm32f401`, `stm32f405`, `stm32f407` (default), `stm32f411`, `stm32f446` |
| `HSE_Hz` | Frequency of the crystal: 4 to 26 MHz, in whole MHz. Default: 8 MHz. 0 means no crystal: the chip uses its own oscillator |
| `HSE_Bypass` | `true` if the board supplies a clock signal instead of a crystal |
| `SYSCLK_MHz` | Clock of the processor. 0 means 84 (F401), 96 (F411) or 168 (others). This is the fastest clock that also gives USB its 48 MHz. The limits are 84 (F401), 100 (F411), 168 (F405, F407) and 180 (F446) |
| `Flash_KB`, `RAM_KB` | 0 means the largest variant of the chip. Set them if your chip has less |
| `Flash_Offset_KB` | Space for a boot loader before the program |

| Board | Settings that differ from the defaults |
|---|---|
| STM32F4DISCOVERY (F407VG) | none |
| Nucleo-F401RE | `Device = "stm32f401"`, `HSE_Bypass = true` |
| Nucleo-F411RE | `Device = "stm32f411"`, `HSE_Bypass = true` |
| Nucleo-F446RE | `Device = "stm32f446"`, `HSE_Bypass = true` |
| 32F411EDISCOVERY | `Device = "stm32f411"` |
| Black Pill F411CE | `Device = "stm32f411"`, `HSE_Hz = 25_000_000` |
| Black Pill F401CC | `Device = "stm32f401"`, `HSE_Hz = 25_000_000`, `Flash_KB = 256`, `RAM_KB = 64` |
| Black Pill F401CE | `Device = "stm32f401"`, `HSE_Hz = 25_000_000` |
| Adafruit Feather STM32F405 | `Device = "stm32f405"`, `HSE_Hz = 12_000_000` |

For example, for a Black Pill F411CE:

```toml
[configuration.values]
embedded_stm32f4.Device = "stm32f411"
embedded_stm32f4.HSE_Hz = 25_000_000
```

If the crystal does not start, the chip uses its own oscillator. The speed is the same, but less exact. `System.Clock_Status` tells you if this happened. Its value `Failed` means that the PLL did not start: the chip runs at 16 MHz, and all times are wrong.

The F405 and F407 have 64 KB of core-coupled memory. DMA cannot reach it, so the runtime puts nothing there. To put a variable there, use the section `.ccm` (`Linker_Section => ".ccm"`). Variables in this section are not initialized.

## Writing it to the board

**With an ST-LINK.** Nucleo and Discovery boards have one on the board. For a Black Pill, connect one to the four pins at the edge. Then use OpenOCD or probe-rs:

```bash
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg -c "program blinky.elf verify reset exit"
```

```bash
probe-rs run --chip STM32F407VGTx blinky.elf
```

**Black Pill over USB**, without an ST-LINK:

1. Connect the USB socket of the board. Hold BOOT0 and press reset.
2. Make a binary file:

   ```bash
   llvm-objcopy -O binary blinky.elf blinky.bin
   ```

3. Write it to the board:

   ```bash
   dfu-util -a 0 -s 0x08000000:leave -D blinky.bin
   ```

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show the text. With OpenOCD, use two terminals:

```bash
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg -c init -c 'rtt setup 0x20000000 0x20000 "SEGGER RTT"' -c "rtt start" -c "rtt server start 9090 0"
```

```bash
nc localhost 9090
```

To send the text to a UART or to USB, read it from the package `Console_FIFO`.

## Limits

- The kernel uses SysTick and PendSV. Interrupt priorities are those of `System.Interrupt_Priority`. All interrupts have a higher priority than all tasks.
- Each task and each interrupt handler has its own FPU registers.
- After an unhandled exception or a processor fault, the chip stops, and the message is in the console. With `Restart_On_Fault = true` the chip restarts instead.
