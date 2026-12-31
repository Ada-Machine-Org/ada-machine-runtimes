--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Clock set-up for STM32F401, F405/F407, F411 and F446.
--  Every wait is bounded.  A dead crystal falls back to HSI at the same
--  SYSCLK; a PLL that does not lock leaves the core on HSI: Failed.
with Interfaces;                 use Interfaces;
with System.Storage_Elements;    use System.Storage_Elements;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with Rts_Config;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;

package body System.STM32_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (RCC_CR, RCC_PLLCFGR, RCC_CFGR, RCC_CIR,
                           RCC_APB1ENR, PWR_CR, PWR_CSR, FLASH_ACR,
                           DBGMCU_ID, SYST_CSR, SYST_RVR, SYST_CVR))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   RCC_CR      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_3800#);
   RCC_PLLCFGR : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_3804#);
   RCC_CFGR    : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_3808#);
   RCC_CIR     : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_380C#);
   RCC_APB1ENR : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_3840#);
   PWR_CR      : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4000_7000#);
   PWR_CSR     : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4000_7004#);
   FLASH_ACR   : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#4002_3C00#);
   DBGMCU_ID   : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E004_2000#);
   SYST_CSR    : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E010#);
   SYST_RVR    : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E014#);
   SYST_CVR    : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#E000_E018#);

   --  RCC_CR
   HSION  : constant := 2**0;   HSIRDY : constant := 2**1;
   HSEON  : constant := 2**16;  HSERDY : constant := 2**17;
   HSEBYP : constant := 2**18;  CSSON  : constant := 2**19;
   PLLON  : constant := 2**24;  PLLRDY : constant := 2**25;
   --  PWR
   ODEN   : constant := 2**16;  ODSWEN : constant := 2**17;
   VOSRDY : constant := 2**14;

   pragma Warnings (Off, "condition is always*");
   PPRE2 : constant Unsigned_32 := (if APB2_Div = 1 then 0 else 2**15);

   Ms : constant := HSI_Hz / 1000;  --  SysTick counts HSI here

   type Polled is (CR, CFGR, CSR, ACR);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (In_Out => (RCC_CR, RCC_CFGR, PWR_CSR, FLASH_ACR));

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
     with Always_Terminates, Global => (In_Out => (RCC_CR, RCC_CFGR, PWR_CSR, FLASH_ACR, SYST_CSR), Output => (SYST_RVR, SYST_CVR)),
          Pre => Limit in 1 .. 2**23;
   --  Wait until Read (P) and Mask = Value, at most Limit SysTick counts

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : out Boolean) is
      Now, Control : Reg;
   begin
      SYST_CSR := 0;
      SYST_RVR := Limit;
      SYST_CVR := 0;             --  also clears COUNTFLAG
      SYST_CSR := 5;             --  core clock, no interrupt
      OK := False;
      --  The bound of the loop is what terminates it if SysTick itself does
      --  not count; COUNTFLAG gives the real limit.
      for Turn in Reg range 1 .. 2**23 loop
         Read (P, Now);
         if (Now and Mask) = Value then
            OK := True;
            exit;
         end if;
         Control := SYST_CSR;
         exit when (Control and 2**16) /= 0;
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
      RCC_CR := T or HSION;
      Await (CR, HSIRDY, HSIRDY, 2 * Ms, OK);
      T := RCC_CFGR;
      RCC_CFGR := T and not 3;
      Await (CFGR, 16#C#, 0, 2 * Ms, OK);
      T := RCC_CR;
      T := T and not (PLLON or HSEON or CSSON);
      RCC_CR := T;
      Await (CR, PLLRDY or HSERDY, 0, 2 * Ms, OK);
      RCC_CR := T and not HSEBYP;
      RCC_CFGR := 0;
      RCC_CIR := 16#00FF_0000#;             --  no interrupt, flags cleared

      --  2. Regulator: VOS only changes while the PLL is off.
      T := RCC_APB1ENR;
      RCC_APB1ENR := T or 2**28;            --  PWREN
      T := RCC_APB1ENR;                     --  delay after a clock enable
      T := PWR_CR;
      T := T and not (ODEN or ODSWEN or (if Is_F40x then 16#4000# else 16#C000#));
      PWR_CR := T or VOS * 2**14;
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
            T := T or HSEBYP;
            RCC_CR := T;
         end if;
         RCC_CR := T or HSEON;
         Await (CR, HSERDY, HSERDY, 100 * Ms, OK);
      else
         OK := False;
      end if;
      if OK then
         M := PLL_M_HSE;
         Src := 2**22;
         Result := PLL_From_HSE;
      else
         RCC_CR := T and not (HSEON or HSEBYP);
         M := PLL_M_HSI;
         Src := 0;
         Result := PLL_From_HSI;
      end if;

      --  4. PLL.  One write; bits 30 .. 28 are PLLR on the F446 and keep the
      --  reset value 2 elsewhere.
      RCC_PLLCFGR := M or PLL_N * 2**6 or (PLL_P / 2 - 1) * 2**16 or Src
                     or PLL_Q * 2**24 or 2 * 2**28;
      T := RCC_CR;
      RCC_CR := T or PLLON;
      Await (CR, PLLRDY, PLLRDY, 2 * Ms, OK);
      if OK then
         Await (CSR, VOSRDY, VOSRDY, 2 * Ms, OK);
      end if;

      --  5. Over-drive (F446 above 168 MHz), before the switch to the PLL.
      if OK and then Overdrive then
         T := PWR_CR;
         PWR_CR := T or ODEN;
         Await (CSR, 2**16, 2**16, 2 * Ms, OK);
         if OK then
            PWR_CR := T or ODEN or ODSWEN;
            Await (CSR, 2**17, 2**17, 2 * Ms, OK);
         end if;
      end if;

      --  6. Flash: caches off, reset, on; then the wait states, read back.
      if OK then
         T := FLASH_ACR;
         T := T and 7;
         FLASH_ACR := T;
         FLASH_ACR := T or 2**11 or 2**12;
         FLASH_ACR := T;
         T := Flash_Wait_States or 2**9 or 2**10;
         if Is_F40x then
            M := DBGMCU_ID;
            if Shift_Right (M, 16) /= 16#1000# then   --  not on revision A
               T := T or 2**8;
            end if;
         else
            T := T or 2**8;
         end if;
         FLASH_ACR := T;
         Await (ACR, 7, Flash_Wait_States, 2 * Ms, OK);
      end if;

      if not OK then
         T := RCC_CR;
         RCC_CR := T and not PLLON;
         Result := Failed;
         return;
      end if;

      --  7. Bus prescalers first, then the switch.
      T := (case APB1_Div is when 1 => 0, when 2 => 4, when others => 5) * 2**10
           or PPRE2;
      RCC_CFGR := T;
      RCC_CFGR := T or 2;
      Await (CFGR, 16#C#, 8, 100 * Ms, OK);
      if not OK then
         Result := Failed;
      end if;
   end Setup;
end System.STM32_Clocks;
