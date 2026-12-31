--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Clock set-up for STM32F401, F405/F407, F411 and F446.
--  Every wait is bounded.  A dead crystal falls back to HSI at the same
--  SYSCLK; a PLL that does not lock leaves the core on HSI: Failed.
with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;
with System.STM32_Clocks.Core_Registers;
with System.STM32_Clocks.Registers;

package body System.STM32_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.RCC_CR, Registers.RCC_PLLCFGR, Registers.RCC_CFGR,
            Registers.RCC_CIR, Registers.RCC_APB1ENR, Registers.PWR_CR,
            Registers.PWR_CSR, Registers.FLASH_ACR, Registers.DBGMCU_IDCODE,
            Core_Registers.SysTick_CSR, Core_Registers.SysTick_RVR,
            Core_Registers.SysTick_CVR))
is
   use Core_Registers;
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   pragma Warnings (Off, "condition is always*");
   PPRE2 : constant Unsigned_32 := 
     (if APB2_Div = 1 then 0 else RCC_CFGR_PPRE2_Div2);

   Ms : constant := HSI_Hz / 1000;  --  SysTick counts HSI here

   type Polled is (CR, CFGR, CSR, ACR);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (Input => (RCC_CR, RCC_CFGR, PWR_CSR, FLASH_ACR));

   procedure Read (P : Polled; V : out Reg) is
   begin
      case P is
         when CR   => V := RCC_CR;
         when CFGR => V := RCC_CFGR;
         when CSR  => V := PWR_CSR;
         when ACR  => V := FLASH_ACR;
      end case;
   end Read;

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean)
     with Always_Terminates,
          Global => (Input  => (RCC_CR, RCC_CFGR, PWR_CSR, FLASH_ACR),
                     In_Out => SysTick_CSR,
                     Output => (SysTick_RVR, SysTick_CVR)),
          Pre => Limit in 1 .. 2**23;
   --  Wait until Read (P) and Mask = Value, at most Limit SysTick counts

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean) is
      Now, Control : Reg;
   begin
      SysTick_CSR := 0;
      SysTick_RVR := Limit;
      SysTick_CVR := 0;          --  also clears COUNTFLAG
      SysTick_CSR := SysTick_CSR_ENABLE or SysTick_CSR_CLKSOURCE;
      --  The clock of the processor, no interrupt
      OK := False;
      --  The bound of the loop is what terminates it if SysTick itself does
      --  not count; COUNTFLAG gives the real limit.
      for Turn in Reg range 1 .. 2**23 loop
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
      T   : Reg;
      pragma Warnings (Off, T);
      OK  : Boolean;
      M   : Reg;
      Src : Reg;
   begin
      --  An STM32 that executes code has a running oscillator, so CR cannot
      --  read 0.  QEMU's F405 up to 8.2 has no RCC, later ones reset it to 0.
      T := RCC_CR;
      if T = 0 then
         Result := No_Clock_Unit;
         return;
      end if;

      --  1. Back to HSI, whatever a boot loader left behind.
      RCC_CR := T or RCC_CR_HSION;
      Await (CR, RCC_CR_HSIRDY, RCC_CR_HSIRDY, 2 * Ms, OK);
      T := RCC_CFGR;
      RCC_CFGR := T and not RCC_CFGR_SW;
      Await (CFGR, RCC_CFGR_SWS, 0, 2 * Ms, OK);
      T := RCC_CR;
      T := T and not (RCC_CR_PLLON or RCC_CR_HSEON or RCC_CR_CSSON);
      RCC_CR := T;
      Await (CR, RCC_CR_PLLRDY or RCC_CR_HSERDY, 0, 2 * Ms, OK);
      RCC_CR := T and not RCC_CR_HSEBYP;
      RCC_CFGR := 0;
      RCC_CIR :=                            --  no interrupt, flags cleared
        RCC_CIR_LSIRDYC or RCC_CIR_LSERDYC or RCC_CIR_HSIRDYC
        or RCC_CIR_HSERDYC or RCC_CIR_PLLRDYC or RCC_CIR_PLLI2SRDYC
        or RCC_CIR_PLLSAIRDYC or RCC_CIR_CSSC;

      --  2. Regulator: VOS only changes while the PLL is off.
      T := RCC_APB1ENR;
      RCC_APB1ENR := T or RCC_APB1ENR_PWREN;
      T := RCC_APB1ENR;                     --  delay after a clock enable
      T := PWR_CR;
      T := T and not (PWR_CR_ODEN or PWR_CR_ODSWEN
                      or (if Is_F40x then PWR_CR_VOS_F40x else PWR_CR_VOS));
      PWR_CR := T or VOS * 2**PWR_CR_VOS_Shift;
      T := PWR_CR;
      if VOS /= 0 and then T = 0 then
         --  A real regulator keeps the value.  QEMU from 11.2 on has an RCC
         --  but no PWR and no FLASH unit; stay on the reset clock there.
         Result := No_Clock_Unit;
         return;
      end if;

      --  3. Crystal, or HSI if there is none or it does not start in 100 ms.
      T := RCC_CR;
      if Use_HSE then
         if Rts_Config.HSE_Bypass then
            T := T or RCC_CR_HSEBYP;
            RCC_CR := T;
         end if;
         RCC_CR := T or RCC_CR_HSEON;
         Await (CR, RCC_CR_HSERDY, RCC_CR_HSERDY, 100 * Ms, OK);
      else
         OK := False;
      end if;
      if OK then
         M := PLL_M_HSE;
         Src := RCC_PLLCFGR_PLLSRC_HSE;
         Result := PLL_From_HSE;
      else
         RCC_CR := T and not (RCC_CR_HSEON or RCC_CR_HSEBYP);
         M := PLL_M_HSI;
         Src := 0;
         Result := PLL_From_HSI;
      end if;

      --  4. PLL.  One write; bits 30 .. 28 are PLLR on the F446 and keep the
      --  reset value 2 elsewhere.
      RCC_PLLCFGR := M or PLL_N * 2**RCC_PLLCFGR_PLLN_Shift
                     or (PLL_P / 2 - 1) * 2**RCC_PLLCFGR_PLLP_Shift or Src
                     or PLL_Q * 2**RCC_PLLCFGR_PLLQ_Shift
                     or 2 * 2**RCC_PLLCFGR_PLLR_Shift;
      T := RCC_CR;
      RCC_CR := T or RCC_CR_PLLON;
      Await (CR, RCC_CR_PLLRDY, RCC_CR_PLLRDY, 2 * Ms, OK);
      if OK then
         Await (CSR, PWR_CSR_VOSRDY, PWR_CSR_VOSRDY, 2 * Ms, OK);
      end if;

      --  5. Over-drive (F446 above 168 MHz), before the switch to the PLL.
      if OK and then Overdrive then
         T := PWR_CR;
         PWR_CR := T or PWR_CR_ODEN;
         Await (CSR, PWR_CSR_ODRDY, PWR_CSR_ODRDY, 2 * Ms, OK);
         if OK then
            PWR_CR := T or PWR_CR_ODEN or PWR_CR_ODSWEN;
            Await (CSR, PWR_CSR_ODSWRDY, PWR_CSR_ODSWRDY, 2 * Ms, OK);
         end if;
      end if;

      --  6. Flash: caches off, reset, on; then the wait states, read back.
      if OK then
         T := FLASH_ACR;
         T := T and FLASH_ACR_LATENCY;
         FLASH_ACR := T;
         FLASH_ACR := T or FLASH_ACR_ICRST or FLASH_ACR_DCRST;
         FLASH_ACR := T;
         T := Flash_Wait_States or FLASH_ACR_ICEN or FLASH_ACR_DCEN;
         if Is_F40x then
            M := DBGMCU_IDCODE;
            if Shift_Right (M, DBGMCU_IDCODE_REV_ID_Shift) /= 16#1000# then
               --  Not on revision A
               T := T or FLASH_ACR_PRFTEN;
            end if;
         else
            T := T or FLASH_ACR_PRFTEN;
         end if;
         FLASH_ACR := T;
         Await (ACR, FLASH_ACR_LATENCY, Flash_Wait_States, 2 * Ms, OK);
      end if;

      if not OK then
         T := RCC_CR;
         RCC_CR := T and not RCC_CR_PLLON;
         Result := Failed;
         return;
      end if;

      --  7. Bus prescalers first, then the switch.
      T := (case APB1_Div is
              when 1      => 0,
              when 2      => RCC_CFGR_PPRE1_Div2,
              when others => RCC_CFGR_PPRE1_Div4)
           or PPRE2;
      RCC_CFGR := T;
      RCC_CFGR := T or RCC_CFGR_SW_PLL;
      Await (CFGR, RCC_CFGR_SWS, RCC_CFGR_SWS_PLL, 100 * Ms, OK);
      if not OK then
         Result := Failed;
      end if;
   end Setup;
end System.STM32_Clocks;
