--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps is that of runtime_init_clocks in the pico-sdk, and
--  every wait is bounded. Whatever a boot loader or a debugger left behind, the
--  clocks go back to the ring oscillator first.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.RP2_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (RESET_Set, RESET_Clear, RESET_Done,
                           CLK_Ref_Ctrl, CLK_Ref_Div, CLK_Ref_Selected,
                           CLK_Sys_Ctrl, CLK_Sys_Div, CLK_Sys_Selected,
                           CLK_Resus,
                           XOSC_Ctrl, XOSC_Status, XOSC_Startup_Reg,
                           Sys_CS, Sys_PWR, Sys_FBDIV, Sys_PRIM,
                           USB_CS, USB_PWR, USB_FBDIV, USB_PRIM,
                           Timer_Debug_Pause,
                           SYST_CSR, SYST_RVR, SYST_CVR))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   Set_Alias   : constant := 16#2000#;
   Clear_Alias : constant := 16#3000#;
   --  Writing there sets or clears single bits of a register

   RESET_Set        : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Resets_Base + Set_Alias);
   RESET_Clear      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Resets_Base + Clear_Alias);
   RESET_Done       : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Resets_Base + 16#08#);
   CLK_Ref_Ctrl     : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#30#);
   CLK_Ref_Div      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#34#);
   CLK_Ref_Selected : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#38#);
   CLK_Sys_Ctrl     : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#3C#);
   CLK_Sys_Div      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#40#);
   CLK_Sys_Selected : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#44#);
   CLK_Resus        : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + Resus_Ctrl);
   XOSC_Ctrl        : Reg with Volatile_Full_Access, Import,
       Address => To_Address (XOSC_Base);
   XOSC_Status      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (XOSC_Base + 16#04#);
   XOSC_Startup_Reg : Reg with Volatile_Full_Access, Import,
       Address => To_Address (XOSC_Base + 16#0C#);
   Sys_CS           : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_Sys_Base);
   Sys_PWR          : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_Sys_Base + 16#04#);
   Sys_FBDIV        : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_Sys_Base + 16#08#);
   Sys_PRIM         : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_Sys_Base + 16#0C#);
   USB_CS           : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_USB_Base);
   USB_PWR          : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_USB_Base + 16#04#);
   USB_FBDIV        : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_USB_Base + 16#08#);
   USB_PRIM         : Reg with Volatile_Full_Access, Import,
       Address => To_Address (PLL_USB_Base + 16#0C#);
   Timer_Debug_Pause : Reg with Volatile_Full_Access, Import,
       Address => To_Address (Timer_Base + 16#2C#);
   SYST_CSR         : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E010#);
   SYST_RVR         : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E014#);
   SYST_CVR         : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E018#);

   Keep : constant := Reset_IO_QSPI + Reset_Pads_QSPI + Reset_PLL_Sys
                      + Reset_PLL_USB + Reset_Syscfg + Reset_USB;
   --  The flash, from which this code runs, and what may still be in use

   Source_Ref_XOSC : constant := 2;
   Source_Sys_Aux  : constant := 1;    --  with AUXSRC = 0, that is PLL_SYS

   XOSC_Range  : constant := 16#AA0#;  --  1 .. 15 MHz
   XOSC_Enable : constant := 16#FAB# * 2 ** 12;

   PLL_Lock    : constant := 2 ** 31;
   PLL_All_Off : constant := 16#2D#;   --  PD, DSMPD, POSTDIVPD, VCOPD
   PLL_VCO_On  : constant := 16#0C#;   --  DSMPD, POSTDIVPD
   PLL_On      : constant := 16#04#;   --  DSMPD: there is no fraction

   Long  : constant := 2 ** 23;
   --  Clocks of the ring oscillator: 0.36 s at 23 MHz. The boot ROM of the
   --  RP2350 lets it run at up to 92 MHz, but divides clk_ref by four.
   Short : constant := XOSC_MHz * 1_000 * 10;
   --  10 ms when the processor runs from the crystal

   type Polled is
     (Resets, Ref_Mux, Sys_Mux, Crystal, Sys_PLL, USB_PLL, Nothing);

   procedure Read (P : Polled; V : out Reg)
     with Always_Terminates,
          Global => (Input => (RESET_Done, CLK_Ref_Selected,
                               CLK_Sys_Selected, XOSC_Status,
                               Sys_CS, USB_CS));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean)
     with Always_Terminates,
          Global => (Input  => (RESET_Done, CLK_Ref_Selected,
                                CLK_Sys_Selected, XOSC_Status,
                                Sys_CS, USB_CS),
                     In_Out => SYST_CSR,
                     Output => (SYST_RVR, SYST_CVR)),
          Pre => Limit in 1 .. 2 ** 23;
   --  Waits until P and Mask = Value, at most Limit clocks of the processor

   ----------
   -- Read --
   ----------

   procedure Read (P : Polled; V : out Reg) is
   begin
      case P is
         when Resets  => V := RESET_Done;
         when Ref_Mux => V := CLK_Ref_Selected;
         when Sys_Mux => V := CLK_Sys_Selected;
         when Crystal => V := XOSC_Status;
         when Sys_PLL => V := Sys_CS;
         when USB_PLL => V := USB_CS;
         when Nothing => V := 0;
      end case;
   end Read;

   -----------
   -- Await --
   -----------

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean) is
      Now, Control : Reg;
   begin
      SYST_CSR := 0;
      SYST_RVR := Limit;
      SYST_CVR := 0;             --  also clears COUNTFLAG
      SYST_CSR := 5;             --  clock of the processor, no interrupt
      OK := False;

      --  COUNTFLAG gives the limit; the bound of the loop is for a SysTick
      --  that does not count.

      for Turn in Reg range 1 .. 2 ** 23 loop
         Read (P, Now);
         if (Now and Mask) = Value then
            OK := True;
            exit;
         end if;
         Control := SYST_CSR;
         exit when (Control and 2 ** 16) /= 0;
      end loop;

      SYST_CSR := 0;
   end Await;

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
      OK, OK_USB : Boolean;
      Control    : Reg;
   begin
      --  1. Peripherals to their reset state. They stay there, except the
      --  timer: a driver releases what it uses.

      RESET_Set := All_Resets - Keep;

      --  2. Start the crystal while the processor still runs from anything.
      --  XOSC_Startup_Reg may only change before the oscillator is on.

      CLK_Resus        := 0;
      XOSC_Startup_Reg := XOSC_Startup;
      XOSC_Ctrl        := XOSC_Range + XOSC_Enable;

      --  3. Away from the PLLs: clk_sys from clk_ref, that from the ring
      --  oscillator. These multiplexers switch without a glitch; the one of
      --  the auxiliary sources does not, so it stays until it is not in use.

      Control      := CLK_Sys_Ctrl;
      CLK_Sys_Ctrl := Control and not 1;
      Await (Sys_Mux, 1, 1, Long, OK);
      Control      := CLK_Ref_Ctrl;
      CLK_Ref_Ctrl := Control and not 3;
      Await (Ref_Mux, 1, 1, Long, OK_USB);
      CLK_Sys_Div  := Undivided;

      if OK and then OK_USB then
         Await (Crystal, 2 ** 31, 2 ** 31, Long, OK);
      else
         OK := False;
      end if;

      if OK then
         CLK_Ref_Ctrl := Source_Ref_XOSC;
         Await (Ref_Mux, 2 ** Source_Ref_XOSC, 2 ** Source_Ref_XOSC, Long, OK);

         --  The ring oscillator may need its divider, the crystal needs none

         if OK then
            CLK_Ref_Div := Undivided;
         end if;
      end if;

      if not OK then
         Result := No_Crystal;
      else
         --  4. Both PLLs, with the VCO first and the dividers after the lock

         RESET_Set   := Reset_PLL_Sys + Reset_PLL_USB;
         RESET_Clear := Reset_PLL_Sys + Reset_PLL_USB;
         Await (Resets, Reset_PLL_Sys + Reset_PLL_USB,
                Reset_PLL_Sys + Reset_PLL_USB, Short, OK);

         Sys_PWR   := PLL_All_Off;
         Sys_CS    := 1;                     --  the crystal is not divided
         Sys_FBDIV := Reg (Sys_Feedback);
         Sys_PWR   := PLL_VCO_On;
         USB_PWR   := PLL_All_Off;
         USB_CS    := 1;
         USB_FBDIV := Reg (USB_Feedback);
         USB_PWR   := PLL_VCO_On;

         if OK then
            Await (Sys_PLL, PLL_Lock, PLL_Lock, Short, OK);
         end if;
         Await (USB_PLL, PLL_Lock, PLL_Lock, Short, OK_USB);

         Sys_PRIM := Reg (Sys_Post_1 * 2 ** 16 + Sys_Post_2 * 2 ** 12);
         Sys_PWR  := PLL_On;
         USB_PRIM := Reg (USB_Post_1 * 2 ** 16 + USB_Post_2 * 2 ** 12);
         USB_PWR  := PLL_On;

         --  5. A fast processor needs more voltage; it takes 1 ms to rise

         if OK and then MHz > Max_MHz_At_1V10 then
            RP2_Chip.Raise_Voltage;
            Await (Nothing, 1, 1, XOSC_MHz * 1_000, OK_USB);
            Await (USB_PLL, PLL_Lock, PLL_Lock, Short, OK_USB);
         end if;

         --  6. The processor from PLL_SYS

         if OK then
            CLK_Sys_Ctrl := 0;
            CLK_Sys_Ctrl := Source_Sys_Aux;
            Await (Sys_Mux, 2 ** Source_Sys_Aux, 2 ** Source_Sys_Aux,
                   Long, OK);
         end if;

         if OK and then OK_USB then
            Result := Running;
         else
            Result := No_PLL;
         end if;
      end if;

      RP2_Chip.Start_Peripheral_Clocks;

      --  7. The timer counts microseconds of the crystal. It stops while a
      --  debugger holds core 0, but not for core 1, which is not in use.

      RP2_Chip.Start_Ticks;
      RESET_Clear := Reset_Timer;
      Await (Resets, Reset_Timer, Reset_Timer, Long, OK);
      if OK then
         Timer_Debug_Pause := 2;
      end if;
   end Setup;

end System.RP2_Clocks;
