--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Clock set-up of the ESP8266 with its usual crystal of 26 MHz. The boot
--  loader in the ROM leaves the PLL at 52 MHz, because it expects 40 MHz.
--
--  Espressif documents only the bit that doubles the clock: DPORT_CTL_REG in
--  components/esp8266/include/esp8266/eagle_soc.h of ESP8266_RTOS_SDK, commit
--  858c7c2. The two values for the PLL are those of src/system/init_cpu.c in
--  teatime-os and of src/arch/lx106/boot.rs in ferrOS. No status bit is known,
--  so the unit waits instead.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Esp_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (DPORT_CTL, PLL_Bus))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   DPORT_CTL : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#3FF0_0014#);
   PLL_Bus   : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#6000_0D10#);
   --  One of the registers through which the ROM reaches the PLL. It stands
   --  here for all of them.

   Double_Clock : constant := 2 ** 0;

   BBPLL      : constant := 103;
   BBPLL_Host : constant := 4;

   procedure ROM_Write (Block, Host, Register, Value : Unsigned_32)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg",
          Global => (In_Out => PLL_Bus), Always_Terminates;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      System.Clock_Status.Current := Result;
   end Initialize;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T : Reg;
   begin
      ROM_Write (BBPLL, BBPLL_Host, 1, 16#88#);
      ROM_Write (BBPLL, BBPLL_Host, 2, 16#91#);

      T := DPORT_CTL;
      DPORT_CTL := (T and not Double_Clock)
        or (if CPU_MHz = 160 then Double_Clock else 0);

      --  About 100 us until the PLL is steady

      for Turn in 1 .. 2_000 loop
         T := DPORT_CTL;
      end loop;

      pragma Unreferenced (T);
      Result := PLL;
   end Setup;

end System.Esp_Clocks;
