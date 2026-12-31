//  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
//
//  Registers of the i.MX RT1062 that its start-up code writes, for Renode.
//  The models are strict instead of complete: they answer late, as the chip
//  does, and log "MODEL ERROR" when the chip would run outside of its limits
//  or would not do what the program expects. tools/simulate.py fails a test
//  whose log has such a line.
//
//  Facts: NXP's hal_nxp, commit 988839a, MIMXRT1062 (PERI_*.h, fsl_clock.c),
//  and the i.MX RT1060 data sheet.
using System.Collections.Generic;
using Antmicro.Renode.Core;
using Antmicro.Renode.Logging;
using Antmicro.Renode.Peripherals;
using Antmicro.Renode.Peripherals.Bus;
using Antmicro.Renode.Peripherals.Timers;

namespace Antmicro.Renode.Peripherals.Miscellaneous
{
    //  Clock Controller, analog part with the PLL, and the voltage converter.
    //  Starts as the boot ROM leaves it: 396 MHz from the PLL at 1.15 V.
    public class RT1062_Clocks : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_Clocks() { Reset(); }

        public void Reset()
        {
            r = new Dictionary<long, uint> {
                {0x10, 1}, {0x14, 0xA8200}, {0x18, 0x2DAE8324}, {0x1C, 0x4900000},
                {0x54, 0x79}, {0x68, 0}, {0x6C, 0}, {0x70, 0}, {0x80, 0} };
            pll = 0x80002042; dcdc = 0x10E; busy = 0;
        }

        public uint ReadDoubleWord(long o)
        {
            if(o == 0x48)
            {
                uint now = busy > 0 ? busyMask : 0;
                if(busy > 0) busy--;
                return now;
            }
            if(!r.ContainsKey(o)) { this.Log(LogLevel.Error, "MODEL ERROR: CCM read {0:X}", o); return 0; }
            return r[o];
        }

        public void WriteDoubleWord(long o, uint v)
        {
            if(!r.ContainsKey(o)) { this.Log(LogLevel.Error, "MODEL ERROR: CCM write {0:X}", o); return; }
            uint old = r[o];
            r[o] = v;
            if(o == 0x10 || o == 0x14 || o == 0x18)
            {
                bool switched = o != 0x18 && old != v;
                if(busy > 0 && switched) Bad("CCM written during a handshake");
                if(o == 0x18 && ((old ^ v) & (3u << 12)) != 0 && (r[0x14] & (1u << 25)) != 0)
                    Bad("source of PERIPH_CLK2 changed while in use");
                if(switched) { busy = 5; busyMask = o == 0x10 ? 1u << 16 : 0x2A; }
                Check();
            }
        }

        public uint PLL
        {
            get
            {
                if(locking > 0 && --locking == 0) pll |= 1u << 31;
                return pll;
            }
            set
            {
                uint old = pll;
                pll = value & 0x7FFFFFFF;
                if(((old ^ value) & 0x307F) != 0)
                {
                    if((value & (1u << 16)) == 0) Bad("PLL changed while not bypassed");
                    locking = 20;
                }
                else if(locking == 0) pll |= old & (1u << 31);
                if((value & 0x7F) < 54 || (value & 0x7F) > 108) Bad("PLL_ARM.DIV_SELECT out of range");
                Check();
            }
        }

        public uint DCDC
        {
            get { return dcdc; }
            set
            {
                if((r[0x80] & 0xC0) == 0) Bad("DCDC written without clock");
                if(value != dcdc) settling = 20;
                dcdc = value;
                Check();
            }
        }

        public uint DCDC_Status { get { if(settling > 0) { settling--; return 0; } return 1u << 31; } }

        public bool Clocked(long gate, int field) { return (r[gate] >> field & 3) == 3; }

        public uint Core_MHz
        {
            get
            {
                uint cbcdr = r[0x14], cbcmr = r[0x18];
                uint periph;
                if((cbcdr & (1u << 25)) != 0)
                    periph = ((cbcmr >> 12 & 3) == 1 ? 24u : (cbcmr >> 12 & 3) == 0 ? 480u : 528u) / ((cbcdr >> 27 & 7) + 1);
                else if((cbcmr >> 18 & 3) != 3) periph = 528;
                else
                {
                    bool bypass = (pll & (1u << 16)) != 0;
                    uint pllMHz = bypass ? 24 : 12 * (pll & 0x7F);
                    if(!bypass && ((pll >> 31) == 0 || (pll & 0x3000) != 0x2000)) Bad("the processor runs from a PLL that is not locked");
                    periph = pllMHz / ((r[0x10] & 7) + 1);
                }
                semc = periph / ((cbcdr >> 16 & 7) + 1);
                return periph / ((cbcdr >> 10 & 7) + 1);
            }
        }

        public uint IPG_MHz { get { return Core_MHz / ((r[0x14] >> 8 & 3) + 1); } }

        //  For the monitor
        public string Summary { get { return $"core {Core_MHz} MHz, IPG {IPG_MHz} MHz, core voltage {800 + 25 * (dcdc & 31)} mV, timers from {((r[0x1C] >> 6 & 1) != 0 ? "the crystal" : "IPG")}, WFI mode {r[0x54] & 3}"; } }

        void Check()
        {
            uint core = Core_MHz, mV = settling > 0 ? 1150 : 800 + 25 * (dcdc & 31);
            if(core > 600) Bad($"core at {core} MHz");
            if(core > 528 && mV < 1250) Bad($"core at {core} MHz with {mV} mV");
            if(core > 24 && mV < 1150) Bad($"core at {core} MHz with {mV} mV");
            if(IPG_MHz > 150) Bad($"IPG at {IPG_MHz} MHz");
            if(semc > 166) Bad($"SEMC at {semc} MHz");
        }

        public void Bad(string text) { this.Log(LogLevel.Error, "MODEL ERROR: {0}", text); }

        public long Size => 0x4000;
        Dictionary<long, uint> r;
        uint pll, dcdc, busyMask, semc;
        int busy, locking, settling;
    }

    //  CCM_ANALOG and TEMPMON. "temperature Overheat" raises the panic.
    public class RT1062_Analog : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_Analog(RT1062_Clocks clocks) { this.clocks = clocks; IRQ = new GPIO(); }
        public void Reset() { t0 = 1; t1 = 1; t2 = 0; IRQ.Unset(); }
        public uint ReadDoubleWord(long o)
        {
            switch(o) {
                case 0x0: return clocks.PLL;
                case 0x180: return t0 | ((t0 & 2) != 0 ? 4u | 0x500u << 8 : 0);
                case 0x190: return t1;
                case 0x290: return t2;
            }
            clocks.Bad($"analog read {o:X}");
            return 0;
        }
        public void WriteDoubleWord(long o, uint v)
        {
            switch(o) {
                case 0x0: clocks.PLL = v; return;
                case 0x180: t0 = v; if((v & 3) == 2) this.Log(LogLevel.Info, "panic when the count is below {0}", t2 >> 16); return;
                case 0x190: t1 = v; return;
                case 0x290: t2 = v; return;
            }
            clocks.Bad($"analog write {o:X}");
        }
        public void Overheat() { if((t0 & 3) == 2 && t2 >> 16 != 0) IRQ.Set(); else clocks.Bad("the sensor is not set up"); }
        public uint Panic_Count { get { return t2 >> 16; } }
        public GPIO IRQ { get; }
        public long Size => 0x4000;
        readonly RT1062_Clocks clocks;
        uint t0 = 1, t1 = 1, t2;
    }

    public class RT1062_DCDC : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_DCDC(RT1062_Clocks clocks) { this.clocks = clocks; }
        public void Reset() { }
        public uint ReadDoubleWord(long o) { return o == 0 ? clocks.DCDC_Status : o == 0xC ? clocks.DCDC : 0; }
        public void WriteDoubleWord(long o, uint v) { if(o == 0xC) clocks.DCDC = v; else clocks.Bad($"DCDC write {o:X}"); }
        public long Size => 0x4000;
        readonly RT1062_Clocks clocks;
    }

    //  Fuses: calibration of the temperature sensor, 85 degrees
    public class RT1062_OCOTP : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_OCOTP(RT1062_Clocks clocks) { this.clocks = clocks; }
        public void Reset() { }
        public uint ReadDoubleWord(long o)
        {
            if(!clocks.Clocked(0x70, 12)) clocks.Bad("OCOTP read without clock");
            return o == 0x4E0 ? 0x5A5u << 20 | 0x4F5u << 8 | 85 : 0;
        }
        public void WriteDoubleWord(long o, uint v) { clocks.Bad("OCOTP written"); }
        public long Size => 0x4000;
        readonly RT1062_Clocks clocks;
    }

    //  FlexRAM: GPR17 says what each bank of 32 KB is, GPR16 that it counts
    public class RT1062_GPR : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_GPR(RT1062_Clocks clocks) { this.clocks = clocks; }
        public void Reset() { r = new Dictionary<long, uint> { {0x38, 0}, {0x40, 0x200003}, {0x44, 0} }; }
        public uint ReadDoubleWord(long o) { return r.ContainsKey(o) ? r[o] : 0; }
        public void WriteDoubleWord(long o, uint v)
        {
            if(!r.ContainsKey(o)) { clocks.Bad($"IOMUXC_GPR write {o:X}"); return; }
            r[o] = v;
            if(o != 0x40) return;
            if((v & 7) != 7) clocks.Bad("ITCM or DTCM off, or divided as the fuses say");
            bool data = false;
            for(int i = 0; i < 32; i += 2)
            {
                uint bank = r[0x44] >> i & 3;
                if(bank < 2) clocks.Bad("a FlexRAM bank without use");
                if(bank == 3 && data) clocks.Bad("ITCM banks after DTCM banks");
                if(bank == 3) ITCM_KB += 32; else data = true;
            }
        }
        public uint ITCM_KB { get; private set; }
        public long Size => 0x4000;
        readonly RT1062_Clocks clocks;
        Dictionary<long, uint> r = new Dictionary<long, uint> { {0x38, 0}, {0x40, 0x200003}, {0x44, 0} };
    }

    //  WDOG1 and WDOG2, 16-bit registers
    public class RT1062_WDOG : IWordPeripheral, IKnownSize
    {
        public void Reset() { wcr = 0x30; wmcr = 1; }
        public ushort ReadWord(long o) { return o == 0 ? wcr : o == 8 ? wmcr : (ushort)0; }
        public void WriteWord(long o, ushort v)
        {
            if(o == 0) wcr = v; else if(o == 8) wmcr = v;
            else this.Log(LogLevel.Error, "MODEL ERROR: WDOG write {0:X}", o);
        }
        public bool Stopped { get { return (wcr & 4) == 0 && (wmcr & 1) == 0; } }
        public long Size => 0x4000;
        ushort wcr = 0x30, wmcr = 1;
    }

    public class RT1062_RTWDOG : IDoubleWordPeripheral, IKnownSize
    {
        public void Reset() { cs = 0x2980; unlocked = false; }
        public uint ReadDoubleWord(long o) { return o == 0 ? cs : o == 8 ? toval : 0; }
        public void WriteDoubleWord(long o, uint v)
        {
            if(o == 4) { unlocked = v == 0xD928C520 && (cs & 0x2000) != 0; if(!unlocked) this.Log(LogLevel.Error, "MODEL ERROR: RTWDOG key {0:X}", v); }
            else if(!unlocked) this.Log(LogLevel.Error, "MODEL ERROR: RTWDOG is locked");
            else if(o == 0) cs = v;
            else if(o == 8) toval = v;
        }
        public bool Stopped { get { return (cs & 0x80) == 0; } }
        public long Size => 0x4000;
        uint cs = 0x2980, toval = 0x400;
        bool unlocked;
    }

    //  Only what the start-up code does with it: stop the channels
    public class RT1062_PIT : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_PIT(RT1062_Clocks clocks) { this.clocks = clocks; }
        public void Reset() { mcr = 0; for(int i = 0; i < 4; i++) tctrl[i] = 1; }
        public uint ReadDoubleWord(long o) { return o == 0 ? mcr : (o & 0xF) == 8 ? tctrl[(o - 0x100) >> 4] : 0; }
        public void WriteDoubleWord(long o, uint v)
        {
            if(!clocks.Clocked(0x6C, 12)) clocks.Bad("PIT written without clock");
            if(o == 0) mcr = v; else if((o & 0xF) == 8) tctrl[(o - 0x100) >> 4] = v;
        }
        public bool Stopped { get { return ((tctrl[0] | tctrl[1] | tctrl[2] | tctrl[3]) & 1) == 0; } }
        public long Size => 0x4000;
        readonly RT1062_Clocks clocks;
        uint mcr; readonly uint[] tctrl = { 1, 1, 1, 1 };
    }

    //  General Purpose Timer on the crystal, output compare 1. The one of Renode
    //  counts with 64 bits: a compare value behind the wrap-around of the 32
    //  bits, after 179 s, would never come.
    public class RT1062_GPT : IDoubleWordPeripheral, IKnownSize
    {
        public RT1062_GPT(IMachine machine, RT1062_Clocks clocks, long gate, int field)
        {
            this.clocks = clocks; this.gate = gate; this.field = field;
            IRQ = new GPIO();
            timer = new ComparingTimer(machine.ClockSource, 24000000, this, "compare1", Wrap,
                                       eventEnabled: true, compare: Wrap - 1);
            timer.CompareReached += () => { status |= 1; Update(); };
        }

        public void Reset() { control = status = enabled = 0; compare = uint.MaxValue; timer.Reset(); Update(); }

        public uint ReadDoubleWord(long o)
        {
            Check(o);
            switch(o)
            {
                case 0x00: return control;
                case 0x04: return 0;
                case 0x08: return status;
                case 0x0C: return enabled;
                case 0x10: return compare;
                case 0x24: return (uint)timer.Value;
            }
            Bad("read", o);
            return 0;
        }

        public void WriteDoubleWord(long o, uint v)
        {
            Check(o);
            switch(o)
            {
                case 0x00:
                    if((v & 1) != 0)
                    {
                        if((v & 0x7C0) != 0x740) Bad("not free running from the crystal, CR =", v);
                        if((v & 8) == 0) Bad("stops in WFI, CR =", v);
                        if((control & 0x7C0) != (v & 0x7C0)) Bad("clock source changed together with EN, CR =", v);
                        if((control & 1) == 0 && (v & 2) != 0) timer.Value = 0;
                    }
                    control = v;
                    timer.Enabled = (v & 1) != 0;
                    break;
                case 0x04: if(v != 0) Bad("prescaler", v); break;
                case 0x08: status &= ~v; break;
                case 0x0C: enabled = v; break;
                case 0x10: compare = v; timer.Compare = v == 0 ? Wrap : v; break;
                default: Bad("write", o); break;
            }
            Update();
        }

        public GPIO IRQ { get; private set; }

        public long Size { get { return 0x4000; } }

        private void Check(long o)
        {
            if(!clocks.Clocked(gate, field) || !clocks.Clocked(gate, field + 2)) Bad("no clock, access to", o);
        }

        private void Bad(string text, long value) { this.Log(LogLevel.Error, "MODEL ERROR: GPT: {0} {1:X}", text, value); }

        private void Update() { IRQ.Set((status & enabled & 1) != 0); }

        private const ulong Wrap = 1UL << 32;
        private readonly RT1062_Clocks clocks;
        private readonly long gate;
        private readonly int field;
        private readonly ComparingTimer timer;
        private uint control, status, enabled, compare = uint.MaxValue;
    }
}
