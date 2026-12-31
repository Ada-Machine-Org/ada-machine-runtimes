//  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
//
//  Registers of the Kinetis chips of the Teensy boards that the runtime uses,
//  for Renode: MK20DX256, MK64FX512, MK66FX1M0, MKL26Z64. The models are strict
//  instead of complete: they answer late, as the chips do, and log "MODEL
//  ERROR" when the chip would run outside of its limits or would not do what the
//  program expects. tools/simulate.py fails a test whose log has such a line.
//
//  Facts: reference manuals and data sheets of the chips; NXP's hal_nxp, commit
//  988839a (MK64F12.h, MK66F18.h); mbed-os 5.15.9 (MK20DX256.h, MKL26Z4.h).
using System;
using System.Collections.Generic;
using Antmicro.Renode.Core;
using Antmicro.Renode.Logging;
using Antmicro.Renode.Peripherals;
using Antmicro.Renode.Peripherals.Bus;
using Antmicro.Renode.Peripherals.Timers;
using Antmicro.Renode.Time;

namespace Antmicro.Renode.Peripherals.Miscellaneous
{
    //  Multipurpose Clock Generator with a crystal of 16 MHz. The other models
    //  ask it which clocks there are.
    public class Kinetis_MCG : IBytePeripheral, IKnownSize
    {
        public Kinetis_MCG(string chip)
        {
            this.chip = chip;
            Reset();
        }

        public void Reset()
        {
            r = new byte[0x12];
            r[0] = 0x04; r[1] = 0x80; r[2] = 0; r[3] = 0; r[6] = 0x10; r[8] = 2; r[13] = 0x80;
            crystal = lockTime = switching = -1;
            source = 0; Dividers = 0x10000; HighSpeed = false;
        }

        public byte ReadByte(long o)
        {
            if(o == 6) return Status();
            if(o >= r.Length) { Bad("MCG read {0:X}", o); return 0; }
            return r[o];
        }

        public void WriteByte(long o, byte v)
        {
            if(o == 0)
            {
                if((v & 4) == 0)
                {
                    double fll = 16e6 / ((r[1] >> 4 & 3) == 0 ? 1 << (v >> 3 & 7) : 32 << (v >> 3 & 7));
                    if(fll < 31250 || fll > 39062.5) Bad("the FLL gets {0} Hz", fll);
                    if((r[1] >> 4 & 3) != 2 || (r[1] & 4) == 0) Bad("no crystal of 16 MHz in C2");
                    if(crystal < 0) crystal = 30;
                }
                if((v >> 6) == 0 && (r[5] & 0x40) != 0 && lockTime != 0) Bad("the PLL is used before it has locked");
                r[0] = v;
                switching = 5;
            }
            else if(o == 1) r[1] = v;
            else if(o == 4 || o == 5)
            {
                if((r[5] & 0x40) != 0 && source == 3) Bad("the PLL changes while it is used");
                if(o == 4 && (r[5] & 0x40) != 0) Bad("C5 changes while the PLL runs");
                if(o == 5 && (v & 0x40) != 0 && source != 2) Bad("PLLS without the crystal as the clock");
                r[o] = v;
                if(o == 5 && (v & 0x40) != 0) { lockTime = 50; CheckPLL(); }
            }
            else { Bad("MCG write {0:X}", o); return; }
            Update();
        }

        public uint Dividers
        {
            get { return dividers; }
            set { dividers = value; Update(); }
        }

        public bool HighSpeed
        {
            get { return highSpeed; }
            set
            {
                if(value && Core > 120) Bad("high-speed run entered at {0} MHz", Core);
                highSpeed = value;
                Update();
            }
        }

        public double Output
        {
            get { return source == 0 ? 20.97 : source == 1 ? 0.032 : source == 2 ? 16 : PLL; }
        }

        public double Core { get { return Output / Field(28); } }
        public double Bus { get { return chip == "kl26" ? Core / Field(16) : Output / Field(24); } }
        public double Flash { get { return chip == "kl26" ? Bus : Output / Field(16); } }

        public string Chip { get { return chip; } }

        public string Summary
        {
            get
            {
                return string.Format("core {0} MHz, bus {1} MHz, flash {2:F1} MHz, {3}{4}", Core, Bus, Flash,
                                     source == 3 ? "PLL" : source == 2 ? "crystal" : "internal",
                                     highSpeed ? ", high-speed run" : "");
            }
        }

        public event Action Changed;

        public long Size { get { return 0x1000; } }

        private double PLL
        {
            get
            {
                double x = Ref * ((r[5] & 0x1F) + (chip == "k66" ? 16 : 24));
                return chip == "k66" ? x / 2 : x;
            }
        }

        private double Ref { get { return 16.0 / ((r[4] & (chip == "k66" ? 7 : 0x1F)) + 1); } }

        private void CheckPLL()
        {
            double low = chip == "k66" ? 8 : 2, high = chip == "k66" ? 16 : 4;
            double first = chip == "k66" ? 90 : 48, last = chip == "k66" ? 180 : chip == "k64" ? 120 : 100;
            if(Ref < low || Ref > high) Bad("input of the PLL {0} MHz", Ref);
            if(PLL < first || PLL > last) Bad("output of the PLL {0} MHz", PLL);
        }

        private int Field(int bit) { return (int)(dividers >> bit & 15) + 1; }

        private byte Status()
        {
            if(crystal > 0) crystal--;
            if(lockTime > 0) lockTime--;
            if(switching > 0 && --switching == 0)
            {
                int now = r[0] >> 6;
                if(now == 2 && crystal != 0) switching = 1;      //  waits for the crystal
                else { source = now == 0 && (r[5] & 0x40) != 0 ? 3 : now; Update(); }
            }
            int s = source << 2;
            if(crystal == 0) s |= 2;
            if((r[0] & 4) != 0 || switching > 0) s |= 0x10;
            if((r[5] & 0x40) != 0 && lockTime < 45) s |= 0x20;
            if((r[5] & 0x40) != 0 && lockTime == 0) s |= 0x40;
            return (byte)s;
        }

        private void Update()
        {
            bool k66 = chip == "k66";
            double core = chip == "k20" ? 72 : chip == "kl26" ? 48 : k66 && highSpeed ? 180 : 120;
            double bus = chip == "k20" ? 50 : chip == "kl26" ? 24 : 60;
            double flash = chip == "kl26" ? 24 : k66 && highSpeed ? 28 : 25;
            if(Core > core + 0.1) Bad("the processor gets {0} MHz", Core);
            if(Bus > bus + 0.1) Bad("the buses get {0} MHz", Bus);
            if(Flash > flash + 0.1) Bad("the flash gets {0} MHz", Flash);
            if(chip != "kl26")
            {
                if(Field(24) % Field(28) != 0 || Field(16) % Field(28) != 0 || Field(16) < Field(24)
                   || Field(16) / Field(28) > 8) Bad("dividers {0:X8}", dividers);
                if(chip == "k64" && Output / Field(20) > 50.1) Bad("the FlexBus gets {0} MHz", Output / Field(20));
                if(chip == "k20" && (dividers & 0xF00000) != 0) Bad("OUTDIV3 on a chip without it");
            }
            if((dividers & 0xFFFF) != 0) Bad("reserved bits of CLKDIV1");
            var c = Changed;
            if(c != null) c();
        }

        private void Bad(string text, params object[] args)
        {
            this.Log(LogLevel.Error, "MODEL ERROR: " + text, args);
        }

        private readonly string chip;
        private byte[] r = new byte[0x12];
        private int crystal, lockTime, switching, source;
        private uint dividers = 0x10000;
        private bool highSpeed;
    }

    //  System Integration Module: dividers, clock gates, and on the KL26 the
    //  watchdog. Its second page, at 0x40048000.
    public class Kinetis_SIM : IDoubleWordPeripheral, IKnownSize
    {
        public Kinetis_SIM(Kinetis_MCG mcg) { this.mcg = mcg; Reset(); }

        public void Reset() { gates = 1; sopt2 = ports = 0; cop = 0xC; copWritten = false; }

        public uint ReadDoubleWord(long o)
        {
            switch(o)
            {
                case 0x04: return sopt2;
                case 0x38: return ports;
                case 0x3C: return gates;
                case 0x44: return mcg.Dividers;
                case 0x100: if(mcg.Chip == "kl26") return cop; break;
            }
            this.Log(LogLevel.Error, "MODEL ERROR: SIM read {0:X}", o);
            return 0;
        }

        public void WriteDoubleWord(long o, uint v)
        {
            switch(o)
            {
                case 0x04: sopt2 = v; return;
                case 0x38: ports = v; return;
                case 0x3C: gates = v; return;
                case 0x44: mcg.Dividers = v; return;
                case 0x100:
                    if(mcg.Chip != "kl26" || copWritten) break;
                    cop = v; copWritten = true;
                    return;
            }
            this.Log(LogLevel.Error, "MODEL ERROR: SIM write {0:X}", o);
        }

        public bool Stopped { get { return (cop & 0xC) == 0; } }        //  the watchdog
        public bool TimerGate { get { return (gates & 1u << 23) != 0; } }

        public long Size { get { return 0x1000; } }

        private readonly Kinetis_MCG mcg;
        private uint gates, sopt2, ports, cop;
        private bool copWritten;
    }

    //  System Mode Controller
    public class Kinetis_SMC : IBytePeripheral, IKnownSize
    {
        public Kinetis_SMC(Kinetis_MCG mcg) { this.mcg = mcg; Reset(); }

        public void Reset() { allowed = control = 0; written = false; wait = 0; }

        public byte ReadByte(long o)
        {
            switch(o)
            {
                case 0: return allowed;
                case 1: return control;
                case 3:
                    if(wait > 0 && --wait == 0) mcg.HighSpeed = true;
                    return (byte)(mcg.HighSpeed ? 0x80 : 1);
            }
            this.Log(LogLevel.Error, "MODEL ERROR: SMC read {0:X}", o);
            return 0;
        }

        public void WriteByte(long o, byte v)
        {
            if(o == 0 && !written) { allowed = v; written = true; }
            else if(o == 1)
            {
                control = v;
                if((v & 0x60) == 0x60)
                {
                    if(mcg.Chip != "k66" || (allowed & 0x80) == 0)
                        this.Log(LogLevel.Error, "MODEL ERROR: high-speed run is not allowed");
                    else wait = 10;
                }
            }
            else this.Log(LogLevel.Error, "MODEL ERROR: SMC write {0:X}", o);
        }

        public long Size { get { return 0x1000; } }

        private readonly Kinetis_MCG mcg;
        private byte allowed, control;
        private bool written;
        private int wait;
    }

    //  A few registers of 8 bits that only have to exist: oscillator, PMC
    public class Kinetis_Bytes : IBytePeripheral, IKnownSize
    {
        public Kinetis_Bytes(int first, byte value, byte clearedByOne) 
        {
            this.first = first; this.value = initial = value; mask = clearedByOne;
        }

        public void Reset() { value = initial; }

        public byte ReadByte(long o)
        {
            if(o != first) this.Log(LogLevel.Error, "MODEL ERROR: read {0:X}", o);
            return value;
        }

        public void WriteByte(long o, byte v)
        {
            if(o != first) this.Log(LogLevel.Error, "MODEL ERROR: write {0:X}", o);
            value = (byte)((value & mask & ~v) | (v & ~mask));
        }

        public byte Value { get { return value; } }

        public long Size { get { return 0x1000; } }

        private readonly int first;
        private readonly byte initial, mask;
        private byte value;
    }

    //  One register of 32 bits: SYSMPU_CESR, LMEM_PCCCR
    public class Kinetis_Word : IDoubleWordPeripheral, IKnownSize
    {
        public Kinetis_Word(uint value, uint goesOff) { this.value = initial = value; mask = goesOff; }

        public void Reset() { value = initial; }

        public uint ReadDoubleWord(long o)
        {
            if(o != 0) this.Log(LogLevel.Error, "MODEL ERROR: read {0:X}", o);
            return value;
        }

        public void WriteDoubleWord(long o, uint v)
        {
            if(o != 0) this.Log(LogLevel.Error, "MODEL ERROR: write {0:X}", o);
            value = v & ~mask;
        }

        public bool Off { get { return (value & 1) == 0; } }

        public long Size { get { return 0x1000; } }

        private readonly uint initial, mask;
        private uint value;
    }

    //  Watchdog of the K chips: each change needs two keys first
    public class Kinetis_WDOG : IWordPeripheral, IKnownSize
    {
        public Kinetis_WDOG() { Reset(); }

        public void Reset() { control = 0x1D3; keys = 0; }

        public ushort ReadWord(long o)
        {
            if(o != 0) this.Log(LogLevel.Error, "MODEL ERROR: WDOG read {0:X}", o);
            return control;
        }

        public void WriteWord(long o, ushort v)
        {
            if(o == 0xE && v == 0xC520) keys = 1;
            else if(o == 0xE && v == 0xD928 && keys == 1) keys = 2;
            else if(o == 0 && keys == 2) { control = v; keys = 0; }
            else
            {
                keys = 0;
                this.Log(LogLevel.Error, "MODEL ERROR: WDOG write {0:X} := {1:X}: the chip resets", o, v);
            }
        }

        public bool Stopped { get { return (control & 1) == 0; } }

        public long Size { get { return 0x1000; } }

        private ushort control;
        private int keys;
    }
}

namespace Antmicro.Renode.Peripherals.Timers
{
    //  Periodic Interrupt Timer. Counts the clock of the buses, whatever that
    //  is at the moment. On the KL26 both channels share interrupt 0.
    public class Kinetis_PIT : IDoubleWordPeripheral, IKnownSize, INumberedGPIOOutput
    {
        public Kinetis_PIT(IMachine machine, Miscellaneous.Kinetis_MCG mcg, Miscellaneous.Kinetis_SIM sim)
        {
            this.sim = sim;
            shared = mcg.Chip == "kl26";
            count = shared ? 2 : 4;
            var lines = new Dictionary<int, IGPIO>();
            for(int i = 0; i < count; i++)
            {
                int n = i;
                if(i == 0 || !shared) lines[i] = new GPIO();
                timer[i] = new LimitTimer(machine.ClockSource, 1000000, this, "channel" + i, uint.MaxValue,
                                          Direction.Descending, false, eventEnabled: true);
                timer[i].LimitReached += () => { flag[n] = true; timer[n].Limit = Period(n); Update(); };
            }
            Connections = lines;
            mcg.Changed += () =>
            {
                for(int i = 0; i < count; i++) timer[i].Frequency = (ulong)(mcg.Bus * 1e6 + 0.5);
            };
        }

        public uint ReadDoubleWord(long o)
        {
            if(!Accessible(o)) return 0;
            if(o == 0) return control;
            int n = (int)(o - 0x100) >> 4;
            switch(o & 0xF)
            {
                case 0: return load[n];
                case 4:
                    if(!timer[n].Enabled) this.Log(LogLevel.Error, "MODEL ERROR: CVAL of a stopped channel");
                    return (uint)timer[n].Value;
                case 8: return mode[n];
                default: return flag[n] ? 1u : 0u;
            }
        }

        public void WriteDoubleWord(long o, uint v)
        {
            if(!Accessible(o)) return;
            if(o == 0) control = v;
            else
            {
                int n = (int)(o - 0x100) >> 4;
                switch(o & 0xF)
                {
                    case 0: load[n] = v; break;
                    case 8:
                        if((control & 2) != 0) this.Log(LogLevel.Error, "MODEL ERROR: TCTRL while MDIS is set");
                        if((v & 1) != 0 && (mode[n] & 1) == 0)
                        {
                            timer[n].Limit = Period(n);
                            timer[n].Value = Period(n);
                        }
                        mode[n] = v;
                        break;
                    case 12: if((v & 1) != 0) flag[n] = false; break;
                    default: this.Log(LogLevel.Error, "MODEL ERROR: CVAL written"); break;
                }
            }
            for(int i = 0; i < count; i++) timer[i].Enabled = (mode[i] & 1) != 0 && (control & 2) == 0;
            Update();
        }

        public void Reset()
        {
            control = 6;
            for(int i = 0; i < count; i++) { timer[i].Reset(); load[i] = mode[i] = 0; flag[i] = false; }
            Update();
        }

        public IReadOnlyDictionary<int, IGPIO> Connections { get; private set; }

        public long Size { get { return 0x1000; } }

        private bool Accessible(long o)
        {
            if(!sim.TimerGate) this.Log(LogLevel.Error, "MODEL ERROR: PIT without clock: the chip faults");
            else if(o != 0 && (o < 0x100 || o >= 0x100 + 16 * count))
                this.Log(LogLevel.Error, "MODEL ERROR: PIT has no register {0:X}", o);
            else return true;
            return false;
        }

        private ulong Period(int n) { return (ulong)load[n] + (load[n] == uint.MaxValue ? 0u : 1u); }

        private void Update()
        {
            bool any = false;
            for(int i = 0; i < count; i++)
            {
                bool on = flag[i] && (mode[i] & 2) != 0;
                any |= on;
                if(!shared) Connections[i].Set(on);
            }
            if(shared) Connections[0].Set(any);
        }

        private readonly Miscellaneous.Kinetis_SIM sim;
        private readonly bool shared;
        private readonly int count;
        private uint control = 6;
        private readonly uint[] load = new uint[4], mode = new uint[4];
        private readonly bool[] flag = new bool[4];
        private readonly LimitTimer[] timer = new LimitTimer[4];
    }
}
