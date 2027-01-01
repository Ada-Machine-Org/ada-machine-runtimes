# ATmega and ATtiny

The crate is `avr_rts`, with the profiles `light` and `light_tasking`. The setting `Device` names the chip, for example `atmega328p`.

| Profile | Chips | Tasks |
|---|---|---|
| `light` | 203 ATmega and ATtiny. The smallest is the ATtiny4, with 512 bytes of flash and 32 bytes of RAM | no |
| `light_tasking` | the 40 ATmega with at least 4 KB of RAM and a 16-bit timer: ATmega64, 128, 640 to 649, 1280, 1281, 1284, 2560, 2561, 6450, 6490, 3208, 3209, 4808, 4809 and their variants, except the ATmega103, 64HVE and 64HVE2 | yes, with the rules of the Jorvik profile |

`light` has passed the tests on an Arduino Uno (ATmega328P). No other chip has run them yet: see [STATUS.md](../STATUS.md#on-boards).

There is no runtime for these chips:

- ATtiny11, 12, 15 and 28: they have no memory for a stack.
- ATxmega, and the newer AVR Dx and Ex.

## Settings for a board

`Device` has no default: every project has to set it.

| Board | Settings | Profiles |
|---|---|---|
| Arduino Uno, Nano, Pro Mini 16 MHz | `Device = "atmega328p"` | `light` |
| Arduino Leonardo, Micro, SparkFun Pro Micro | `Device = "atmega32u4"` | `light` |
| Arduino Mega 2560 | `Device = "atmega2560"` | `light`, `light_tasking` |
| Arduino Nano Every | `Device = "atmega4809"`; with `light_tasking` also `CPU_Hz = 16_000_000` | `light`, `light_tasking` |
| ATtiny85 boards | `Device = "attiny85"` | `light` |

If you change `Device`, make a clean build. The object files of the old chip do not fit the new one.

### Clock and fuses

Fuses are settings in the chip itself. You change them with a programmer (the device that writes to the chip), not from your program.

**`light_tasking`** has the setting `CPU_Hz`, the clock of the processor:

- On most chips the fuses choose the clock. Set `CPU_Hz` to the same value.
- On ATmega3208 to 4809 the kernel sets the clock divider itself. But the fuse `OSCCFG` still chooses between 16 and 20 MHz. The fuses of an Arduino choose 16 MHz, a new chip has 20 MHz. If `CPU_Hz` does not match the fuse, the program stops at the start with `Program_Error`.

**`light`** has no `CPU_Hz` and does not change the clock. These are the clocks of a new chip, until the fuses or your program change them:

- ATmega328P and ATtiny85: 1 MHz
- tinyAVR-0/1/2 (for example ATtiny1616) and megaAVR-0 (ATmega808 to 4809): one sixth of the frequency of the oscillator

**ATmega64, 64A, 128 and 128A** come from the factory with the fuse `M103C` programmed. The chip then works like the older ATmega103, which has a different memory. No program for these runtimes starts. Clear the fuse once:

```bash
avrdude -c usbasp -p m128 -U efuse:w:0xff:m
```

### Other settings

| Setting | Meaning |
|---|---|
| `Main_Stack_Size` | How much RAM must be left for the stack of the main program. 0 means a quarter of the RAM |
| `Heap_Reserve` | How much RAM must be left for `new` |
| `Console_Size` | Size of the buffer of `Ada.Text_IO`. -1 means a sixteenth of the RAM, at most 512 bytes. With less than 1 KB of RAM, -1 means no buffer |
| `Secondary_Stack_Size` | Memory for functions that return a `String` or a similar type |
| `Default_Task_Stack_Size`, `Interrupt_Stack_Size` | 256 bytes each |
| `Tick_Timer` | The timer of the kernel: the last 16-bit timer of the chip, or the one you name |
| `Tick_Prescaler` | Number of clock cycles for one step of `Ada.Real_Time`: 8, 64 or 256. A step must not be longer than 20 microseconds, so a chip at 1 MHz needs 8 |

## Writing it to the chip

**1. Make an Intel HEX file.** Some programs can load the ELF file directly, but they often leave out the section with the constants.

```bash
llvm-objcopy -O ihex blinky.elf blinky.hex
```

**2. Prepare the board**, if it is one of these:

- Leonardo, Micro: press reset just before you run the command.
- Nano Every: open and close the port with 1200 baud, for example with `stty -F /dev/ttyACM0 1200`. Only then does the board wait for its programmer.

**3. Write the file to the chip:**

| Board or programmer | Command |
|---|---|
| Uno, new Nano | `avrdude -c arduino -p m328p -P /dev/ttyACM0 -b 115200 -U flash:w:blinky.hex:i` |
| Nano with the old boot loader | the same with `-b 57600` |
| Mega 2560 | `avrdude -c wiring -p m2560 -P /dev/ttyACM0 -b 115200 -D -U flash:w:blinky.hex:i` |
| Leonardo, Micro | `avrdude -c avr109 -p m32u4 -P /dev/ttyACM0 -b 57600 -U flash:w:blinky.hex:i` |
| Nano Every | `avrdude -c jtag2updi -p m4809 -P /dev/ttyACM0 -b 115200 -U flash:w:blinky.hex:i` |
| ATtiny85 and others with an ISP programmer | `avrdude -c usbasp -p t85 -U flash:w:blinky.hex:i` |
| tinyAVR-0/1/2, megaAVR-0 with a serial adapter on the UPDI pin | `avrdude -c serialupdi -p t1616 -P /dev/ttyUSB0 -U flash:w:blinky.hex:i` |

A boot loader uses a part of the flash: 0.5 KB on the Uno, 2 KB on the old Nano, 4 KB on the Leonardo, 8 KB on the Mega. The linker does not know this. `avrdude` reports a program that is too large.

## Reading the console

`Ada.Text_IO` does not use a UART. It writes the text to a buffer in memory, the symbol `_SEGGER_RTT`. The usual programmers cannot read the memory of a running AVR, so your program must send the text itself. This example is for an ATmega328P with 16 MHz and sends at 9600 baud. The interrupt of the UART does the work, so your program never waits for the UART.

The package `Serial` has the handler of the interrupt. The UART calls it each time it can take the next character:

```ada
with AVR_Device;

package Serial is

   procedure Open;
   --  Switches the transmitter on, with 9600 baud at 16 MHz

   procedure Flush;
   --  Sends all text that waits in the buffer of Ada.Text_IO. Does not wait:
   --  the interrupt handler does the work.

private

   procedure Send_Next
     with Export, Convention => C,
          External_Name => AVR_Device.Vectors.USART_UDRE;
   pragma Machine_Attribute (Send_Next, "signal");
   --  The UART calls it when it can take the next character

end Serial;
```

```ada
with Console_FIFO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Serial is

   UCSR0B : Unsigned_8 with Volatile, Import, Address => To_Address (16#C1#);
   UBRR0  : Unsigned_16 with Volatile, Import, Address => To_Address (16#C4#);
   UDR0   : Unsigned_8 with Volatile, Import, Address => To_Address (16#C6#);

   Transmitter : constant := 16#08#;  --  TXEN0
   Interrupt   : constant := 16#20#;  --  UDRIE0

   procedure Open is
   begin
      UBRR0  := 103;
      UCSR0B := Transmitter;
   end Open;

   procedure Flush is
   begin
      UCSR0B := Transmitter + Interrupt;
   end Flush;

   procedure Send_Next is
      Data : Console_FIFO.Byte_Array (1 .. 1);
      Last : Integer;
   begin
      Console_FIFO.Read (Data, Last);
      if Last = 1 then
         UDR0 := Data (1);
      else
         --  The buffer is empty: no more interrupts until the next Flush
         UCSR0B := Transmitter;
      end if;
   end Send_Next;

end Serial;
```

In your program, call `Serial.Flush` after you have written some text:

```ada
with Ada.Text_IO;
with Serial;

procedure Hello is
begin
   Serial.Open;
   Ada.Text_IO.Put_Line ("hello");
   Serial.Flush;
   loop
      null;  --  Your program does its other work here
   end loop;
end Hello;
```

- **Other chips**: the addresses of the registers, their bits and the name of the interrupt are in the data sheet and in the package `AVR_Device`. On an ATmega2560 the name is `USART0_UDRE`.
- **Size of the buffer**: if you write faster than the UART sends, the buffer becomes full and text is lost. Then set a larger `Console_Size`.

If nobody handles an exception, the program stops and the message stays in the buffer. Without a buffer there is no message. With `Restart_On_Fault = true` the chip restarts instead.

**Do not use `Restart_On_Fault`** with the boot loader of an older Nano (57600 baud) or of an Arduino Mega 1280. The restart uses the watchdog, a timer that resets the chip. These boot loaders do not switch it off. It then resets the chip again and again, until you switch the power off. Optiboot, the boot loader of the Uno, does not have this problem.

You can also run a program, and see its text, without a chip:

```bash
tools/avr_sim.py --device atmega328p blinky.elf
```

This tool simulates the processor and the memory. For the chips with tasking it also simulates the 16-bit timers. simavr simulates more peripherals, but it needs the HEX file.

## What fits

| Program | Flash | RAM |
|---|---|---|
| A few 16-bit operations on an ATtiny4 | 0.3 KB | 7 bytes |
| `Put_Line`, and the interrupt that sends the text to the UART | 1.1 KB | 190 bytes, 128 of them for the text buffer |
| `tests/console` (text, exceptions, strings, `Float`) | 6.9 KB | 1030 bytes, 400 of them for the text buffer |
| A periodic task, a protected object with an entry, `Put_Line` | 12.9 KB | 2.3 KB with the default sizes |
| `tests/tasking` (five kinds of tests, several tasks) | 19 KB | 3.6 KB with small stacks |

The numbers for RAM do not include the stack of the main program.

**Constants need RAM on most chips.** Constants are, for example, strings and tables. Most AVR chips can read them from the flash only with a special instruction, which the compiler does not use. So the start-up code copies all constants to the RAM.

On these chips the constants stay in the flash, because the processor can read it like memory: tinyAVR-0/1/2, megaAVR-0, and ATtiny4, 5, 9, 10, 20, 40, 102 and 104. There `tests/console` needs 480 bytes less.

With tasking:

- A task needs 80 bytes and its stack. The tests use 80 to 120 bytes of stack for each task.
- Handlers in protected objects (`Attach_Handler`) need a table with 8 bytes for each interrupt vector of the chip. This is 450 bytes on an ATmega2560. A handler [without a protected object](#interrupts) needs no table.
- The first entry of a protected object adds about 250 bytes. More entries do not add them again.
- On chips with 4 KB, these values are enough for `tests/tasking`: `Default_Task_Stack_Size = 160`, `Interrupt_Stack_Size = 128`, `Secondary_Stack_Size = 64` and `Main_Stack_Size = 200`. Measure your own program: nothing detects a stack that grows too far.

## Interrupts

**With tasking**, use protected procedures with `Attach_Handler` and the names in `Ada.Interrupts.Names`. All interrupts have the same priority, `System.Interrupt_Priority'Last`. They do not interrupt each other.

**Without tasking**, export a procedure under the name of an interrupt vector. The package `AVR_Device` has the names:

```ada
procedure Tick
  with Export, Convention => C,
       External_Name => AVR_Device.Vectors.TIMER1_OVF;
pragma Machine_Attribute (Tick, "signal");
```

This also works with tasking and is much faster. But such a handler must not call a protected object or any other part of the kernel.

Interrupts are enabled when the main program starts.

On tinyAVR-0/1/2 and megaAVR-0 the handler must clear the flag of its interrupt. On most other chips the hardware clears it.

## What the runtime uses, and what it leaves

- **Watchdog**: off after the start. With `Restart_On_Fault` the watchdog restarts the chip. tinyAVR-0/1/2 and megaAVR-0 use the software reset instead.
- **Cause of the reset**: the start-up code saves it in the variable `__gnat_reset_flags`, one byte. Then it clears the register, because otherwise it could not switch the watchdog off. A boot loader, as on the Arduino boards, has already cleared the register, so there the variable is 0.
- **Timer**: with tasking, the kernel uses the timer `Tick_Timer`. The default is Timer5 on an ATmega2560 and TCA0 on an ATmega4809. You cannot use PWM on the pins of this timer.
- **Sleep**: with tasking, the processor goes into the idle mode when there is nothing to do. The peripherals continue to run.
- **USB** of the ATmega8U2 to 32U4: off after the start, because the boot loader of the Leonardo leaves it on.
- **Everything else** is as after a reset.

`Ada.Real_Time` is as exact as the clock of the chip. Without a crystal the error is 1 % or more.

## Limits

- **ATtiny4, 5, 9, 10, 20, 40, 102 and 104** have only 16 registers:
  - There is no `Float`, and no multiplication or division of 64 bits.
  - With gnat-llvm there is no multiplication of 32 bits either, and a multiplication of `Integer` with overflow check does not link. `mod` does not link either, because it has the same check. Switch the check off with `pragma Suppress (Overflow_Check)` or `-gnatp`. The cause is an error in LLVM 21.
  - The linker refuses variables of one byte in packages. Use 16 bits, or declare them in a procedure. The cause is also an error in LLVM 21.
- **`Long_Float` has 32 bits**, like `Float`. `Long_Long_Float` has 64 bits, but no elementary functions (such as `Sqrt` and `Sin`).
- **`Integer` has 16 bits**, and so do addresses.
- **Overflow check of a 64-bit multiplication** with gnat-llvm at `-O0`: LLVM 21 reports an overflow where there is none. Compile with `-Os`, `-O1` or `-O2`, or switch the check off.
- **More than 128 KB of flash**, with gnat-llvm: a pointer to a subprogram and a dispatching call can reach only the first 128 KB. If one goes beyond, the linker stops with an error. Direct calls work everywhere. With GCC, pointers and dispatching calls also work everywhere.
- **Atomic** variables can have 1, 2 or 4 bytes, with GCC only 1. For 4 bytes, and for atomic exchanges (read and write in one step), the runtime blocks interrupts for a few cycles.
- **Exceptions**: you can handle an exception only in the subprogram that raises it.
- The runtime does not use or change the **EEPROM, the boot loader section, the fuses and the extended memory**.

## How it is tested

[tools/avr_all.py](../../tools/avr_all.py) builds a test for every chip and runs it in our simulator, [tools/avr_sim.py](../../tools/avr_sim.py). For some chips the same tests also run in QEMU and simavr, which come from other projects. Only a real chip can show if the clock, the timer and the restart work as the manual says.

The register addresses, vectors, interrupt names and sizes come from the SVD files (descriptions of the registers) of [ada-machine-svd](https://github.com/Ada-Machine-Org/ada-machine-svd). These are made from the device files of Microchip, see [tools/gen_avr_devices.py](../../tools/gen_avr_devices.py).
