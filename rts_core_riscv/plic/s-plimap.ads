--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.PLIC_Map: which register and which bit of a RISC-V PLIC belongs to
--  a source and an Ada priority. No access to hardware.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.PLIC_Map with SPARK_Mode is
   pragma Pure;

   use type Interfaces.Unsigned_32;

   Max_Level : constant := 7;
   --  Three priority bits. Level 0 means "never".

   subtype Source is Natural range 0 .. 1023;
   subtype Level is Interfaces.Unsigned_32 range 0 .. Max_Level;

   function Enable_Word (S : Source) return Natural is (S / 32)
     with Post => Enable_Word'Result <= 31;
   --  Which of the 32 enable registers of a context

   function Enable_Mask (S : Source) return Interfaces.Unsigned_32 is
     (Interfaces.Shift_Left (1, S mod 32));

   function To_Level (Priority, First : Integer) return Level is
     (if Priority < First then 0
      elsif Priority >= First + (Max_Level - 1) then Max_Level
      else Level (Priority - First + 1))
     with Pre  => First in 0 .. 1000 and then Priority >= -1000,
          Post => (if Priority in First .. First + (Max_Level - 1) then
                     To_Priority (To_Level'Result, First) = Priority);
   --  The level of an interrupt with an Ada priority, and at the same time the
   --  threshold that holds back everything up to it. First is
   --  Interrupt_Priority'First.

   function To_Priority (L : Level; First : Integer) return Integer is
     (First - 1 + Integer (L))
     with Pre => First in 0 .. 1000;

end System.PLIC_Map;
