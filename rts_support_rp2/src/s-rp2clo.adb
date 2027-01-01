--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps is that of runtime_init_clocks in the pico-sdk, and
--  every wait is bounded. Whatever a boot loader or a debugger left behind, the
--  clocks go back to the ring oscillator first.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;
with System.RP2_Clocks.Core_Registers;
with System.RP2_Clocks.Registers;

package body System.RP2_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.RESET_Set, Registers.RESET_Clear,
            Registers.RESETS_RESET_DONE, Registers.CLOCKS_CLK_REF_CTRL,
            Registers.CLOCKS_CLK_REF_DIV, Registers.CLOCKS_CLK_REF_SELECTED,
            Registers.CLOCKS_CLK_SYS_CTRL, Registers.CLOCKS_CLK_SYS_DIV,
            Registers.CLOCKS_CLK_SYS_SELECTED,
            Registers.CLOCKS_CLK_SYS_RESUS_CTRL, Registers.XOSC_CTRL,
            Registers.XOSC_STATUS, Registers.XOSC_STARTUP,
            Registers.PLL_SYS_CS, Registers.PLL_SYS_PWR,
            Registers.PLL_SYS_FBDIV_INT, Registers.PLL_SYS_PRIM,
            Registers.PLL_USB_CS, Registers.PLL_USB_PWR,
            Registers.PLL_USB_FBDIV_INT, Registers.PLL_USB_PRIM,
            Registers.TIMER_DBGPAUSE, Core_Registers.SysTick_CSR,
            Core_Registers.SysTick_RVR, Core_Registers.SysTick_CVR))
is
   use Core_Registers;
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   Keep : constant Reg :=
     RESET_Set_IO_QSPI or RESET_Set_PADS_QSPI or RESET_Set_PLL_SYS
     or RESET_Set_PLL_USB or RESET_Set_SYSCFG or RESET_Set_USBCTRL;
   --  The flash, from which this code runs, and what may still be in use

   Undivided : constant Reg := 2 ** CLOCKS_CLK_SYS_DIV_INT_Shift;
   --  A clock divider of one, also for the other clocks

   PLLs        : constant Reg := RESET_Set_PLL_SYS or RESET_Set_PLL_USB;
   PLL_Lock    : constant Reg := PLL_SYS_CS_LOCK;
   PLL_All_Off : constant Reg :=
     PLL_SYS_PWR_PD or PLL_SYS_PWR_DSMPD or PLL_SYS_PWR_POSTDIVPD
     or PLL_SYS_PWR_VCOPD;
   PLL_VCO_On  : constant Reg := PLL_SYS_PWR_DSMPD or PLL_SYS_PWR_POSTDIVPD;
   PLL_On      : constant Reg := PLL_SYS_PWR_DSMPD;  --  there is no fraction

   Ref_From_XOSC : constant Reg :=
     2 ** Natural (CLOCKS_CLK_REF_CTRL_SRC_xosc_clksrc);
   Sys_From_PLL  : constant Reg :=
     2 ** Natural (CLOCKS_CLK_SYS_CTRL_SRC_clksrc_clk_sys_aux);
   --  SELECTED has one bit for each source of a multiplexer. The auxiliary
   --  one of clk_sys is PLL_SYS, with AUXSRC = 0.

   function PLL_Dividers (First, Second : Positive) return Reg is
     (Reg (First) * 2 ** PLL_SYS_PRIM_POSTDIV1_Shift
      + Reg (Second) * 2 ** PLL_SYS_PRIM_POSTDIV2_Shift)
     with Pre => First in 1 .. 7 and then Second in 1 .. 7;

   Long  : constant := 2 ** 23;
   --  Clocks of the ring oscillator: 0.36 s at 23 MHz. The boot ROM of the
   --  RP2350 lets it run at up to 92 MHz, but divides clk_ref by four.
   Short : constant := XOSC_MHz * 1_000 * 10;
   --  10 ms when the processor runs from the crystal

   type Polled is
     (Resets, Ref_Mux, Sys_Mux, Crystal, Sys_PLL, USB_PLL, Nothing);

   procedure Read (P : Polled; V : out Reg)
     with Always_Terminates,
          Global => (Input => (RESETS_RESET_DONE, CLOCKS_CLK_REF_SELECTED,
                               CLOCKS_CLK_SYS_SELECTED, XOSC_STATUS,
                               PLL_SYS_CS, PLL_USB_CS));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean)
     with Always_Terminates,
          Global => (Input  => (RESETS_RESET_DONE, CLOCKS_CLK_REF_SELECTED,
                                CLOCKS_CLK_SYS_SELECTED, XOSC_STATUS,
                                PLL_SYS_CS, PLL_USB_CS),
                     In_Out => SysTick_CSR,
                     Output => (SysTick_RVR, SysTick_CVR)),
          Pre => Limit in 1 .. 2 ** 23;
   --  Waits until P and Mask = Value, at most Limit clocks of the processor

   ----------
   -- Read --
   ----------

   procedure Read (P : Polled; V : out Reg) is
   begin
      case P is
         when Resets  => V := RESETS_RESET_DONE;
         when Ref_Mux => V := CLOCKS_CLK_REF_SELECTED;
         when Sys_Mux => V := CLOCKS_CLK_SYS_SELECTED;
         when Crystal => V := XOSC_STATUS;
         when Sys_PLL => V := PLL_SYS_CS;
         when USB_PLL => V := PLL_USB_CS;
         when Nothing => V := 0;
      end case;
   end Read;

   -----------
   -- Await --
   -----------

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean) is
      Now, Control : Reg;
   begin
      SysTick_CSR := 0;
      SysTick_RVR := Limit;
      SysTick_CVR := 0;             --  also clears COUNTFLAG
      SysTick_CSR := SysTick_CSR_ENABLE or SysTick_CSR_CLKSOURCE;
      --  The clock of the processor, no interrupt
      OK := False;

      --  COUNTFLAG gives the limit; the bound of the loop is for a SysTick
      --  that does not count.

      for Turn in Reg range 1 .. 2 ** 23 loop
         Read (P, Now);
         if (Now and Mask) = Value then
            OK := True;
            exit;
         end if;
         Control := SysTick_CSR;
         exit when (Control and SysTick_CSR_COUNTFLAG) /= 0;
      end loop;

      SysTick_CSR := 0;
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

      RESET_Set := RESET_Set_All and not Keep;

      --  2. Start the crystal while the processor still runs from anything.
      --  XOSC_STARTUP may only change before the oscillator is on.

      CLOCKS_CLK_SYS_RESUS_CTRL := 0;
      Registers.XOSC_STARTUP := System.BB.Board_Parameters.XOSC_Startup;
      XOSC_CTRL :=
        XOSC_CTRL_FREQ_RANGE_V1_15MHZ or XOSC_CTRL_ENABLE_ENABLE;

      --  3. Away from the PLLs: clk_sys from clk_ref, that from the ring
      --  oscillator. These multiplexers switch without a glitch; the one of
      --  the auxiliary sources does not, so it stays until it is not in use.

      Control             := CLOCKS_CLK_SYS_CTRL;
      CLOCKS_CLK_SYS_CTRL := Control and not CLOCKS_CLK_SYS_CTRL_SRC;
      Await (Sys_Mux, 1, 1, Long, OK);
      Control             := CLOCKS_CLK_REF_CTRL;
      CLOCKS_CLK_REF_CTRL := Control and not CLOCKS_CLK_REF_CTRL_SRC;
      Await (Ref_Mux, 1, 1, Long, OK_USB);
      CLOCKS_CLK_SYS_DIV := Undivided;

      if OK and then OK_USB then
         Await (Crystal, XOSC_STATUS_STABLE, XOSC_STATUS_STABLE, Long, OK);
      else
         OK := False;
      end if;

      if OK then
         CLOCKS_CLK_REF_CTRL := CLOCKS_CLK_REF_CTRL_SRC_xosc_clksrc;
         Await (Ref_Mux, Ref_From_XOSC, Ref_From_XOSC, Long, OK);

         --  The ring oscillator may need its divider, the crystal needs none

         if OK then
            CLOCKS_CLK_REF_DIV := Undivided;
         end if;
      end if;

      if not OK then
         Result := No_Crystal;
      else
         --  4. Both PLLs, with the VCO first and the dividers after the lock

         RESET_Set   := PLLs;
         RESET_Clear := PLLs;
         Await (Resets, PLLs, PLLs, Short, OK);

         PLL_SYS_PWR       := PLL_All_Off;
         PLL_SYS_CS        := 1;                     --  the crystal is not divided
         PLL_SYS_FBDIV_INT := Reg (Sys_Feedback);
         PLL_SYS_PWR       := PLL_VCO_On;
         PLL_USB_PWR       := PLL_All_Off;
         PLL_USB_CS        := 1;
         PLL_USB_FBDIV_INT := Reg (USB_Feedback);
         PLL_USB_PWR       := PLL_VCO_On;

         if OK then
            Await (Sys_PLL, PLL_Lock, PLL_Lock, Short, OK);
         end if;
         Await (USB_PLL, PLL_Lock, PLL_Lock, Short, OK_USB);

         PLL_SYS_PRIM := PLL_Dividers (Sys_Post_1, Sys_Post_2);
         PLL_SYS_PWR  := PLL_On;
         PLL_USB_PRIM := PLL_Dividers (USB_Post_1, USB_Post_2);
         PLL_USB_PWR  := PLL_On;

         --  5. A fast processor needs more voltage; it takes 1 ms to rise

         if OK and then MHz > Max_MHz_At_1V10 then
            RP2_Chip.Raise_Voltage;
            Await (Nothing, 1, 1, XOSC_MHz * 1_000, OK_USB);
            Await (USB_PLL, PLL_Lock, PLL_Lock, Short, OK_USB);
         end if;

         --  6. The processor from PLL_SYS

         if OK then
            CLOCKS_CLK_SYS_CTRL := 0;
            CLOCKS_CLK_SYS_CTRL := CLOCKS_CLK_SYS_CTRL_SRC_clksrc_clk_sys_aux;
            Await (Sys_Mux, Sys_From_PLL, Sys_From_PLL, Long, OK);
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
      RESET_Clear := RESET_Set_TIMER;
      Await (Resets, RESET_Set_TIMER, RESET_Set_TIMER, Long, OK);
      if OK then
         TIMER_DBGPAUSE := TIMER_DBGPAUSE_DBG0;
      end if;
   end Setup;

end System.RP2_Clocks;
