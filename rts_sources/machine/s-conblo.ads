--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Console_Block: the memory of the console. Declarations only, laid
--  out by the compiler and initialised with the other data, so that the
--  console works from the first elaborated unit on.
--
--  The layout is the control block of SEGGER RTT, which OpenOCD, probe-rs,
--  pyOCD and J-Link look for by its symbol and by its first bytes. "unsigned"
--  has the size of Integer: 16 bits on AVR, 32 elsewhere.
--
--  Only System.Console may use this package. When Console_Size is 0 nothing
--  refers to these objects, and the linker leaves them out.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.Console_Block
  with SPARK_Mode, Preelaborate
is
   Up_Size   : constant := Integer'Max (Rts_Config.Console_Size, 2);
   Down_Size : constant := Integer'Max (Rts_Config.Console_Input_Size, 2);

   --  Where System.Console finds the parts it works with

   Up_Write_Address   : constant System.Address;
   Up_Read_Address    : constant System.Address;
   Down_Write_Address : constant System.Address;
   Down_Read_Address  : constant System.Address;
   Lost_Address       : constant System.Address;
   Up_Data_Address    : constant System.Address;
   Down_Data_Address  : constant System.Address;

private
   pragma SPARK_Mode (Off);

   type Word is mod 2 ** Integer'Size;
   for Word'Size use Integer'Size;

   type Storage is array (Natural range <>) of aliased Character
     with Component_Size => Storage_Unit, Volatile_Components;

   Up_Data   : Storage (0 .. Up_Size - 1)
     with Export, Convention => C,
          External_Name => "__console_up_data";
   Down_Data : Storage (0 .. Down_Size - 1)
     with Export, Convention => C,
          External_Name => "__console_down_data";

   Name : constant String (1 .. 9) := "Terminal" & ASCII.NUL
     with Export, Convention => C, External_Name => "__console_name";

   type Ring is record
      Name   : System.Address;
      Data   : System.Address;
      Size   : Word;
      Write  : Word;
      Read   : Word;
      Flags  : Word;   --  0: the writer drops what does not fit
   end record with Convention => C;

   type Block is record
      Id       : String (1 .. 16);
      Max_Up   : Integer;
      Max_Down : Integer;
      Up       : Ring;
      Down     : Ring;
   end record with Convention => C;

   Control : Block :=
     (Id       => ('S', 'E', 'G', 'G', 'E', 'R', ' ', 'R', 'T', 'T',
                   ASCII.NUL, ASCII.NUL, ASCII.NUL, ASCII.NUL, ASCII.NUL,
                   ASCII.NUL),
      Max_Up   => 1,
      Max_Down => 1,
      Up       => (Name'Address, Up_Data'Address, Up_Size, 0, 0, 0),
      Down     => (Name'Address, Down_Data'Address, Down_Size, 0, 0, 0))
     with Volatile, Export, Convention => C, External_Name => "_SEGGER_RTT";

   Up_Write_Address   : constant System.Address := Control.Up.Write'Address;
   Up_Read_Address    : constant System.Address := Control.Up.Read'Address;
   Down_Write_Address : constant System.Address := Control.Down.Write'Address;
   Down_Read_Address  : constant System.Address := Control.Down.Read'Address;

   Lost : Word := 0
     with Volatile, Export, Convention => C,
          External_Name => "__console_dropped";

   Lost_Address      : constant System.Address := Lost'Address;
   Up_Data_Address   : constant System.Address := Up_Data'Address;
   Down_Data_Address : constant System.Address := Down_Data'Address;

end System.Console_Block;
