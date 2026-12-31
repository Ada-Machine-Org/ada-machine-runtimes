--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Parameters for AVR: what the kernel has to know about the chip

pragma Restrictions (No_Elaboration_Code);

with AVR_Device;
with Rts_Config;
with System.AVR_Timers;

package System.BB.Parameters is
   pragma Pure;

   package Cfg renames Rts_Config;

   Clock_Frequency : constant :=
     (if Cfg.CPU_Hz /= 0 then Cfg.CPU_Hz
      elsif AVR_Timers.Is_TCA then 20_000_000
      else 16_000_000);

   Ticks_Per_Second : constant := Clock_Frequency / Cfg.Tick_Prescaler;
   pragma Compile_Time_Error
     (Ticks_Per_Second < 50_000,
      "a step of Ada.Real_Time may last 20 microseconds at most: choose a "
      & "smaller Tick_Prescaler");

   pragma Compile_Time_Error
     (Cfg.Tick_Prescaler /= 8
      and then Cfg.Tick_Prescaler /= 64
      and then Cfg.Tick_Prescaler /= 256,
      "Tick_Prescaler has to be 8, 64 or 256");

   subtype Interrupt_Range is Integer range 1 .. AVR_Device.Last_Vector;
   --  The number of the vector; 0 is the reset

   Trap_Vectors : constant := 1;
   --  Not used: an AVR has no traps

   Context_Buffer_Capacity : constant := 1;
   --  The stack pointer

   Interrupt_Stack_Size : constant := Cfg.Interrupt_Stack_Size;
   --  Bytes for the one stack that all interrupts share

   Max_Number_Of_CPUs : constant := 1;

   Multiprocessor : constant Boolean := Max_Number_Of_CPUs /= 1;

end System.BB.Parameters;
