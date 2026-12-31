//  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
//
//  The real-time counter (RTC) of the nRF52 for Renode. The one of Renode
//  stops when its 24 bits are full, after 512 s; that of the chip goes on
//  with 0. This model is strict instead of complete: it logs "MODEL ERROR" when
//  the program does what the chip would not do as expected. tools/simulate.py
//  fails a test whose log has such a line.
//
//  Facts: nRF52840 Product Specification, chapter "RTC - Real-time counter".
using Antmicro.Renode.Core;
using Antmicro.Renode.Logging;
using Antmicro.Renode.Peripherals;
using Antmicro.Renode.Peripherals.Bus;
using Antmicro.Renode.Peripherals.Timers;

namespace Antmicro.Renode.Peripherals.Timers
{
    //  With compare register 0 only, which is all that the runtime uses
    public class NRF52_RTC : IDoubleWordPeripheral, IKnownSize
    {
        public NRF52_RTC(IMachine machine)
        {
            this.machine = machine;
            IRQ = new GPIO();
            timer = new ComparingTimer(machine.ClockSource, 32768, this, "compare0", Never,
                                       eventEnabled: true, compare: Wrap);
            timer.CompareReached += () =>
            {
                timer.Compare = timer.Value + Wrap;
                if(missed) missed = false;
                else reached = true;
                Update();
            };
        }

        public void Reset() { reached = missed = running = false; enabled = compare = 0; timer.Reset(); Update(); }

        public uint ReadDoubleWord(long o)
        {
            switch(o)
            {
                case 0x140: return reached ? 1u : 0u;
                case 0x304:
                case 0x308: return enabled;
                case 0x504: return Counter;
                case 0x508: return 0;
                case 0x540: return compare;
            }
            Bad("read", o);
            return 0;
        }

        public void WriteDoubleWord(long o, uint v)
        {
            switch(o)
            {
                case 0x000:
                    if(v != 1) { Bad("TASKS_START =", v); break; }
                    //  LFCLKSTAT.STATE: without this clock no register is valid
                    if((machine.SystemBus.ReadDoubleWord(0x40000418) & 0x10000) == 0) Bad("start without LFCLK", 0);
                    timer.Enabled = running = true;
                    break;
                case 0x004: if(v == 1) timer.Enabled = running = false; break;
                case 0x008: if(v == 1) { timer.Value = 0; Expect(); } break;
                case 0x140: reached = v != 0; break;
                case 0x304: enabled |= v; if((v & ~Compare0) != 0) Bad("INTENSET =", v); break;
                case 0x308: enabled &= ~v; break;
                case 0x348: break;                  //  EVTENCLR: events for PPI only
                case 0x508: if(running || v != 0) Bad("PRESCALER =", v); break;
                case 0x540:
                    if(v >= Wrap) Bad("CC[0] =", v);
                    compare = v & (uint)(Wrap - 1);
                    Expect();
                    //  One count ahead is too late to be noticed: the chip
                    //  promises the event only from two counts on
                    missed = running && timer.Compare - timer.Value == 1;
                    break;
                default: Bad("write", o); break;
            }
            Update();
        }

        public GPIO IRQ { get; private set; }

        public long Size { get { return 0x1000; } }

        private uint Counter { get { return (uint)(timer.Value % Wrap); } }

        //  The next time at which the counter changes to the compare value
        private void Expect()
        {
            ulong distance = (compare + Wrap - Counter) % Wrap;
            timer.Compare = timer.Value + (distance == 0 ? Wrap : distance);
        }

        private void Bad(string text, long value) { this.Log(LogLevel.Error, "MODEL ERROR: RTC: {0} {1:X}", text, value); }

        private void Update() { IRQ.Set(reached && (enabled & Compare0) != 0); }

        //  The timer of Renode does not go on after a compare value at its limit,
        //  so it counts for a year, and the 24 bits are made here
        private const ulong Wrap = 1UL << 24, Never = 1UL << 40;
        private const uint Compare0 = 1 << 16;
        private readonly IMachine machine;
        private readonly ComparingTimer timer;
        private uint enabled, compare;
        private bool reached, missed, running;
    }
}
