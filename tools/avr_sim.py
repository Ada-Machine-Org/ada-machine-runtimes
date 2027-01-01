#!/usr/bin/env python3
"""A simulator of the AVR processors, for all devices of devices.json.

    avr_sim.py --device MCU ELF [--seconds N] [--mhz N]

runs the image and prints what it wrote to the console. QEMU and simavr have
only some of the ATmega and ATtiny, and none with a processor of the types
avrxmega3 (tinyAVR 0/1/2, megaAVR-0) and avrtiny. This one has the processor,
the memory, the 16-bit timers and the reset by watchdog or software; no
other parts of the chip. It is strict, so that it finds what a real chip would
hide: an instruction that the processor does not have, or an access outside the
memory, stops the program with a message.

Cycles are counted roughly (no penalty for taken branches).
"""
import argparse
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C, Z, N, V, S, H, T, I = range(8)
WDE = 0x08


class Stop(Exception):
    pass


def read_elf(path):
    """-> segments [(physical address, bytes)], symbols {name: value}"""
    data = open(path, 'rb').read()
    assert data[:6] == b'\x7fELF\x01\x01', 'not a 32-bit ELF file'
    phoff, shoff = struct.unpack_from('<II', data, 28)
    phsize, phnum, shsize, shnum = struct.unpack_from('<HHHH', data, 42)
    segments = []
    for i in range(phnum):
        kind, off, _, phys, size = struct.unpack_from('<IIIII', data, phoff + i * phsize)
        if kind == 1 and size:
            segments.append((phys, data[off:off + size]))
    symbols = {}
    sections = [struct.unpack_from('<10I', data, shoff + i * shsize) for i in range(shnum)]
    for s in sections:
        if s[1] == 2:
            names = sections[s[6]][4]
            for off in range(s[4], s[4] + s[5], 16):
                name, value = struct.unpack_from('<II', data, off)
                end = data.index(b'\0', names + name)
                symbols[data[names + name:end].decode()] = value
    return segments, symbols


class Timer:
    """A free-running 16-bit counter with two compare registers"""

    def __init__(self, cpu, name, regs, vectors):
        self.cpu, self.name = cpu, name
        self.tca = name.startswith('TCA')
        self.regs = regs
        self.match = regs['bit']
        self.over = 1 if self.tca or self.match == 2 else 4
        self.divider = 0
        self.count, self.since = 0, 0
        self.compare, self.second, self.mask, self.flags = 0, 0, 0, 0
        self.temp = 0
        #  ATmega64 and 128 have the second register before the first
        backwards = not self.tca and self.match == 16
        self.match2 = self.match // 2 if backwards else self.match * 2
        self.vector = {self.match: regs['vector'], self.match2: regs['vector'] + 1}
        for n in (f'TIMER{name[5:]}_OVF', f'{name}_OVF'):
            if n in vectors:
                self.vector[self.over] = vectors[n]
        self.addresses = {}
        for reg in ('control_b' if not self.tca else 'control_a', 'mask', 'flags'):
            self.addresses[regs[reg]] = reg
        for reg in ('count', 'compare'):
            self.addresses[regs[reg]] = reg + '_low'
            self.addresses[regs[reg] + 1] = reg + '_high'
        second = regs['compare'] + (-2 if backwards else 2)
        self.addresses[second], self.addresses[second + 1] = 'second_low', 'second_high'

    def sync(self):
        now = self.cpu.clock
        if not self.divider:
            self.since = now
            return
        ticks = (now - self.since) // self.divider
        if ticks:
            if (self.compare - self.count) % 65536 < ticks:
                self.flags |= self.match
            if (self.second - self.count) % 65536 < ticks:
                self.flags |= self.match2
            if self.count + ticks > 65535:
                self.flags |= self.over
            self.count = (self.count + ticks) % 65536
            self.since += ticks * self.divider

    def next_event(self):
        if not self.divider:
            return None
        ticks = 1 + min((self.compare - self.count) % 65536,
                        (self.second - self.count) % 65536, 65535 - self.count)
        return self.since + ticks * self.divider

    def read(self, address):
        self.sync()
        reg = self.addresses[address]
        if reg in ('count_low', 'compare_low', 'second_low'):
            value = getattr(self, reg[:-4])
            if reg == 'count_low':
                self.temp = value >> 8
            return value & 255
        if reg == 'count_high':
            return self.temp
        if reg in ('compare_high', 'second_high'):
            return getattr(self, reg[:-5]) >> 8
        if reg == 'mask' or reg == 'flags':
            return getattr(self, reg)
        return self.control

    control = 0

    def write(self, address, value):
        self.sync()
        reg = self.addresses[address]
        if reg == 'mask':
            self.mask = value
        elif reg == 'flags':
            self.flags &= ~value
        elif reg.startswith('control'):
            self.control = value
            if self.tca:
                self.divider = [1, 2, 4, 8, 16, 64, 256, 1024][value >> 1 & 7] if value & 1 else 0
            else:
                assert value & 0xf8 == 0, f'{self.name}: only the normal mode is simulated'
                self.divider = [0, 1, 8, 64, 256, 1024][value & 7]
            self.since = self.cpu.clock
        else:
            #  The first byte waits in TEMP: the high one of a classic AVR, the
            #  low one of the newer ones
            name, part = reg.split('_')
            if (part == 'low') == self.tca:
                self.temp = value
            else:
                setattr(self, name, self.temp | value << 8 if self.tca else self.temp << 8 | value)
        self.cpu.event = 0

    def pending(self):
        active = self.flags & self.mask
        return [v for bit, v in self.vector.items() if active & bit]

    def acknowledge(self, vector):
        #  The flags of a classic timer are cleared by the call of the handler
        if not self.tca:
            for bit, v in self.vector.items():
                if v == vector:
                    self.flags &= ~bit


class Avr:
    def __init__(self, device, elf, table=None):
        table = table or json.load(open(f'{ROOT}/rts_support_avr/devices.json'))
        d = self.device = table[device]
        self.arch = d['arch']
        self.tiny = self.arch == 'avrtiny'
        self.new = self.arch == 'avrxmega3'
        self.offset = 0 if self.tiny or self.new else 0x20
        self.has_mul = self.arch in ('avr4', 'avr5', 'avr51', 'avr6', 'avrxmega3')
        self.has_movw = self.arch not in ('avr2', 'avr31', 'avrtiny')
        self.has_jmp = self.arch in ('avr31', 'avr35', 'avr5', 'avr51', 'avr6', 'avrxmega3')
        self.has_elpm = d['flash'] > 65536
        self.wide = self.arch == 'avr6'          # a return address has 3 bytes
        segments, self.symbols = read_elf(elf)
        self.flash = bytearray(b'\xff' * d['flash'])
        for address, part in segments:
            if address + len(part) > len(self.flash):
                raise Stop(f'the image does not fit: {address + len(part)} bytes')
            self.flash[address:address + len(part)] = part
        self.words = struct.unpack(f'<{len(self.flash) // 2}H', self.flash)
        self.ram_start, self.ram_end = d['ram_start'], d['ram_start'] + d['ram']
        self.window = d['flash_window'] or 0x10000
        self.window_end = min(self.window + d['flash'], 0x10000)
        self.memory = bytearray(0x10000)
        self.ops = [None] * len(self.words)
        self.cost = [1] * len(self.words)
        self.resets = 0
        self.timers = []
        self.clock = 0
        self.reset(first=True)

    def reset(self, first=False, cause=1):
        self.r = getattr(self, 'r', [0] * 32)
        self.f = getattr(self, 'f', [0] * 8)
        self.f[:] = [0] * 8
        d = self.device
        for a in range(self.ram_start):
            self.memory[a] = 0
        self.memory[d['reset_flags']] = cause
        if self.new:
            self.memory[0x1282] = 2             # fuse OSCCFG: 20 MHz
        self.sp = self.ram_end - 1
        self.pc = 0
        self.eind = self.rampz = self.level = 0
        self.watchdog = None
        self.unlocked = -100
        self.timers = [Timer(self, n, t, d['interrupts']) for n, t in d.get('timers', {}).items()]
        self.io = {}
        for t in self.timers:
            for a in t.addresses:
                self.io.setdefault(a, []).append(t)
        self.event = 0
        if not first:
            self.resets += 1

    #  Data space

    def load(self, a):
        a &= 0xffff
        if self.ram_start <= a < self.ram_end:
            return self.memory[a]
        if a < self.offset:
            return self.r[a]
        if self.window <= a < self.window_end:
            return self.flash[a - self.window]
        if a >= self.ram_start:
            raise Stop(f'load from {a:#x}, outside of the memory')
        return self.in_(a)

    def store(self, a, v):
        a &= 0xffff
        if self.ram_start <= a < self.ram_end:
            self.memory[a] = v
        elif a < self.offset:
            self.r[a] = v
        elif a >= self.ram_start:
            raise Stop(f'store to {a:#x}, outside of the memory')
        else:
            self.out(a, v)

    def in_(self, a):
        io = a - self.offset
        if io == 0x3f:
            return sum(b << n for n, b in enumerate(self.f))
        if io == 0x3d:
            return self.sp & 255
        if io == 0x3e:
            return self.sp >> 8
        if io == 0x3c and self.wide:
            return self.eind
        if io == 0x3b and self.has_elpm:
            return self.rampz
        if a in self.io:
            value = 0
            for t in self.io[a]:
                value |= t.read(a)
            return value
        return self.memory[a]

    def out(self, a, v):
        io = a - self.offset
        d = self.device
        if io == 0x3f:
            for n in range(8):
                self.f[n] = v >> n & 1
            self.event = 0
        elif io == 0x3d:
            self.sp = self.sp & 0xff00 | v
        elif io == 0x3e:
            if 'sph' not in d and v:
                raise Stop('this device has no SPH')
            self.sp = self.sp & 255 | v << 8
        elif io == 0x3c and self.wide:
            self.eind = v
        elif io == 0x3b and self.has_elpm:
            self.rampz = v
        elif a in self.io:
            for t in self.io[a]:
                t.write(a, v)
        elif a == d.get('ccp'):
            if v != 0xd8:
                raise Stop('wrong value for CCP')
            self.unlocked = self.clock
        elif self.new and a == d['reset_flags']:
            self.memory[a] &= ~v
        elif self.new and a == 0x61:
            if self.clock - self.unlocked > 4:
                raise Stop('CLKCTRL.MCLKCTRLB without CCP')
            self.memory[a] = v
        elif a == d.get('software_reset') and v & 1:
            if self.clock - self.unlocked > 4:
                raise Stop('software reset without CCP')
            self.reset(cause=0x10)
            self.jumped = 0
        elif not self.new and a == d.get('wdt'):
            now = self.clock - self.unlocked <= 4
            if 'ccp' not in d and d['wdt_change'] and v & d['wdt_change'] and v & WDE:
                self.unlocked = self.clock
            if v & WDE:
                self.memory[a] = v
                self.watchdog = self.clock + 250000
                self.event = 0
            elif self.memory[a] & WDE and (now or 'ccp' not in d and not d['wdt_change']):
                if self.memory[d['reset_flags']] & 8:
                    raise Stop('WDE cannot be cleared while WDRF is set')
                self.memory[a] = v
                self.watchdog = None
        else:
            self.memory[a] = v

    def push(self, v):
        sp = self.sp
        if not self.ram_start <= sp < self.ram_end:
            raise Stop(f'the stack left the memory: {sp:#x}')
        self.memory[sp] = v
        self.sp = sp - 1

    def pop(self):
        self.sp += 1
        if not self.ram_start <= self.sp < self.ram_end:
            raise Stop(f'the stack left the memory: {self.sp:#x}')
        return self.memory[self.sp]

    def push_pc(self, pc):
        self.push(pc & 255)
        self.push(pc >> 8 & 255)
        if self.wide:
            self.push(pc >> 16)

    def pop_pc(self):
        pc = self.pop() << 16 if self.wide else 0
        pc |= self.pop() << 8
        return pc | self.pop()

    #  Interrupts and time

    def attend(self):
        """Something may have happened -> the next address"""
        pc = self.pc
        if self.watchdog is not None and self.clock >= self.watchdog:
            self.reset(cause=8)
            self.memory[self.device['wdt']] = WDE if self.device.get('wdt_survives') else 0
            self.watchdog = self.clock + 250000 if self.device.get('wdt_survives') else None
            return 0
        found = []
        for t in self.timers:
            t.sync()
            found += [(v, t) for v in t.pending()]
        if found and self.f[I] and not self.level:
            vector, timer = min(found, key=lambda x: x[0])
            timer.acknowledge(vector)
            self.push_pc(pc)
            if self.new:
                self.level = 1          # the next interrupt waits for RETI
            else:
                self.f[I] = 0
            pc = vector * self.device['vector_size'] // 2
        times = [t.next_event() for t in self.timers if t.divider]
        if self.watchdog is not None:
            times.append(self.watchdog)
        self.event = min(times) if times else 1 << 62
        if found and self.f[I] and not self.level:
            self.event = 0
        return pc

    def run(self, cycles):
        """Runs for that many cycles; False if the program cannot go on"""
        end = self.clock + cycles
        ops, cost = self.ops, self.cost
        pc = self.pc
        while self.clock < end:
            op = ops[pc] if pc < len(ops) else None
            if op is None:
                if pc >= len(ops):
                    raise Stop(f'jump to {pc * 2:#x}, outside of the flash')
                self.pc = pc
                op = ops[pc] = self.decode(pc)
            self.jumped = None
            self.clock += cost[pc]
            new = op()
            if self.jumped is not None:
                new = self.jumped
            if new == pc and self.watchdog is None and \
                    (not self.f[I] or not any(t.divider for t in self.timers)):
                self.pc = pc
                return False
            pc = new
            if self.clock >= self.event:
                self.pc = pc
                pc = self.attend()
        self.pc = pc
        return True

    #  Instructions: decode returns a function that executes the instruction and
    #  returns the address of the next one

    def decode(self, pc):
        w = self.words[pc]
        r, f = self.r, self.f
        nxt = pc + 1
        size = lambda at: 2 if at < len(self.words) and (
            self.words[at] & 0xfe0e in (0x940c, 0x940e)
            or not self.tiny and self.words[at] & 0xfc0f == 0x9000) else 1
        d5 = w >> 4 & 31
        r5 = w & 15 | w >> 5 & 16
        d4 = 16 + (w >> 4 & 15)
        k8 = w & 15 | w >> 4 & 0xf0

        def refuse(why='this device has no such instruction'):
            raise Stop(f'{why}: {w:#06x} at {pc * 2:#x}')

        def reg(*numbers):
            if self.tiny and min(numbers) < 16:
                refuse('a register that this device does not have')

        def logic(v):
            f[N] = f[S] = v >> 7
            f[V] = 0
            f[Z] = int(v == 0)
            return v

        def add(a, b, c):
            v = a + b + c
            q = v & 255
            f[C] = v >> 8
            f[H] = (a & 15) + (b & 15) + c >> 4
            f[N] = q >> 7
            f[V] = ((a ^ q) & (b ^ q)) >> 7
            f[S] = f[N] ^ f[V]
            f[Z] = int(q == 0)
            return q

        def sub(a, b, c=0, keep=False):
            v = a - b - c
            q = v & 255
            f[C] = int(v < 0)
            f[H] = int((a & 15) - (b & 15) - c < 0)
            f[N] = q >> 7
            f[V] = ((a ^ b) & (a ^ q)) >> 7
            f[S] = f[N] ^ f[V]
            f[Z] = int(q == 0) & (f[Z] if keep else 1)
            return q

        top = w >> 12
        op6 = w >> 10

        if w == 0:
            return lambda: nxt
        if w >> 8 == 0x01:                                   # movw
            if not self.has_movw:
                refuse()
            d, s = (w >> 4 & 15) * 2, (w & 15) * 2

            def op():
                r[d], r[d + 1] = r[s], r[s + 1]
                return nxt
            return op
        if w >> 8 in (0x02, 0x03):                           # muls, mulsu, fmul*
            if not self.has_mul:
                refuse()
            self.cost[pc] = 2
            if w >> 8 == 2:
                d, s, signed, fraction = 16 + (w >> 4 & 15), 16 + (w & 15), (1, 1), 0
            else:
                d, s = 16 + (w >> 4 & 7), 16 + (w & 7)
                signed, fraction = {0x00: ((1, 0), 0), 0x08: ((0, 0), 1),
                                    0x80: ((1, 1), 1), 0x88: ((1, 0), 1)}[w & 0x88]

            def op():
                a, b = r[d], r[s]
                a -= 256 if signed[0] and a > 127 else 0
                b -= 256 if signed[1] and b > 127 else 0
                v = a * b & 0xffff
                f[C] = v >> 15
                v = v << fraction & 0xffff
                f[Z] = int(v == 0)
                r[0], r[1] = v & 255, v >> 8
                return nxt
            return op
        if op6 in (0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b):
            reg(d5, r5)
            if op6 == 0x01:                                  # cpc
                def op():
                    sub(r[d5], r[r5], f[C], True)
                    return nxt
            elif op6 == 0x02:                                # sbc
                def op():
                    r[d5] = sub(r[d5], r[r5], f[C], True)
                    return nxt
            elif op6 == 0x03:                                # add
                def op():
                    r[d5] = add(r[d5], r[r5], 0)
                    return nxt
            elif op6 == 0x04:                                # cpse
                def op():
                    return nxt + size(nxt) if r[d5] == r[r5] else nxt
            elif op6 == 0x05:                                # cp
                def op():
                    sub(r[d5], r[r5])
                    return nxt
            elif op6 == 0x06:                                # sub
                def op():
                    r[d5] = sub(r[d5], r[r5])
                    return nxt
            elif op6 == 0x07:                                # adc
                def op():
                    r[d5] = add(r[d5], r[r5], f[C])
                    return nxt
            elif op6 == 0x08:                                # and
                def op():
                    r[d5] = logic(r[d5] & r[r5])
                    return nxt
            elif op6 == 0x09:                                # eor
                def op():
                    r[d5] = logic(r[d5] ^ r[r5])
                    return nxt
            elif op6 == 0x0a:                                # or
                def op():
                    r[d5] = logic(r[d5] | r[r5])
                    return nxt
            else:                                            # mov
                def op():
                    r[d5] = r[r5]
                    return nxt
            return op
        if top == 3:                                         # cpi
            def op():
                sub(r[d4], k8)
                return nxt
            return op
        if top == 4:                                         # sbci
            def op():
                r[d4] = sub(r[d4], k8, f[C], True)
                return nxt
            return op
        if top == 5:                                         # subi
            def op():
                r[d4] = sub(r[d4], k8)
                return nxt
            return op
        if top == 6:                                         # ori
            def op():
                r[d4] = logic(r[d4] | k8)
                return nxt
            return op
        if top == 7:                                         # andi
            def op():
                r[d4] = logic(r[d4] & k8)
                return nxt
            return op
        if top == 14:                                        # ldi
            def op():
                r[d4] = k8
                return nxt
            return op
        if self.tiny and top == 10:                          # lds, sts of 16 bits
            k = w & 15 | w >> 5 & 0x30 | w >> 2 & 0x40
            a = k | (~k << 1 & 0x80)

            def lds():
                r[d4] = self.load(a)
                return nxt

            def sts():
                self.store(a, r[d4])
                return nxt
            return sts if w & 0x800 else lds
        if w & 0xd000 == 0x8000:                             # ldd, std
            q = w & 7 | w >> 7 & 0x18 | w >> 8 & 0x20
            if self.tiny and q:
                refuse()
            reg(d5)
            p = 28 if w & 8 else 30
            self.cost[pc] = 2

            def ldd():
                r[d5] = self.load((r[p] | r[p + 1] << 8) + q)
                return nxt

            def std():
                self.store((r[p] | r[p + 1] << 8) + q, r[d5])
                return nxt
            return std if w & 0x200 else ldd
        if w & 0xfc00 == 0x9000:
            store = w & 0x200
            mode = w & 15
            reg(d5)
            self.cost[pc] = 2
            if mode == 0:                                    # lds, sts
                if self.tiny:
                    refuse()
                a = self.words[pc + 1]
                far = pc + 2

                def lds():
                    r[d5] = self.load(a)
                    return far

                def sts():
                    self.store(a, r[d5])
                    return far
                return sts if store else lds
            if mode == 15:                                   # pop, push
                def pop():
                    r[d5] = self.pop()
                    return nxt

                def push():
                    self.push(r[d5])
                    return nxt
                return push if store else pop
            if mode in (1, 2, 9, 10, 12, 13, 14):            # ld, st
                p = {0: 30, 2: 28, 3: 26}[mode >> 2]
                before, after = int(mode & 3 == 2), int(mode & 3 == 1)
                if mode in (12, 13, 14):
                    before, after = int(mode == 14), int(mode == 13)

                def move():
                    a = (r[p] | r[p + 1] << 8) - before & 0xffff
                    if store:
                        self.store(a, r[d5])
                    else:
                        v = self.load(a)
                    if before or after:
                        b = a + after & 0xffff
                        r[p], r[p + 1] = b & 255, b >> 8
                    if not store:
                        r[d5] = v
                    return nxt
                return move
            if not store and mode in (4, 5, 6, 7):           # lpm, elpm
                far = mode & 2
                if self.tiny or not self.has_movw or far and not self.has_elpm:
                    refuse()
                self.cost[pc] = 3
                return self.program_load(d5, mode & 1, far, nxt)
            refuse()
        if w >> 9 == 0x4a:
            low = w & 15
            if low < 8 and low != 4 or low == 10:
                reg(d5)
                if low == 0:                                 # com
                    def op():
                        r[d5] = logic(r[d5] ^ 255)
                        f[C] = 1
                        return nxt
                elif low == 1:                               # neg
                    def op():
                        a = r[d5]
                        r[d5] = sub(0, a)
                        return nxt
                elif low == 2:                               # swap
                    def op():
                        r[d5] = r[d5] >> 4 | r[d5] << 4 & 0xf0
                        return nxt
                elif low == 3:                               # inc
                    def op():
                        v = r[d5] = r[d5] + 1 & 255
                        f[N], f[V], f[Z] = v >> 7, int(v == 128), int(v == 0)
                        f[S] = f[N] ^ f[V]
                        return nxt
                elif low == 10:                              # dec
                    def op():
                        v = r[d5] = r[d5] - 1 & 255
                        f[N], f[V], f[Z] = v >> 7, int(v == 127), int(v == 0)
                        f[S] = f[N] ^ f[V]
                        return nxt
                else:                                        # asr, lsr, ror
                    def op():
                        a = r[d5]
                        high = a & 128 if low == 5 else 0 if low == 6 else f[C] << 7
                        v = r[d5] = a >> 1 | high
                        f[C] = a & 1
                        f[N], f[Z] = v >> 7, int(v == 0)
                        f[V] = f[N] ^ f[C]
                        f[S] = f[N] ^ f[V]
                        return nxt
                return op
            if low == 8 and w >> 8 == 0x94:                  # bset, bclr
                bit, value = w >> 4 & 7, int(not w & 0x80)

                def op():
                    f[bit] = value
                    if bit == I and value:
                        self.event = min(self.event, self.clock + 1)
                    return nxt
                return op
            if w == 0x9508 or w == 0x9518:                   # ret, reti
                self.cost[pc] = 4

                def op():
                    if w == 0x9518:
                        f[I] = 1
                        self.level = 0
                        self.event = min(self.event, self.clock + 1)
                    return self.pop_pc()
                return op
            if w == 0x9588:                                  # sleep
                def op():
                    if f[I]:
                        if self.event >= 1 << 62:
                            return pc
                        self.clock = max(self.clock, self.event)
                    return nxt
                return op
            if w == 0x95a8:                                  # wdr
                def op():
                    if self.watchdog is not None:
                        self.watchdog = self.clock + 250000
                    return nxt
                return op
            if w == 0x9598:
                refuse('break')
            if w in (0x95c8, 0x95d8):                        # lpm, elpm to r0
                if self.tiny or w == 0x95d8 and not self.has_elpm:
                    refuse()
                self.cost[pc] = 3
                return self.program_load(0, 0, w == 0x95d8, nxt)
            if w in (0x9409, 0x9509, 0x9419, 0x9519):        # ijmp, icall, e...
                far, call = w & 0x10, w & 0x100
                if far and not self.wide:
                    refuse()
                self.cost[pc] = 3 if call else 2

                def op():
                    to = r[30] | r[31] << 8 | (self.eind << 16 if far else 0)
                    if call:
                        self.push_pc(nxt)
                    return to
                return op
            if low in (12, 13, 14, 15):                      # jmp, call
                if not self.has_jmp:
                    refuse()
                to = self.words[pc + 1] | (w & 1 | w >> 3 & 0x3e) << 16
                self.cost[pc] = 4 if low > 13 else 3
                if low < 14:
                    return lambda: to

                def op():
                    self.push_pc(pc + 2)
                    return to
                return op
            refuse()
        if w >> 8 in (0x96, 0x97):                           # adiw, sbiw
            if self.tiny:
                refuse()
            p = 24 + (w >> 3 & 6)
            k = w & 15 | w >> 2 & 0x30
            self.cost[pc] = 2
            down = w >> 8 & 1

            def op():
                a = r[p] | r[p + 1] << 8
                v = (a - k if down else a + k)
                q = v & 0xffff
                r[p], r[p + 1] = q & 255, q >> 8
                f[C] = int(v != q)
                f[N] = q >> 15
                f[V] = (a & ~q if down else ~a & q) >> 15 & 1
                f[S] = f[N] ^ f[V]
                f[Z] = int(q == 0)
                return nxt
            return op
        if w >> 8 in (0x98, 0x99, 0x9a, 0x9b):               # cbi, sbic, sbi, sbis
            a, bit = (w >> 3 & 31) + self.offset, 1 << (w & 7)
            kind = w >> 8 & 3
            if kind & 1:
                want = kind >> 1

                def op():
                    return nxt + size(nxt) if bool(self.in_(a) & bit) == bool(want) else nxt
            else:
                def op():
                    old = self.in_(a)
                    self.out(a, old | bit if kind else old & ~bit)
                    return nxt
            return op
        if op6 == 0x27:                                      # mul
            if not self.has_mul:
                refuse()
            self.cost[pc] = 2

            def op():
                v = r[d5] * r[r5]
                f[C], f[Z] = v >> 15, int(v == 0)
                r[0], r[1] = v & 255, v >> 8
                return nxt
            return op
        if top == 11:                                        # in, out
            a = (w & 15 | w >> 5 & 0x30) + self.offset
            reg(d5)

            def inp():
                r[d5] = self.in_(a)
                return nxt

            def out():
                self.out(a, r[d5])
                return nxt
            return out if w & 0x800 else inp
        if top in (12, 13):                                  # rjmp, rcall
            k = w & 0xfff
            to = (nxt + k - (0x1000 if k & 0x800 else 0)) % len(self.words)
            self.cost[pc] = 2
            if top == 12:
                return lambda: to
            self.cost[pc] = 3

            def op():
                self.push_pc(nxt)
                return to
            return op
        if op6 in (0x3c, 0x3d):                              # brbs, brbc
            k = w >> 3 & 0x7f
            to = nxt + k - (0x80 if k & 0x40 else 0)
            bit, want = w & 7, int(op6 == 0x3c)
            return lambda: to if f[bit] == want else nxt
        if top == 15 and not w & 8:
            bit = 1 << (w & 7)
            shift = w & 7
            reg(d5)
            kind = w >> 9 & 3
            if kind == 0:                                    # bld
                def op():
                    r[d5] = r[d5] & ~bit & 255 | f[T] << shift
                    return nxt
            elif kind == 1:                                  # bst
                def op():
                    f[T] = r[d5] >> shift & 1
                    return nxt
            else:                                            # sbrc, sbrs
                want = kind & 1

                def op():
                    return nxt + size(nxt) if r[d5] >> shift & 1 == want else nxt
            return op
        refuse()

    def program_load(self, d, after, far, nxt):
        r = self.r

        def op():
            a = r[30] | r[31] << 8 | (self.rampz << 16 if far else 0)
            if a >= len(self.flash):
                raise Stop(f'program memory {a:#x} read, outside of the flash')
            v = self.flash[a]
            if after:
                a += 1
                r[30], r[31] = a & 255, a >> 8 & 255
                if far:
                    self.rampz = a >> 16 & 255
            r[d] = v
            return nxt
        return op

    #  For the reader of the console

    def read(self, address, size):
        a = address & 0xffff
        return bytes(self.memory[a:a + size])

    def write(self, address, data):
        a = address & 0xffff
        self.memory[a:a + len(data)] = data


def main():
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import simulate
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--device', required=True)
    p.add_argument('--seconds', type=float, default=1.0, help='of the simulated time')
    p.add_argument('--mhz', type=float, default=16.0)
    p.add_argument('elf')
    args = p.parse_args()
    cpu = Avr(args.device, args.elf)
    text = simulate.run_steps(cpu, simulate.reader(cpu.read, args.elf, {}, 2, cpu.write), args.seconds * args.mhz * 1e6, None)
    print(text)


if __name__ == '__main__':
    main()
