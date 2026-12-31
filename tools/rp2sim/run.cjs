// SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
//
// Runs an image for RP2040 or RP2350 in rp2040js or rp2350js and prints its
// console and what the chip looked like at the end, as JSON.
//
//   node run.cjs PACKAGES CHIP IMAGE.elf SECONDS END-REGEX [XOSC_MHZ]
//
// PACKAGES is the node_modules directory with the emulators. The time limit is
// simulated time.
//
// The emulators do not model what a runtime gets wrong first: which peripherals
// are in reset, whether an oscillator or a PLL runs, what feeds a clock. The
// classes below replace those units with a stricter model, made from the
// register descriptions in the datasheets. It reports as an error
//   - an access to a peripheral in reset, or a narrow write to a register,
//   - a clock whose source does not run, or that is above its limit,
//   - a multiplexer switched while its output is in use,
//   - the timer in use without its pulse per microsecond,
//   - any access to a UART: the runtime must leave them alone.
// The RP2040 starts in the second boot stage after a check of its CRC, the
// RP2350 in its boot ROM, which looks for the image definition itself.
'use strict';
const fs = require('fs');
const path = require('path');
const Module = require('module');

const [packages, chip, elf, seconds, end, crystal = '12'] = process.argv.slice(2);
const XOSC = +crystal * 1e6;
const ROSC = 6.5e6;
const is2350 = chip === 'rp2350';
const errors = new Set();
const notes = new Set();

// --- Corrections of rp2350js 2.0.1 -----------------------------------------
// - The flags of SBC and of comparisons.
// - UMLAL and SMLAL: the sum was a floating-point number and lost bits beyond
//   2**53. UMAAL was taken for UMLAL.
// - Registers of the FPU: moves, loads and stores of d0 to d15, and what an
//   interrupt saves, which was put off until its end and so got lost. No use of
//   the FPU was noted in CONTROL, so tasks shared the registers.
//   A return from a nested interrupt was a fault as long as that save was due.
// - VMAXNM, VMINNM, and what rounds to an integer, were taken for VSEL. The last
//   ones are an undefined instruction now.
// - ADR.W took the PC as it is; the processor rounds it down to a word.
// - Loads and stores of bytes and half words with acquire or release accessed a
//   word.
//
// And one of rp2040js 1.4.4: STM always writes the address back, also if the
// register is in the list. Only LDM makes that difference.
//
// Each text has to be there, so that another version is noticed.

const STM = ['            // Write back\n            if (!(registers & (1 << Rn))) {\n                this.registers[Rn] = address;\n            }\n        }\n        // STR (immediate)',
  '            this.registers[Rn] = address;\n        }\n        // STR (immediate)', 1];
const M33 = [
  ['const base = rn === 15 ? regs.pc : regs.r[rn];', 'const base = rn === 15 ? (regs.pc & ~3) >>> 0 : regs.r[rn];', 2],
  ['regs.C = a >>> 0 >= b >>> 0;', 'regs.C = a >>> 0 >= (b > 0xffffffff ? b : b >>> 0);', 2],
  ['addSubFlags(core, rnVal, imm + (regs.C ? 0 : 1), false, sBit)', 'sbc(core, rnVal, imm, sBit)', 1],
  ['addSubFlags(core, rnVal, shifted + (regs.C ? 0 : 1), false, setFlags)',
   'sbc(core, rnVal, shifted, setFlags)', 1],
  ['const sum = signedAcc + signedProd;\n        const u64 = sum < 0 ? sum + 0x10000000000000000 : sum;\n        regs.r[rdLo] = u64 & 0xffffffff;\n        regs.r[rdHi] = (u64 / 0x100000000) & 0xffffffff;',
   'accumulate(regs.r, rdHi, rdLo, hi, lo);', 1],
  ['const sum = acc + product;\n        regs.r[rdLo] = sum & 0xffffffff;\n        regs.r[rdHi] = (sum / 0x100000000) & 0xffffffff;',
   'accumulate(regs.r, rdHi, rdLo, hi, lo);', 1],
  ['if (op === 0b1110) {', `if (op === 0b1110 && op2 === 0b0110) {   // UMAAL
        const [h, l] = mul64(regs.r[rn] >>> 0, regs.r[rm] >>> 0), add = regs.r[rdHi] >>> 0;
        regs.r[rdHi] = 0;
        accumulate(regs.r, rdHi, rdLo, h, l);
        accumulate(regs.r, rdHi, rdLo, 0, add);
        return 2;
    }
    if (op === 0b1110) {`, 1],
  ['case 0x4:\n                    case 0xc:\n                        regs.r[rt] = core.chip.readUint8',
   'case 0x4:\n                    case 0x8:\n                    case 0xc:\n                        regs.r[rt] = core.chip.readUint8', 1],
  ['case 0x5:\n                    case 0xd:\n                        regs.r[rt] = core.chip.readUint16',
   'case 0x5:\n                    case 0x9:\n                    case 0xd:\n                        regs.r[rt] = core.chip.readUint16', 1],
  ['case 0x8:\n                    core.chip.writeUint8(base',
   'case 0x8:\n                case 0xc:\n                    core.chip.writeUint8(base', 1],
  ['case 0x9:\n                    core.chip.writeUint16(base',
   'case 0x9:\n                case 0xd:\n                    core.chip.writeUint16(base', 1],
];
const M33_16 = [
  ['subFlags(core, regs.r[Rdn], regs.r[Rm] + (1 - (regs.C ? 1 : 0)), !inItBlock)',
   'sbc(core, regs.r[Rdn], regs.r[Rm], !inItBlock)', 1],
];
const M33_MORE = `
function sbc(core, a, b, setFlags) {
  const f = core.regs, borrow = f.C ? 0 : 1;
  const wide = (a >>> 0) - (b >>> 0) - borrow, result = wide >>> 0;
  if (setFlags) {
    f.N = result >>> 31 !== 0;
    f.Z = result === 0;
    f.C = wide >= 0;
    f.V = (a | 0) - (b | 0) - borrow !== (result | 0);
  }
  return result;
}
function accumulate(r, high, low, h, l) {
  const sum = (r[low] >>> 0) + (l >>> 0);
  r[low] = sum >>> 0;
  r[high] = ((r[high] >>> 0) + (h >>> 0) + (sum > 0xffffffff ? 1 : 0)) >>> 0;
}
`;
const FPU = [
  ['function fpuExecute(core, hw0, hw1) {', 'function fpuOther(core, hw0, hw1) {', 1],
  ['if ((hw0 & 0xff00) === 0xfe00) {', `if ((hw0 & 0xffb0) === 0xfe80) {       // VMAXNM, VMINNM
        const a = regs.s[getSn(hw0, hw1)], b = regs.s[getSm(hw0, hw1)];
        regs.s[getSd(hw0, hw1)] = a !== a ? b : b !== b ? a : hw1 & 0x40 ? Math.min(a, b) : Math.max(a, b);
        return 1;
    }
    if ((hw0 & 0xff80) === 0xfe00) {`, 1],
];
const FPU_MORE = `
//  Moves, loads and stores by bits: a JavaScript number changes some NaN
function fpuExecute(core, hw0, hw1) {
  const wide = (hw1 & 0xf00) === 0xb00, enabled = (core.ppb().cpacr & 0xf00000) === 0xf00000;
  if (!enabled || !(wide || (hw1 & 0xf00) === 0xa00)) return fpuOther(core, hw0, hw1);
  core.flushLazyFp();                        // before the first use in a handler
  if (core.ppb().fpccr & 0x80000000) core.regs.control |= 4;             // ASPEN
  const regs = core.regs, r = regs.r, bits = new Uint32Array(regs.s.buffer);
  const load = hw0 & 0x10, rn = hw0 & 15, rt = hw1 >>> 12;
  const number = (v, x) => 2 * v + (wide ? 0 : x & 1);
  if ((hw0 & 0xff00) === 0xee00 && (hw1 & 0x10) && (hw0 & 0xe0) !== 0xe0 && !wide) {
    const n = number(rn, hw1 >>> 7);                                    // VMOV, one
    if (load) r[rt] = bits[n]; else bits[n] = r[rt];
    return 1;
  }
  if ((hw0 & 0xfe00) !== 0xec00) return fpuOther(core, hw0, hw1);
  const before = hw0 & 0x100, up = hw0 & 0x80, back = hw0 & 0x20, size = 4 * (hw1 & 0xff);
  if (!before && !up && !back) {
    const n = number(hw1 & 15, hw1 >>> 5);                              // VMOV, two
    if (load) { r[rt] = bits[n]; r[rn] = bits[n + 1]; } else { bits[n] = r[rt]; bits[n + 1] = r[rn]; }
    return 1;
  }
  const single = before && !back;                                       // VLDR, VSTR
  const base = rn === 15 ? (regs.pc & ~3) >>> 0 : rn === 13 ? regs.sp >>> 0 : r[rn];
  const end = (up ? base + size : base - size) >>> 0;
  const start = single || !up ? end : base, first = number(rt, hw0 >>> 6);
  const count = single ? (wide ? 2 : 1) : wide ? size / 4 & ~1 : size / 4;
  for (let i = 0; i < count; i++) {
    if (load) bits[first + i] = core.chip.readUint32(start + 4 * i);
    else core.chip.writeUint32(start + 4 * i, bits[first + i]);
  }
  if (back) { if (rn === 13) regs.sp = end; else r[rn] = end; }
  return 2;
}
`;
//  An interrupt saves the bits of the registers, not their values as integers
const CORE = [
  ['regs.s[i] >>> 0);', 'new Uint32Array(regs.s.buffer)[i]);', 2],
  ['regs.s[i] = this.chip', 'new Uint32Array(regs.s.buffer)[i] = this.chip', 1],
  //  The registers of an interrupted task can still wait to be saved when a
  //  second interrupt returns to the handler of the first
  ['if (hadFpFrame ? !lspact && st.fpcar === 0 : lspact) {',
   'if (hadFpFrame ? !lspact && st.fpcar === 0 : lspact && !returnToHandler) {', 1],
];
const PATCHES = {
  'rp2350js/dist/cjs/cortex-m33/core.js': [CORE, ''],
  'rp2350js/dist/cjs/cortex-m33/execute-thumb32.js': [M33, M33_MORE],
  'rp2350js/dist/cjs/cortex-m33/execute-thumb16.js': [M33_16, M33_MORE],
  'rp2350js/dist/cjs/cortex-m33/execute-fpu.js': [FPU, FPU_MORE],
  'rp2040js/dist/cjs/cortex-m0-core.js': [[STM], ''],
};
const load = Module._extensions['.js'];
Module._extensions['.js'] = (module, filename) => {
  const [corrections, more] = PATCHES[Object.keys(PATCHES).find((x) => filename.endsWith(x))] ?? [];
  if (!corrections) return load(module, filename);
  let text = fs.readFileSync(filename, 'utf8');
  for (const [wrong, right, count] of corrections) {
    if (text.split(wrong).length !== count + 1) throw Error(`another version of ${filename}: ${wrong}`);
    text = text.split(wrong).join(right);
  }
  module._compile(text + more, filename);
};

// --- The chip ---------------------------------------------------------------

const quiet = { debug() {}, info() {}, warn: (c, m) => notes.add(`${c}: ${m}`), error: (c, m) => notes.add(`${c}: ${m}`) };
let mcu, cores;
if (is2350) {
  const { RP2350 } = require(path.join(packages, 'rp2350js'));
  mcu = new RP2350({ coreArch: 'arm' });
  cores = mcu.core;
} else {
  const { RP2040, SimulationClock } = require(path.join(packages, 'rp2040js'));
  const clock = SimulationClock ? new SimulationClock()
    : new (require(path.join(packages, 'rp2040js/dist/cjs/clock/simulation-clock.js')).SimulationClock)();
  mcu = new RP2040(clock);
  cores = [mcu.core];
}
mcu.logger = quiet;
const clock = mcu.clock;
const pc = () => (cores[mcu.currentCore || 0].PC >>> 0).toString(16);
//  The boot ROM is allowed to do what it does
const watched = () => cores[mcu.currentCore || 0].PC >= 0x10000000;
const fail = (text) => { if (watched()) errors.add(`${text} (pc ${pc()})`); };

class Unit {
  constructor(name) { this.name = name; this.reg = {}; }
  read(o) { return this.reg[o] || 0; }
  write(o, v) { this.reg[o] = v; }
  readUint32(o) { return this.read(o & 0xfff) >>> 0; }
  writeUint32(o, v) { this.write(o, v >>> 0, v >>> 0); }
  writeUint32Atomic(o, v, alias) {
    const old = this.read(o);
    this.write(o, (alias === 1 ? old ^ v : alias === 2 ? old | v : alias === 3 ? old & ~v : v) >>> 0, v >>> 0);
  }
}

const ALL = is2350 ? 0x1fffffff : 0x1ffffff;
class Resets extends Unit {
  constructor() {
    super('RESETS');
    this.reg[0] = is2350 ? ALL : ALL & ~((1 << 6) | (1 << 9) | (1 << 18));
  }
  read(o) { return o === 8 ? ALL & ~this.reg[0] : super.read(o); }
  write(o, v) { if (o === 0) { this.reg[0] = v & ALL; pllSys.check(); pllUsb.check(); } else super.write(o, v); }
  held(bit) { return (this.reg[0] >>> bit) & 1; }
}

class Crystal extends Unit {
  constructor() { super('XOSC'); this.ready = Infinity; this.reg[0xc] = 0xc4; }
  get on() { return clock.nanos >= this.ready; }
  read(o) { return o === 4 ? (this.on ? 0x80001000 : 0x1000) : super.read(o); }
  write(o, v) {
    super.write(o, v);
    if (o === 0) {
      const enable = (v >>> 12) & 0xfff;
      if ((v & 0xfff) !== 0xaa0) fail('XOSC range');
      if (enable === 0xfab && this.ready === Infinity) {
        this.ready = clock.nanos + (this.reg[0xc] & 0x3fff) * 256 * 1e9 / XOSC;
      } else if (enable === 0xd1e) this.ready = Infinity;
    }
  }
}

class PLL extends Unit {
  constructor(name, bit) { super(name); this.bit = bit; this.reset(); }
  reset() { this.reg = { 0: 1, 4: 0x2d, 8: 0, 12: 0x77000 }; this.lock = Infinity; }
  check() { if (resets.held(this.bit)) this.reset(); }
  get vco() { return XOSC / (this.reg[0] & 0x3f) * (this.reg[8] & 0xfff); }
  get locked() { return clock.nanos >= this.lock; }
  get frequency() {
    if (!this.locked || this.reg[4] & 0x29) return 0;
    return this.vco / ((this.reg[12] >>> 16) & 7) / ((this.reg[12] >>> 12) & 7);
  }
  read(o) { return o === 0 ? (this.reg[0] | (this.locked ? 0x80000000 : 0)) : super.read(o); }
  write(o, v) {
    if (resets.held(this.bit)) return;
    if (this.lock !== Infinity && (o === 0 || o === 8)) fail(`${this.name}: changed while it runs`);
    super.write(o, v);
    if (o === 4) {
      if (v & 0x21) this.lock = Infinity;
      else if (this.lock === Infinity) {
        if (!crystal_.on) fail(`${this.name}: no reference clock`);
        if (this.vco < 750e6 || this.vco > 1600e6) fail(`${this.name}: VCO at ${this.vco / 1e6} MHz`);
        if (this.reg[8] < 16 || this.reg[8] > 320) fail(`${this.name}: FBDIV ${this.reg[8]}`);
        this.lock = clock.nanos + 50e3;
      }
    }
  }
}

const INT = is2350 ? 16 : 8;      // where the integer part of a divider begins
const OFF = is2350 ? { peri: 0x48, hstx: 0x54, usb: 0x60, adc: 0x6c } : { peri: 0x48, usb: 0x54, adc: 0x60, rtc: 0x6c };
class Clocks extends Unit {
  constructor() {
    super('CLOCKS');
    for (let o = 0x34; o < 0x78; o += 12) this.reg[o] = 1 << INT;
  }
  divided(f, o, bits) {
    const d = (this.reg[o] >>> 0) / 2 ** INT;
    if (Math.floor(d) === 0) fail(`divider at ${o.toString(16)} is 0`);
    return f / d;
  }
  get ref() {
    const f = [ROSC, 0, crystal_.on ? XOSC : 0, 0][this.reg[0x30] & 3];
    return this.divided(f, 0x34);
  }
  get sys() {
    if (!(this.reg[0x3c] & 1)) return this.divided(this.ref, 0x40);
    return this.divided([pllSys.frequency, pllUsb.frequency, ROSC, crystal_.on ? XOSC : 0][(this.reg[0x3c] >>> 5) & 7] || 0, 0x40);
  }
  other(name) {
    const c = this.reg[OFF[name]] || 0, aux = (c >>> 5) & 7;
    if (!(c & 0x800)) return 0;
    const f = name === 'peri' || name === 'hstx' ? (aux === 0 ? this.sys : -1) : (aux === 0 ? pllUsb.frequency : -1);
    return name === 'peri' && !is2350 ? f : this.divided(f, OFF[name] + 4);
  }
  read(o) {
    if (o === 0x38) return 1 << (this.reg[0x30] & 3);
    if (o === 0x44) return 1 << (this.reg[0x3c] & 1);
    return super.read(o);
  }
  write(o, v) {
    const old = this.reg[o] || 0;
    if (o === 0x3c && old & 1 && (old ^ v) & 0xe0) fail('clk_sys: source changed while in use');
    super.write(o, v);
    if (o === 0x30 || o === 0x34 || o === 0x3c || o === 0x40) this.update();
  }
  update() {
    const f = this.sys;
    if (!(f > 0)) { fail('clk_sys has no clock'); return; }
    const volt = is2350 ? 1.1 : regulator.volt;
    const limit = is2350 ? 150e6 : volt >= 1.15 ? 200e6 : 133e6;
    if (f > limit) fail(`clk_sys at ${f / 1e6} MHz with ${volt} V`);
    mcu.clkSys = f;
    if (is2350) for (const c of mcu.ppb.coreState) c.systickTimer.frequency = f;
    else mcu.ppb.systickTimer.frequency = f;
  }
}

class Regulator extends Unit {
  constructor() { super('VREG'); this.reg[0] = 0xb1; }
  get volt() { return 0.55 + 0.05 * ((this.reg[0] >>> 4) & 15); }
  read(o) { return o === 0 ? this.reg[0] | 0x1000 : super.read(o); }
}

class Ticks extends Unit {     // RP2350
  constructor() { super('TICKS'); }
  write(o, v) {
    if (o % 12 === 4 && this.reg[o - 4] & 1) fail('TICKS: cycles changed while running');
    super.write(o, v);
  }
  rate(n) { return this.reg[12 * n] & 1 ? clocks.ref / (this.reg[12 * n + 4] || 0) : 0; }
}

const resets = new Resets(), crystal_ = new Crystal();
const pllSys = new PLL('PLL_SYS', is2350 ? 14 : 12), pllUsb = new PLL('PLL_USB', is2350 ? 15 : 13);
const regulator = new Regulator(), ticks = new Ticks(), clocks = new Clocks();
const place = is2350
  ? { 0x40010: clocks, 0x40020: resets, 0x40048: crystal_, 0x40050: pllSys, 0x40058: pllUsb, 0x40108: ticks }
  : { 0x40008: clocks, 0x4000c: resets, 0x40024: crystal_, 0x40028: pllSys, 0x4002c: pllUsb, 0x40064: regulator };
for (const [k, unit] of Object.entries(place)) mcu.peripherals[k] = unit;

const TIMER = is2350 ? 0x400b0 : 0x40054, TIMER_BIT = is2350 ? 23 : 21;
let watchdogTick = 0;                      // RP2040: the tick is in the watchdog
const timerRate = () => resets.held(TIMER_BIT) ? 0 : is2350 ? ticks.rate(2)
  : watchdogTick & 0x200 ? clocks.ref / (watchdogTick & 0x1ff) : 0;
const UARTS = is2350 ? [0x40070, 0x40078] : [0x40034, 0x40038];
const reset_bits = is2350
  ? { 0x40028: 6, 0x40030: 7, 0x40038: 9, 0x40040: 10, 0x40050: 14, 0x40058: 15, 0x400b0: 23, 0x400b8: 24 }
  : { 0x40014: 5, 0x40018: 6, 0x4001c: 8, 0x40020: 9, 0x40028: 12, 0x4002c: 13, 0x40054: 21 };

const COUNT = 0x28;
function access(address, offset) {
  const unit = (address >>> 14) << 2;
  if (UARTS.includes(unit)) fail('UART used');
  if (unit in reset_bits && resets.held(reset_bits[unit])) fail(`${address.toString(16)} is in reset`);
  if (unit === TIMER && offset === COUNT && Math.abs(timerRate() - 1e6) > 1) {
    fail(`the timer counts at ${timerRate()} Hz`);
  }
}
const read = mcu.readUint32.bind(mcu), write = mcu.writeUint32.bind(mcu);
const peripheral = (a) => a >= 0x40000000 && a < 0x50200000;
mcu.readUint32 = (a) => { a >>>= 0; if (peripheral(a)) access(a, a & 0xfff); return read(a); };
mcu.writeUint32 = (a, v) => {
  a >>>= 0;
  if (peripheral(a)) access(a, a & 0xfff);
  if (!is2350 && (a & ~0x3000) >>> 0 === 0x4005802c) watchdogTick = v;
  return write(a, v);
};
for (const name of ['writeUint8', 'writeUint16']) {
  const narrow = mcu[name].bind(mcu);
  //  The processor of the RP2350 has byte access to its own registers
  mcu[name] = (a, v) => {
    a >>>= 0;
    if (peripheral(a) || (a >= 0xe0000000 && !is2350)) fail(`narrow write to ${a.toString(16)}`);
    return narrow(a, v);
  };
}

// --- More corrections of the emulators ---------------------------------------

{
  const p = mcu.ppb;
  if (is2350) {
    //  SysTick is at the wrong offset, priorities show bits the chip does not
    //  have, and the stack pointers are read from stale copies
    const w = p.writeUint32ViaCore.bind(p), r = p.readUint32ViaCore.bind(p);
    const m = (o) => (o >= 0xe010 && o <= 0xe01c ? o + 0x10 : o);
    const actlr = [0, 0];
    p.readUint32ViaCore = (o, c) => {
      if (o === 0xe008) return actlr[c];
      const v = r(m(o), c);
      return (o >= 0xe400 && o < 0xe434) || o === 0xed20 ? (v & 0xf0f0f0f0) >>> 0 : v;
    };
    p.writeUint32ViaCore = (o, v, c) => {
      if (o === 0xe008) { actlr[c] = v >>> 0; return; }
      const t = p.coreState[c].systickTimer;
      if (o === 0xe010 && v & 1 && !t.enable && t.counter === 0) t.set(p.coreState[c].systickReload);
      w(m(o), v, c);
    };
    for (const state of p.coreState) state.fpccr = 0xc0000000;   // was 0 after a reset
    for (const c of cores) {
      const g = c.regs, bank = { msp: g.msp, psp: g.psp };
      const active = () => (g.activeSpIsPsp() ? 'psp' : 'msp');
      for (const n of ['msp', 'psp']) {
        Object.defineProperty(g, n, {
          get: () => (active() === n ? g.r[13] : bank[n]) >>> 0,
          set: (v) => { bank[n] = v; if (active() === n) g.r[13] = v; },
        });
      }
      g.syncSpToBanked = () => { bank[active()] = g.r[13]; };
      g.syncSpFromBanked = () => { g.r[13] = bank[active()]; };
    }
  } else {
    const w = p.writeUint32.bind(p);
    p.writeUint32 = (o, v) => {
      const t = p.systickTimer;
      if (o === 0x10 && v & 1 && !t.enable && t.counter === 0) t.set(p.systickReload);
      w(o, v);
    };
  }
}

// --- The image ---------------------------------------------------------------

const b = fs.readFileSync(elf);
const u32 = (o) => b.readUInt32LE(o), u16 = (o) => b.readUInt16LE(o);
mcu.flash.fill(0xff);
for (let i = 0, p = u32(28); i < u16(44); i++, p += u16(42)) {
  if (u32(p) === 1 && u32(p + 16)) mcu.flash.set(b.subarray(u32(p + 4), u32(p + 4) + u32(p + 16)), u32(p + 12) - 0x10000000);
}
let block;
for (let i = 0; i < u16(48); i++) {
  const s = u32(32) + i * u16(46);
  if (u32(s + 4) !== 2) continue;
  const names = u32(u32(32) + u32(s + 24) * u16(46) + 16);
  for (let q = u32(s + 16); q < u32(s + 16) + u32(s + 20); q += 16) {
    const n = names + u32(q);
    if (b.toString('latin1', n, n + 12) === '_SEGGER_RTT\0') block = u32(q + 4);
  }
}

if (!is2350) {
  //  What the boot ROM does with the first 256 bytes
  let crc = 0xffffffff;
  for (let i = 0; i < 252; i++) {
    crc ^= mcu.flash[i] << 24;
    for (let k = 0; k < 8; k++) crc = crc & 0x80000000 ? (crc << 1) ^ 0x04c11db7 : crc << 1;
  }
  const stored = Buffer.from(mcu.flash.subarray(252, 256)).readUInt32LE(0);
  if (crc >>> 0 !== stored) errors.add('the CRC of the second boot stage is wrong');
  const base = 0x20041f00;
  for (let i = 0; i < 256; i++) mcu.sram[base - 0x20000000 + i] = mcu.flash[i];
  cores[0].SP = base;
  cores[0].LR = 0;
  cores[0].PC = base;
  mcu.clkSys = ROSC;
  mcu.ppb.systickTimer.frequency = ROSC;
}

// --- Running it --------------------------------------------------------------

const ram = new DataView(mcu.sram.buffer, mcu.sram.byteOffset);
const word = (a) => ram.getUint32(a - 0x20000000, true);
let text = '', readOffset = 0;
function poll() {
  if (Buffer.from(mcu.sram.subarray(block - 0x20000000, block - 0x20000000 + 10)).toString('latin1') !== 'SEGGER RTT') return;
  const buffer = word(block + 28), size = word(block + 32), to = word(block + 36);
  while (readOffset !== to) {
    text += String.fromCharCode(mcu.sram[buffer - 0x20000000 + readOffset]);
    readOffset = (readOffset + 1) % size;
  }
}

//  WFI with PRIMASK set: a pending interrupt ends it, and is taken when the mask
//  is cleared. rp2350js would sleep for ever, rp2040js takes it at once.
for (const c of cores.filter(Boolean)) {
  const check = c.checkForInterrupts.bind(c);
  c.checkForInterrupts = () => {
    if (!c.waiting || !(is2350 ? c.regs.primask : c.PM)) return check();
    const s = is2350 ? c.ppb() : c;
    const irq = is2350
      ? (s.nvicPending[0] & s.nvicEnabled[0]) | (s.nvicPending[1] & s.nvicEnabled[1])
      : c.pendingInterrupts & c.enabledInterrupts;
    if (irq || s.pendingNMI || s.pendingSystick || s.pendingPendSV) c.waiting = false;
    return false;
  };
}

const finished = new RegExp(end, 'm');
let started = 0, stopped = '';
try {
  for (let n = 1; clock.nanos < +seconds * 1e9; n++) {
    const c = cores[0];
    //  Also for an interrupt that came before WFI, while the mask was set
    if (c.waiting && c.checkForInterrupts()) c.waiting = false;
    if (c.waiting && (!cores[1] || cores[1].waiting)) {
      const next = clock.nanosToNextAlarm;
      clock.tick(next > 0 ? next : 1000);
      if (c.waiting && c.checkForInterrupts()) c.waiting = false;
    }
    mcu.currentCore = 0;
    const before = c.waiting;
    const cycles = c.waiting && !is2350 ? 0 : c.executeInstruction();
    if (!before && cycles) clock.tick(cycles * 1e9 / mcu.clkSys);
    if (cores[1]) {
      if (cores[1].waiting) cores[1].cycles = c.cycles;
      mcu.currentCore = 1;
      while (cores[1].cycles < c.cycles && !cores[1].waiting) cores[1].executeInstruction();
      mcu.currentCore = 0;
    }
    if (!started && c.PC >= 0x10000000 && c.PC < 0x20000000) started = clock.nanos;
    if (n % 4096 === 0) {
      poll();
      if (finished.test(text)) break;
    }
  }
  poll();
} catch (e) {
  stopped = `${e.message} (pc ${pc()})`;
}

const MHz = (f) => +(f / 1e6).toFixed(6);
const state = { sys: MHz(clocks.sys), ref: MHz(clocks.ref), timer: MHz(timerRate()) };
for (const name of Object.keys(OFF)) state[name] = MHz(clocks.other(name));
console.log(JSON.stringify({
  console: text, clocks: state, errors: [...errors], stopped, notes: [...notes].slice(0, 40),
  pc: pc(), nanos: Math.round(clock.nanos), started: Math.round(started),
}));
