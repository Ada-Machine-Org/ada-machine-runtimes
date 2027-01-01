# ATmega and ATtiny

Two crates serve all chips; the variable `Device` names the chip, for example `atmega328p`.

| Runtime | Chips | Tasking |
|---|---|---|
| `light_avr` | 203 ATmega and ATtiny, from the ATtiny4 with 512 bytes of flash and 32 bytes of memory | no |
| `light_tasking_avr` | the 40 ATmega with at least 4 KB of memory and a 16-bit timer: ATmega64, 128, 640 to 649, 1280, 1281, 1284, 2560, 2561, 6450, 6490, 3208, 3209, 4808, 4809 and their variants, except the ATmega103, 64HVE and 64HVE2 | Jorvik |

`light_avr` has passed the tests on an Arduino Uno (ATmega328P). No other chip has run them yet: see [STATUS.md](../STATUS.md#on-boards). There is nothing for ATtiny11, 12, 15 and 28, which have no memory for a stack, nor for ATxmega and the newer AVR Dx and Ex.

A change of `Device` needs a clean build: the objects of the old chip do not fit the new one.

## Settings for a board

| Board | Settings |
|---|---|
| Arduino Uno, Nano, Pro Mini 16 MHz | `light_avr.Device = "atmega328p"` |
| Arduino Leonardo, Micro, SparkFun Pro Micro | `light_avr.Device = "atmega32u4"` |
| Arduino Mega 2560 | `light_tasking_avr.Device = "atmega2560"` |
| Arduino Nano Every | `light_tasking_avr.Device = "atmega4809"`, `CPU_Hz = 16_000_000` |
| ATtiny85 boards | `light_avr.Device = "attiny85"` |

`CPU_Hz` exists only with tasking. On most chips the fuses choose the clock, and the variable has to say the same. On ATmega3208 to 4809 the kernel sets the divider itself, but the fuse `OSCCFG` still chooses between 16 and 20 MHz. If it does not match, the program stops at the start with `Program_Error`. Arduino's fuses choose 16 MHz, a new chip has 20.

**ATmega64, 64A, 128 and 128A** leave the factory with the fuse `M103C` programmed. The chip then behaves like the older ATmega103, with other memory, and no program for these runtimes starts. Clear the fuse once: `avrdude -c usbasp -p m128 -U efuse:w:0xff:m`.

`light_avr` changes no clock: a new ATmega328P or ATtiny85 runs at 1 MHz, a new tinyAVR-0/1/2 or megaAVR-0 at a sixth of its oscillator, until the fuses or the program say otherwise.

The other variables:

| Variable | Meaning |
|---|---|
| `Main_Stack_Size` | What must be left for the stack of the main program. 0 is a quarter of the memory |
| `Heap_Reserve` | What must be left for `new` |
| `Console_Size` | Buffer of `Ada.Text_IO`. -1 is a sixteenth of the memory, at most 512 bytes, and none below 1 KB of memory |
| `Secondary_Stack_Size` | For functions that return a `String` and the like |
| `Default_Task_Stack_Size`, `Interrupt_Stack_Size` | 256 bytes each |
| `Tick_Timer` | The timer of the kernel: the last 16-bit one of the chip, or the one you name |
| `Tick_Prescaler` | 8, 64 or 256 clocks for one step of `Ada.Real_Time`. A step may not be longer than 20 microseconds, so a chip at 1 MHz needs 8 |

## What fits

| Program | Flash | Memory |
|---|---|---|
| A few 16-bit operations on an ATtiny4 | 0.3 KB | 7 bytes |
| `Put_Line` and a loop that sends the console to the UART | 1.8 KB | 190 bytes |
| `tests/console` (text, exceptions, strings, `Float`) | 6.9 KB | 1030 bytes, of which 400 console |
| A periodic task, a protected object with an entry, `Put_Line` | 12.9 KB | 2.3 KB with the default sizes |
| `tests/tasking` (five kinds of tests, several tasks) | 19 KB | 3.6 KB with small stacks |

Memory does not include the stack of the main program.

**Constants cost memory.** Most AVR read constants such as strings and tables from the flash only with a special instruction, which the compiler does not use. On these chips all constants are copied into the memory at the start. tinyAVR-0/1/2 and megaAVR-0 (ATmega808 to 4809) and ATtiny4 to 40, 102 and 104 see the flash as memory, and constants stay there. On these the test above needs 480 bytes less.

With tasking:

- A task costs 80 bytes and its stack. The tests use 80 to 120 bytes of stack for each task.
- Handlers in protected objects (`Attach_Handler`) cost a table of 8 bytes for each vector of the chip: 450 bytes on an ATmega2560. A raw handler, see below, costs nothing.
- An entry of a protected object costs about 250 bytes once.
- For chips with 4 KB, `Default_Task_Stack_Size = 160`, `Interrupt_Stack_Size = 128`, `Secondary_Stack_Size = 64` and `Main_Stack_Size = 200` are enough for `tests/tasking`. Measure your own program: nothing detects a stack that grows too far.

## Writing it to the chip

Make an Intel HEX file first. Programs that load the ELF file themselves often leave out the section with the constants.

```bash
llvm-objcopy -O ihex blinky.elf blinky.hex
```

| Board or programmer | Command |
|---|---|
| Uno, new Nano | `avrdude -c arduino -p m328p -P /dev/ttyACM0 -b 115200 -U flash:w:blinky.hex:i` |
| Nano with the old boot loader | the same with `-b 57600` |
| Mega 2560 | `avrdude -c wiring -p m2560 -P /dev/ttyACM0 -b 115200 -D -U flash:w:blinky.hex:i` |
| Leonardo, Micro | press reset, then `avrdude -c avr109 -p m32u4 -P /dev/ttyACM0 -b 57600 -U flash:w:blinky.hex:i` |
| Nano Every | `avrdude -c jtag2updi -p m4809 -P /dev/ttyACM0 -b 115200 -U flash:w:blinky.hex:i` |
| ATtiny85 and others with ISP | `avrdude -c usbasp -p t85 -U flash:w:blinky.hex:i` |
| tinyAVR-0/1/2, megaAVR-0 with a serial adapter on UPDI | `avrdude -c serialupdi -p t1616 -P /dev/ttyUSB0 -U flash:w:blinky.hex:i` |

The Nano Every waits for its programmer only after the port was opened and closed with 1200 baud, for example with `stty -F /dev/ttyACM0 1200`.

A boot loader takes a part of the flash: 0.5 KB on the Uno, 2 KB on the old Nano, 4 KB on the Leonardo, 8 KB on the Mega. The linker does not know that; `avrdude` reports a program that is too large.

## Reading the console

`Ada.Text_IO` writes to a buffer in memory, the symbol `_SEGGER_RTT`, not to a UART. The usual programmers cannot read the memory of a running AVR, so let the program send the text. For an ATmega328P with 16 MHz, at 9600 baud:

```ada
with Ada.Text_IO;
with Console_FIFO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

procedure Hello is
   UCSR0A : Unsigned_8 with Volatile, Import, Address => To_Address (16#C0#);
   UCSR0B : Unsigned_8 with Volatile, Import, Address => To_Address (16#C1#);
   UBRR0  : Unsigned_16 with Volatile, Import, Address => To_Address (16#C4#);
   UDR0   : Unsigned_8 with Volatile, Import, Address => To_Address (16#C6#);

   Data : Console_FIFO.Byte_Array (1 .. 8);
   Last : Integer;
begin
   UBRR0  := 103;     --  9600 baud
   UCSR0B := 16#08#;  --  Transmitter on
   Ada.Text_IO.Put_Line ("hello");
   loop
      Console_FIFO.Read (Data, Last);
      for I in Data'First .. Last loop
         while (UCSR0A and 16#20#) = 0 loop
            null;
         end loop;
         UDR0 := Data (I);
      end loop;
   end loop;
end Hello;
```

After an unhandled exception the program stops, and the message stays in the buffer. Without a console there is no message. With `Restart_On_Fault = true` the chip restarts.

Do not use `Restart_On_Fault` with the boot loader of an older Nano (57600 baud) or of an Arduino Mega 1280. They do not switch the watchdog off, which then resets the chip again and again, until the power is switched off. Optiboot, the boot loader of the Uno, is fine.

The console, and all else, also works without a chip:

```bash
tools/avr_sim.py --device atmega328p blinky.elf
```

It simulates the processor, the memory and, for the chips with tasking, the 16-bit timers. simavr has more peripherals but needs the HEX file.

## Interrupts

With tasking, use protected procedures with `Attach_Handler` and the names in `Ada.Interrupts.Names`. All interrupts have the same priority, `System.Interrupt_Priority'Last`, and do not interrupt each other.

Without tasking, export a procedure under the name of a vector. `AVR_Device` has the names:

```ada
procedure Tick
  with Export, Convention => C,
       External_Name => AVR_Device.Vectors.TIMER1_OVF;
pragma Machine_Attribute (Tick, "signal");
```

This works with tasking too and is much faster, but such a handler may not call a protected object or anything else of the kernel. Interrupts are enabled when the main program starts.

On tinyAVR-0/1/2 and megaAVR-0 the handler has to clear the flag of its interrupt; on most others the chip does.

## What the runtime uses, and what it leaves

- **Watchdog**: off after the start. With `Restart_On_Fault` it does the restart; on tinyAVR-0/1/2 and megaAVR-0 the software reset does.
- **Cause of the reset**: the variable `__gnat_reset_flags`, a byte. The start clears the register, because the watchdog could not be switched off otherwise. A boot loader, as on the Arduino boards, has cleared it before, so there the variable is 0.
- **Timer**: a runtime with tasking owns the timer `Tick_Timer`, by default Timer5 on an ATmega2560, TCA0 on an ATmega4809. PWM on its pins is not possible.
- **Sleep**: without anything to do, a runtime with tasking puts the processor into the idle mode. Peripherals run on.
- **USB** of the ATmega8U2 to 32U4: off after the start, because the boot loader of the Leonardo leaves it on.
- **All else** is as after a reset.

`Ada.Real_Time` is as exact as the clock of the chip: 1 % or worse without a crystal.

## Limits

- **ATtiny4, 5, 9, 10, 20, 40, 102 and 104** have only 16 registers. There is no `Float`, no multiplication of 32 bits, and no multiplication or division of 64 bits. A multiplication of `Integer` with overflow check, and `mod`, do not link; switch the check off with `pragma Suppress (Overflow_Check)` or `-gnatp`. The linker refuses variables of one byte in packages; use 16 bits or put them into a procedure. Errors in LLVM 21 are the cause of the last two.
- **`Long_Float` has 32 bits**, like `Float`. `Long_Long_Float` has 64, without elementary functions.
- **`Integer` has 16 bits.** So do addresses.
- **Overflow check of 64-bit multiplication** at `-O0`: LLVM 21 reports an overflow where there is none. Compile with `-Os`, `-O1` or `-O2`, or switch the check off.
- **More than 128 KB of flash**: a pointer to a subprogram, and a dispatching call, must not go beyond the first 128 KB. The linker stops with an error if one does. Direct calls work everywhere.
- **Atomic** variables may have 1, 2 or 4 bytes. For 4, and for exchanges, the runtime blocks interrupts for a few cycles.
- **Exceptions** are handled only in the subprogram that raises them.
- **EEPROM, boot loader section, fuses, extended memory** are not touched.

## How it is tested

[tools/avr_all.py](../../tools/avr_all.py) builds and runs a test for every chip, in [tools/avr_sim.py](../../tools/avr_sim.py). For some chips the same tests run in QEMU and simavr, which others wrote. Only a chip can show whether the clock, the timer and the restart behave as the manual says.

The register addresses, vectors, interrupt names and sizes come from the SVDs of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd), which are made from the device files of Microchip ([tools/gen_avr_devices.py](../../tools/gen_avr_devices.py)).
