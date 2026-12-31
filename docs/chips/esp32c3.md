# ESP32-C3

There are three runtimes: `light_esp32c3`, `light_tasking_esp32c3` and [`embedded_esp32c3`](../embedded.md). They do not use ESP-IDF, FreeRTOS or a second-stage boot loader: the boot ROM of the chip starts your program. There is no Wi-Fi and no Bluetooth, because these need the libraries of Espressif on ESP-IDF.

No board has run these runtimes yet, see [STATUS.md](../STATUS.md).

## Settings

| Setting | Meaning |
|---|---|
| `Memory = "ram"` | The default. The boot ROM loads the whole program to RAM, at most 299 KB including the stacks. This is simple and as fast as possible |
| `Memory = "flash"` | Code and constants stay in the flash, and the processor reads them through the cache. The start-up code and the variables are in RAM |
| `CPU_MHz` | 160 (default), 80 or 40. 40 is the frequency of the crystal: the runtime then does not change the PLL, the circuit that makes the faster clocks |
| `Flash_MB` | Size of the flash in MB, for `Memory = "flash"` |

These chips and boards have 4 MB of flash and need no change:

- chips with the flash in the package (ESP32-C3FH4)
- boards such as ESP32-C3-DevKitM-1, ESP32-C3-DevKitC-02, XIAO ESP32C3 and the "Super Mini"

If a board does not start, try `CPU_MHz = 40` first. No simulator can check the set-up of the PLL. The variable `__clock_status` shows the result: 1 means that the clock is as you set it, 2 means that the set-up failed.

## Loading

**1. Make the image** with [tools/esp_image.py](../../tools/esp_image.py):

```bash
tools/esp_image.py --chip esp32c3 blinky.elf blinky.bin
```

**2. Write it to the flash** with [esptool](https://github.com/espressif/esptool). The address is 0, where ESP-IDF has its boot loader:

```bash
esptool --chip esp32c3 write-flash 0x0 blinky.bin
```

If the board does not answer, hold BOOT (GPIO9 low) while it resets.

This replaces the boot loader of an earlier ESP-IDF or Arduino program. To get that program back, write all of it to the flash again.

With `Memory = "ram"` you can also try a program without writing it to the flash:

```bash
esptool --chip esp32c3 --no-stub load-ram blinky.bin
```

Do not use `esptool elf2image` with `Memory = "flash"`. It expects a boot loader that reads its segments. Here the program itself makes the flash visible to the processor, at the offset that `tools/esp_image.py` gives it.

## Reading the console

`Ada.Text_IO` writes the text to a buffer in RAM, in the format of SEGGER RTT. It does not use the UART or the USB device.

The chip has a built-in debug probe behind its USB pins (GPIO18 and GPIO19). If your board connects these pins, you need no other probe. With probe-rs:

```bash
probe-rs attach --chip esp32c3 blinky.elf
```

With the OpenOCD of Espressif, use `board/esp32c3-builtin.cfg` and these commands:

```
rtt setup 0x3fc80000 0x5e700 "SEGGER RTT"
rtt start
rtt server start 9090 0
```

At reset the boot ROM writes some text to the UART and to USB. This text does not come from the runtime.

After a processor fault the runtime writes one line and stops. With `Restart_On_Fault = true` it restarts the chip instead. The line looks like this:

```
fault 00000007 pc 403812c4 value 3fc7fffc ra 403812f2
```

The numbers are the registers `mcause`, `mepc` and `mtval`, and the return address.

## Interrupts

- **Names**: `Ada.Interrupts.Names` has the 62 interrupt sources of the chip. An ID is the number of the source in the manual of Espressif plus 1. The sources begin with 0, but the IDs of GNAT do not.
- **Kernel**: SYSTIMER target 0 belongs to the kernel.
- **Priorities**: there are 15 interrupt priorities. Handlers with the same priority share one interrupt line of the processor.
- **Handlers**: a handler must clear the request in its peripheral.

## Time

`Ada.Real_Time` uses the timer SYSTIMER at 16 MHz and does not depend on `CPU_MHz`. The counter has 52 bits, so the time is right for 8.9 years after a reset.

## Limits

- **`long_double`**: `Interfaces.C` does not have it. The C type has 128 bits, and GNAT for RISC-V has no such type. A program that uses the name does not compile.
- **Atomic operations**: the processor has no atomic instructions. The runtime has the functions `__sync_*` and `__atomic_*`, which block interrupts for a few instructions.
- **Watchdogs** (timers that reset the chip): the runtime switches them off. If you want one, your program must switch it on.
- **Voltage regulators** stay as the boot ROM left them. ESP-IDF adjusts them with values from the eFuses, the memory in the chip that can be written only once.
- **Writing to the flash** with `Memory = "flash"`: while your program erases or writes the flash, no code in the flash may run. This includes interrupt handlers.
- **Deep sleep, flash encryption and secure boot** are not supported.

## Simulation

You need the QEMU of Espressif from 2026-04-17 or later (esp-develop-9.2.2-20260417). Older versions lose interrupts that arrive while they are blocked. QEMU has no PLL, so `__clock_status` is 2 there. Set `RTS_QEMU` to the path of the program for `tools/rts.py`.
