#!/usr/bin/env python3
"""The table of the ATmega and ATtiny, and what is generated from it.

    gen_avr_devices.py [--check]
        writes rts_support_avr/devices/ from rts_support_avr/devices.json, and
        the lists of devices in families/avr.toml. --check only compares.

    gen_avr_devices.py --read AVR_LIBC
        writes devices.json from the headers of avr-libc: AVR_LIBC is a
        checkout of github.com/avrdudes/avr-libc, tag avr-libc-2_3_2-release.
        clang and llc of the compiler have to be on PATH; they name the devices
        and preprocess the headers.

For each device there is one directory, and a runtime takes the one that its
variable Device names:

    device.inc              sizes and registers, for start-up and linker script
    avr_device.ads          sizes and the names of the interrupt vectors
    tasking/a-intnam.ads    the numbers of the interrupts     } from 4 KB of
    tasking/s-avrtim.ads    the timers the kernel can use     } memory on
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CRATE = f'{ROOT}/rts_support_avr'
TABLE = f'{CRATE}/devices.json'
FAMILY = f'{ROOT}/families/avr.toml'
COMMIT = '490384175ced9b387a1c76d86f6ee7f0cff70109'
SPDX = 'SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1'
#  Wrong in avr-libc; these are from avrdude and Microchip's device files
SIGNATURES = {'attiny4': '1e8f0a', 'attiny5': '1e8f09'}
LEAST_RAM_FOR_TASKS = 4096
NO_RAM = ('attiny11', 'attiny12', 'attiny15', 'attiny28')

ARCHES = {'2': 'avr2', '25': 'avr25', '31': 'avr31', '35': 'avr35', '4': 'avr4',
          '5': 'avr5', '51': 'avr51', '6': 'avr6', '100': 'avrtiny',
          '103': 'avrxmega3'}
RESERVED = set('''abort abs abstract accept access aliased all and array at begin
body case constant declare delay delta digits do else elsif end entry exception
exit for function generic goto if in interface is limited loop mod new not null
of or others out overriding package parallel pragma private procedure protected
raise range record rem renames requeue return reverse select separate some
subtype synchronized tagged task terminate then type until use when while with
xor'''.split())


#  Reading the headers

class Macros:
    def __init__(self, mcu, libc, stubs):
        text = '#include <avr/io.h>\n#include <avr/interrupt.h>\n'
        out = subprocess.run(
            ['clang', '--target=avr', f'-mmcu={mcu}', '-nostdlibinc',
             '-Wno-#warnings', '-isystem', stubs, '-isystem', f'{libc}/include',
             '-E', '-dM', '-x', 'c', '-'],
            input=text, capture_output=True, text=True, check=True).stdout
        self.d = {}
        for m in re.finditer(r'^#define (\w+)(?:\([^)]*\))? ?(.*)$', out, re.M):
            self.d[m[1]] = m[2].strip()

    def __contains__(self, name):
        return name in self.d

    def number(self, *names):
        """The value of the first macro that exists"""
        for name in names:
            if name in self.d:
                s = self.d[name]
                for _ in range(12):
                    n = re.sub(r'\b([A-Za-z_]\w*)\b',
                               lambda m: self.d.get(m[1], m[1]), s)
                    n = re.sub(r'\b(0[xX][0-9A-Fa-f]+|\d+)[uUlL]+\b', r'\1', n)
                    if n == s:
                        break
                    s = n
                if not re.fullmatch(r'[0-9a-fA-FxX()+\-*/<>| ]+', s):
                    raise ValueError(f'{name} = {s}')
                return int(eval(s.replace('/', '//'), {'__builtins__': {}}))
        return None

    def address(self, *names):
        """The address of a register in data space"""
        for name in names:
            s = self.d.get(name)
            while s and re.fullmatch(r'\w+', s):
                s = self.d.get(s)
            if not s:
                continue
            m = re.search(r'_SFR_(MEM|IO)(?:8|16)\s*\(\s*(0[xX][0-9A-Fa-f]+)\s*\)', s)
            if m:
                low = m[1] == 'IO' and self.d['__AVR_ARCH__'] != '100'
                return int(m[2], 16) + (0x20 if low else 0)
        return None


def facts(mcu, m):
    d = {'arch': ARCHES[m.d['__AVR_ARCH__']]}
    for name in m.d:
        g = re.fullmatch(r'__AVR_(AT(?:mega|tiny)\w+?)__', name)
        if g and g[1].lower() == mcu:
            d['name'] = g[1]
    xmega, tiny = d['arch'] == 'avrxmega3', d['arch'] == 'avrtiny'
    d['flash'] = m.number('PROGMEM_SIZE') or m.number('FLASHEND') + 1
    d['ram_start'] = m.number('RAMSTART')
    d['ram'] = m.number('RAMEND') + 1 - d['ram_start']
    d['eeprom'] = m.number('EEPROM_SIZE') or (m.number('E2END') or -1) + 1
    d['flash_window'] = m.number('MAPPED_PROGMEM_START') or (0x4000 if tiny else 0)
    entry = 4 if '__AVR_HAVE_JMP_CALL__' in m and m.number('_VECTOR_SIZE') != 2 else 2
    if xmega:       #  "jmp" exists always, but small ones have short entries
        entry = m.number('_VECTOR_SIZE') or entry
    d['vector_size'] = entry
    d['vectors'] = m.number('_VECTORS_SIZE') // entry
    d['sph'] = 'SPH' in m or xmega
    d['signature'] = SIGNATURES.get(mcu) or \
        '%02x%02x%02x' % tuple(m.number(f'SIGNATURE_{i}') for i in range(3))
    if xmega:
        d['ccp'] = m.address('CCP') or m.address('CPU_CCP')
        d['reset_flags'] = m.address('RSTCTRL_RSTFR')
        d['software_reset'] = m.address('RSTCTRL_SWRR')
        d['sleep'] = m.address('SLPCTRL_CTRLA')
        d['sleep_enable'] = 1
        d['clock'] = m.address('CLKCTRL_MCLKCTRLB')
        assert m.number('SLPCTRL_SEN_bm') in (1, None), mcu
    else:
        d['reset_flags'] = m.address('MCUSR', 'MCUCSR', 'RSTFLR')
        d['wdt'] = m.address('WDTCSR', 'WDTCR')
        assert m.number('WDE') == 3 and m.number('WDP0') == 0, mcu
        #  Only watchdogs that can also raise an interrupt go on after a reset
        #  that they caused
        d['wdt_survives'] = 'WDIE' in m or 'WDTIE' in m
        if 'WDIE' in m and 'WDRF' in m:
            assert m.number('WDRF') == 3, mcu
        d['wdt_change'] = 1 << (m.number('WDCE', 'WDTOE') or 0) if 'CCP' not in m else 0
        if 'CCP' in m:
            d['ccp'] = m.address('CCP')
        elif d['wdt_change'] == 1:
            d['wdt_change'] = 0         #  WDE alone, without a timed sequence
        d['sleep'] = m.address('SMCR', 'MCUCR')
        d['sleep_enable'] = 1 << m.number('SE')
    vectors = []
    for name, value in m.d.items():
        g = re.fullmatch(r'_VECTOR\((\d+)\)', value)
        if g and name.endswith('_vect'):
            vectors.append((int(g[1]), name[:-5]))
    #  The header of the ATmega323 has one more vector than its table
    d['vectors'] = max(d['vectors'], max(vectors)[0] + 1)
    d['interrupts'] = {n: v for v, n in sorted(vectors)}
    if 'USBCON' in m and 'UDIEN' in m:
        d['usb'] = {'control': m.address('USBCON'), 'enable': m.address('UDIEN')}
    #  Timer1 of the ATmega64HVE and 64HVE2 has 8 bits, or 16 with the bit TCW1.
    #  Nobody has tried a clock with it, so there are no tasks for them.
    if d['ram'] >= LEAST_RAM_FOR_TASKS and 'TCW1' not in m:
        d['timers'] = timers(mcu, d, m)
        assert d['timers'], mcu
    return d


def timers(mcu, d, m):
    out = {}
    if d['arch'] == 'avrxmega3':
        a = {k: m.address('TCA0_SINGLE_' + r) for k, r in dict(
            control_a='CTRLA', control_b='CTRLB', count='CNT', period='PER',
            compare='CMP0', mask='INTCTRL', flags='INTFLAGS').items()}
        assert None not in a.values(), mcu
        a['bit'] = 0x10         #  CMP0 in INTCTRL and INTFLAGS
        a['vector'] = d['interrupts']['TCA0_CMP0']
        return {'TCA0': a}
    for t in '1345':
        a = dict(control_a=m.address(f'TCCR{t}A'), control_b=m.address(f'TCCR{t}B'),
                 count=m.address(f'TCNT{t}'), compare=m.address(f'OCR{t}A'),
                 mask=m.address(f'TIMSK{t}', 'TIMSK' if t == '1' else 'ETIMSK'),
                 flags=m.address(f'TIFR{t}', 'TIFR' if t == '1' else 'ETIFR'))
        if a['count'] is None or a['compare'] is None:
            continue
        assert None not in a.values(), (mcu, t, a)
        assert m.number(f'OCIE{t}A') == m.number(f'OCF{t}A'), (mcu, t)
        assert [m.number(f'CS{t}{i}') for i in range(3)] == [0, 1, 2], (mcu, t)
        a['bit'] = 1 << m.number(f'OCIE{t}A')
        a['vector'] = d['interrupts'][f'TIMER{t}_COMPA']
        out[f'Timer{t}'] = a
    return out


def read(libc):
    head = subprocess.run(['git', '-C', libc, 'rev-parse', 'HEAD'],
                          capture_output=True, text=True).stdout.strip()
    if head != COMMIT:
        sys.exit(f'{libc}: expected commit {COMMIT}, found {head or "none"}')
    cpus = subprocess.run(['llc', '-mtriple=avr', '-mcpu=help', os.devnull],
                          capture_output=True, text=True).stderr
    names = re.findall(r'^ +(at(?:mega|tiny)\d\w*) ', cpus, re.M)
    out = {}
    with tempfile.TemporaryDirectory() as stubs:
        #  Files that the build of avr-libc writes
        os.makedirs(f'{stubs}/avr')
        os.makedirs(f'{stubs}/bits')
        open(f'{stubs}/avr/version.h', 'w').close()
        open(f'{stubs}/avr/builtins.h', 'w').close()
        open(f'{stubs}/bits/devinfo.h', 'w').close()
        for mcu in sorted(names, key=order):
            if mcu not in NO_RAM:
                out[mcu] = facts(mcu, Macros(mcu, libc, stubs))
    text = ',\n'.join(f' {json.dumps(k)}: {json.dumps(v)}' for k, v in out.items())
    with open(TABLE, 'w') as f:
        f.write('{\n' + text + '\n}\n')
    print(f'{len(out)} devices')


def order(mcu):
    m = re.match(r'(\D+)(\d+)(.*)', mcu)
    return m[1], int(m[2]), m[3]


#  Writing the files of each device

def based(n):
    h = f'{n:04X}' if n > 0xff else f'{n:02X}'
    return f'16#{h}#'


def ada_identifier(name):
    n = re.sub('_+', '_', name).strip('_')
    assert re.match('[A-Za-z]', n), name
    return n + '_Interrupt' if n.lower() in RESERVED else n


def head(c, end=''):
    return (f'{c}{SPDX}{end}\n{c.rstrip()}{end}\n'
            f'{c}Generated by tools/gen_avr_devices.py from devices.json. Do not edit.{end}\n')


def device_inc(mcu, d):
    t = f'''/* {SPDX}
 *
 * Generated by tools/gen_avr_devices.py from devices.json. Do not edit.
 *
 * {d["name"]}: sizes, and addresses of registers in data space
 */
#define AVR_FLASH_SIZE      {d["flash"]}
#define AVR_FLASH_WINDOW    {d["flash_window"]:#x}{"" if d["flash_window"] else "     /* flash cannot be read as data */"}
#define AVR_RAM_START       {d["ram_start"]:#x}
#define AVR_RAM_SIZE        {d["ram"]}
#define AVR_VECTORS         {d["vectors"]}
#define AVR_VECTOR_SIZE     {d["vector_size"]}
#define AVR_HAS_SPH         {int(d["sph"])}
#define AVR_RESET_FLAGS     {d["reset_flags"]:#x}
#define AVR_SLEEP           {d["sleep"]:#x}
#define AVR_SLEEP_ENABLE    {d["sleep_enable"]:#x}
'''
    if 'usb' in d:
        t += f'#define AVR_USB_CONTROL     {d["usb"]["control"]:#x}\n'
        t += f'#define AVR_USB_ENABLE      {d["usb"]["enable"]:#x}\n'
    if 'ccp' in d:
        t += f'#define AVR_CCP             {d["ccp"]:#x}\n'
    if 'software_reset' in d:
        t += f'#define AVR_SOFTWARE_RESET  {d["software_reset"]:#x}\n'
    else:
        t += f'#define AVR_WDT             {d["wdt"]:#x}\n'
        t += f'#define AVR_WDT_CHANGE      {d["wdt_change"]:#x}\n'
        t += f'#define AVR_WDT_SURVIVES    {int(d["wdt_survives"])}\n'
    return t


def avr_device(mcu, d):
    names = [(v, ada_identifier(n)) for n, v in d['interrupts'].items()]
    width = max(len(n) for _, n in names)
    lines = '\n'.join(f'      {n:{width}} : constant String := "__vector_{v}";'
                      for v, n in names)
    window = ('The flash is visible there as data'
              if d['flash_window'] else '0: only the instruction LPM reads the flash')
    return head('--  ') + f'''--
--  AVR_Device: the {d["name"]}. A routine is the handler of an interrupt if it
--  is exported under the name of the vector:
--
--     procedure Tick
--       with Export, Convention => C,
--            External_Name => AVR_Device.Vectors.{names[0][1]};
--     pragma Machine_Attribute (Tick, "signal");

pragma Restrictions (No_Elaboration_Code);

package AVR_Device is
   pragma Pure;

   Name         : constant String := "{d["name"]}";
   Signature    : constant := 16#{d["signature"].upper()}#;

   Flash_Size   : constant := {d["flash"]};
   Flash_Window : constant := {based(d["flash_window"]) if d["flash_window"] else 0};
   --  {window}
   RAM_Start    : constant := {based(d["ram_start"])};
   RAM_Size     : constant := {d["ram"]};
   EEPROM_Size  : constant := {d["eeprom"]};

   Last_Vector  : constant := {d["vectors"] - 1};

   package Vectors is
{lines}
   end Vectors;

end AVR_Device;
'''


def names_of_interrupts(mcu, d):
    names = [(v, ada_identifier(n)) for n, v in d['interrupts'].items()]
    width = max(len(n) for _, n in names)
    lines = '\n'.join(f'   {n:{width}} : constant Interrupt_ID := {v};' for v, n in names)
    return head('--  ') + f'''--
--  Ada.Interrupts.Names for {d["name"]}: the numbers of the vectors, with the
--  names of avr-libc

package Ada.Interrupts.Names is

   --  All identifiers in this unit are implementation defined

   pragma Implementation_Defined;

{lines}

end Ada.Interrupts.Names;
'''


def timers_of(mcu, d):
    ts = d['timers']
    default = list(ts)[-1]
    ids = {t: 0 if t == 'TCA0' else int(t[5:]) for t in ts}
    keys = [('Control_A', 'control_a'), ('Control_B', 'control_b'),
            ('Period', 'period'), ('Count', 'count'), ('Compare', 'compare'),
            ('Mask', 'mask'), ('Flags', 'flags')]
    chosen = '\n'.join(f'      elsif Cfg.Tick_Timer = Cfg.{t.capitalize()} then {i}' for t, i in ids.items())
    t = head('--  ') + f'''--
--  System.AVR_Timers: the 16-bit timers of the {d["name"]} that can be the clock
--  of the kernel, and the one that Tick_Timer chooses. Addresses are those of
--  the data space.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.AVR_Timers is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Tick_Timer_Kind;

   Timer : constant :=
     (if Cfg.Tick_Timer = Cfg.Automatic then {ids[default]}
{chosen}
      else -1);
   --  0 is TCA0
   pragma Compile_Time_Error
     (Timer not in {" | ".join(str(i) for i in ids.values())},
      "Tick_Timer: the {d["name"]} has {", ".join(ts)}");

   Is_TCA : constant Boolean := Timer = 0;

'''
    def choose(values):
        n = list(values.items())
        if len({v for _, v in n}) == 1:
            return n[0][1]
        out = f'(if Timer = {n[0][0]} then {n[0][1]}'
        for i, v in n[1:-1]:
            out += f' elsif Timer = {i} then {v}'
        return out + f' else {n[-1][1]})'
    for ada, key in keys:
        v = {ids[x]: based(a[key]) if key in a else '0' for x, a in ts.items()}
        t += wrap(f'   {ada}_Address : constant :=', choose(v))
    t += '\n'
    t += wrap('   Match_Bit :  constant :='.replace(' :  ', ' : '),
              choose({ids[x]: str(a['bit']) for x, a in ts.items()}))
    t += '   --  In Mask and in Flags\n'
    t += wrap('   Vector : constant :=',
              choose({ids[x]: str(a['vector']) for x, a in ts.items()}))
    return t + '\nend System.AVR_Timers;\n'


def wrap(left, value):
    if len(left) + len(value) < 77:
        return f'{left} {value};\n'
    value = value.replace(' elsif', '\n      elsif').replace(' else', '\n      else')
    return f'{left}\n     {value};\n'


def family_lists(text, table):
    """The values of the variable Device in families/avr.toml"""
    light = list(table)
    tasks = [m for m, d in table.items() if 'timers' in d]
    for key, names in (('light', light), ('light_tasking', tasks)):
        body, line = '', ' '
        for n in names:
            if len(line) + len(n) + 4 > 78:
                body += line + '\n'
                line = ' '
            line += f' "{n}",'
        body += line + '\n'
        text, n = re.subn(rf'(?ms)^(  )?values\.{key} = \[\n.*?^\]',
                          lambda m: f'values.{key} = [\n{body}]', text)
        assert n == 1, key
    return text


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--read', metavar='AVR_LIBC')
    p.add_argument('--check', action='store_true')
    args = p.parse_args()
    if args.read:
        read(args.read)
    table = json.load(open(TABLE))
    files = {}
    for mcu, d in table.items():
        files[f'devices/{mcu}/device.inc'] = device_inc(mcu, d)
        files[f'devices/{mcu}/avr_device.ads'] = avr_device(mcu, d)
        if 'timers' in d:
            files[f'devices/{mcu}/tasking/a-intnam.ads'] = names_of_interrupts(mcu, d)
            files[f'devices/{mcu}/tasking/s-avrtim.ads'] = timers_of(mcu, d)
    files = {f'{CRATE}/{k}': v for k, v in files.items()}
    if os.path.exists(FAMILY):
        files[FAMILY] = family_lists(open(FAMILY).read(), table)
    here = {os.path.join(f, n) for f, _, ns in os.walk(f'{CRATE}/devices') for n in ns}
    bad = [f'{f}: not generated' for f in sorted(here - set(files))]
    for path, text in files.items():
        if os.path.exists(path) and open(path).read() == text:
            continue
        bad.append(f'{path}: differs')
        if not args.check:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write(text)
    if args.check and bad:
        sys.exit('\n'.join(bad))
    print(f'{len(table)} devices, {len(files)} files')


if __name__ == '__main__':
    main()
