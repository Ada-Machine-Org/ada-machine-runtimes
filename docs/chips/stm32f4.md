# STM32F401, F405, F407, F411 and F446

One crate for each profile serves all of them; the variable `Device` chooses the chip.

| Runtime | Tasking | Exceptions |
|---|---|---|
| `light_stm32f4` | no | handled only in the subprogram that raises them |
| `light_tasking_stm32f4` | Jorvik | as above |
| `embedded_stm32f4` | Jorvik | propagated, with controlled types and a heap: see [embedded.md](../embedded.md) |

None of them has run on a board yet: see [STATUS.md](../STATUS.md).

## Settings for a board

| Variable | Meaning |
|---|---|
| `Device` | `stm32f401`, `stm32f405`, `stm32f407` (default), `stm32f411`, `stm32f446` |
| `HSE_Hz` | The crystal, 4 to 26 MHz in whole MHz. Default 8 MHz; 0 = no crystal, use the oscillator in the chip |
| `HSE_Bypass` | `true` if the board supplies a clock signal instead of a crystal |
| `SYSCLK_MHz` | 0 = 84 (F401), 96 (F411), 168 (others): the fastest clock that also gives USB its 48 MHz. The limits are 84, 100, 168, and 180 for the F446 |
| `Flash_KB`, `RAM_KB` | 0 = the largest variant of the chip. Set them if yours is smaller |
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

```toml
[configuration.values]
embedded_stm32f4.Device = "stm32f411"
embedded_stm32f4.HSE_Hz = 25_000_000
```

If the crystal does not start, the chip runs at the same speed from its own oscillator, which is less exact. `System.Clock_Status` says so.

The F405 and F407 have 64 KB of core-coupled memory. DMA does not reach it, so nothing goes there by itself; place variables in it with the section `.ccm` (`Linker_Section => ".ccm"`). They are not initialized.

## Writing it to the board

```bash
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg -c "program blinky.elf verify reset exit"
```

```bash
probe-rs run --chip STM32F407VGTx blinky.elf
```

Nucleo and Discovery boards have the ST-LINK on them. A Black Pill needs one on its four pins at the edge, or its USB socket: hold BOOT0, press reset, and

```bash
llvm-objcopy -O binary blinky.elf blinky.bin
```

```bash
dfu-util -a 0 -s 0x08000000:leave -D blinky.bin
```

## Reading the console

`Ada.Text_IO` writes to a buffer in memory (SEGGER RTT), not to a UART. `probe-rs run` and `probe-rs attach` show it. With OpenOCD:

```bash
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg -c init -c 'rtt setup 0x20000000 0x20000 "SEGGER RTT"' -c "rtt start" -c "rtt server start 9090 0"
```

```bash
nc localhost 9090
```

To have the text on a UART or on USB, take it from the package `Console_FIFO`.

## Limits

- The kernel uses SysTick and PendSV. Interrupt priorities are those of `System.Interrupt_Priority`; tasks run below all interrupts.
- FPU registers belong to each task and to each interrupt handler.
- After an exception without handler or a processor fault the chip stops with the message in the console, or restarts with `Restart_On_Fault = true`.
