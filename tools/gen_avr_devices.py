#!/usr/bin/env python3
"""The table of the ATmega and ATtiny, and what is generated from it.

    gen_avr_devices.py [--check] [--svd DIR]

reads the SVDs of the release that tools/svd.toml names, or those in DIR, and
writes rts_support_avr/devices.json, rts_support_avr/devices/ and the lists of
devices in families/avr.toml. --check only compares.

An SVD does not say which instructions a chip has. So clang of the compiler has
to be on PATH: it knows the architecture of every device.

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
from concurrent.futures import ThreadPoolExecutor

import gen_registers
import svd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CRATE = f'{ROOT}/rts_support_avr'
TABLE = f'{CRATE}/devices.json'
FAMILY = f'{ROOT}/families/avr.toml'
SPDX = 'SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1'
LEAST_RAM_FOR_TASKS = 4096
PRESCALERS = (8, 64, 256)
NO_RAM = ('attiny11', 'attiny12', 'attiny15', 'attiny28')
NOT_IN_THE_COMPILER = ('atmegas64m1', 'atmegas128')        #  Made for space
#  Not all SVDs have a name for this value of CCP
CCP_KEY = 0xD8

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


#  Reading the SVDs

def architecture(mcu):
    """What the compiler knows: the architecture, and whether it has jmp"""
    out = subprocess.run(['clang', '--target=avr', f'-mmcu={mcu}', '-nostdlibinc', '-E', '-dM', '-x', 'c', '-'],
                         input='', capture_output=True, text=True, check=True).stdout
    return ARCHES[re.search(r'__AVR_ARCH__ (\d+)', out)[1]], '__AVR_HAVE_JMP_CALL__' in out


def facts(mcu, chip):
    arch, has_jump = architecture(mcu)
    xmega = arch == 'avrxmega3'
    def memory(space, *names):
        return next((m for m in chip.memories if m['space'] == space and m['name'] in names), None)
    d = {'arch': arch, 'name': chip.name}
    d['flash'] = memory('prog', 'FLASH', 'PROGMEM')['size']
    ram, = (m for m in chip.memories if m['space'] == 'data' and m['type'] == 'ram' and 'external' not in m)
    d['ram_start'], d['ram'] = ram['start'], ram['size']
    d['eeprom'] = sum(m['size'] for m in chip.memories if m['type'] == 'eeprom')
    window = memory('data', 'MAPPED_PROGMEM', 'MAPPED_FLASH')
    d['flash_window'] = window['start'] if window else 0
    #  A chip with jmp can still have vectors of 2 bytes: the small ones with
    #  the processor of the xmega do
    long = d['flash'] > 8192 or mcu.startswith('atmega') if xmega else has_jump
    d['vector_size'] = 4 if long else 2
    d['interrupts'] = {n: v for v, n in sorted((v, n) for n, v in chip.interrupts.items())}
    d['vectors'] = max(d['interrupts'].values()) + 1
    d['signature'] = chip.signature

    #  The registers of the processor. SP is one register in some SVDs and two
    #  in the others
    d['sreg'] = chip.register('CPU', 'SREG').address
    pointer = chip.register('CPU', 'SP', 'SPL')
    d['spl'] = pointer.address
    if pointer.size == 16 or chip.register('CPU', 'SPH'):
        d['sph'] = pointer.address + 1
    for name in ('EIND', 'RAMPZ'):
        if r := chip.register('CPU', name):
            d[name.lower()] = r.address
    if r := chip.register('CPU', 'CCP'):
        d['ccp'], d['ccp_key'] = r.address, CCP_KEY
        assert r.fields.get('CCP', (0, {}))[1].get('IOREG', CCP_KEY) == CCP_KEY, mcu

    if xmega:
        d['reset_flags'] = chip.register('RSTCTRL', 'RSTFR').address
        reset, sleep = chip.register('RSTCTRL', 'SWRR'), chip.register('SLPCTRL', 'CTRLA')
        d['software_reset'], d['software_reset_enable'] = reset.address, reset.mask('SWRE')
        d['sleep'], d['sleep_enable'] = sleep.address, sleep.mask('SEN')
    else:
        d['reset_flags'] = chip.register('CPU', 'MCUSR', 'MCUCSR', 'RSTFLR').address
        wdt, sleep = chip.register('WDT', 'WDTCSR', 'WDTCR'), chip.register('CPU', 'SMCR', 'MCUCR')
        d['wdt'], d['wdt_enable'] = wdt.address, wdt.mask('WDE')
        #  Only watchdogs that can also raise an interrupt go on after a reset
        #  that they caused
        d['wdt_survives'] = wdt.mask('WDIE', 'WDTIE') != 0
        #  0: WDE alone, without a timed sequence, or with CCP
        d['wdt_change'] = wdt.mask('WDCE', 'WDTOE')
        d['sleep'], d['sleep_enable'] = sleep.address, sleep.mask('SE')
        assert d['wdt_enable'] and ('ccp' not in d or not d['wdt_change']), mcu
    assert d['sleep_enable'], mcu
    control, enable = (chip.register('USB_DEVICE', r) for r in ('USBCON', 'UDIEN'))
    if control and enable:
        d['usb'] = {'control': control.address, 'frozen': control.mask('FRZCLK'), 'enable': enable.address}
    #  Timer1 of the ATmega64HVE and 64HVE2 has 8 bits, or 16 with the bit TCW1.
    #  Nobody has tried a clock with it, so there are no tasks for them.
    if d['ram'] >= LEAST_RAM_FOR_TASKS and not any(r.mask('TCW1') for r in chip.registers.values()):
        d['timers'] = timers(mcu, d, chip)
        assert d['timers'], mcu
        if 'TCA0' in d['timers']:
            d['clock'] = clock(chip)
    return d


def timers(mcu, d, chip):
    def steps(r, field, more):
        """What the control register needs for a prescaler of 8, 64 and 256"""
        values = r.fields[field][1]
        found = {n: [v for k, v in values.items() if re.search(rf'(?:^DIV|CLK_(?:IO_)?){n}(?:_|$)', k)]
                 for n in PRESCALERS}
        assert all(len(v) == 1 for v in found.values()), (mcu, values)
        return {str(n): v[0] + more for n, v in found.items()}

    if d['arch'] == 'avrxmega3':
        r = {k: chip.register('TCA0', 'SINGLE.' + n) for k, n in dict(
            control_a='CTRLA', control_b='CTRLB', count='CNT', period='PER',
            compare='CMP0', mask='INTCTRL', flags='INTFLAGS').items()}
        a = {k: x.address for k, x in r.items()}
        a['bit'] = r['mask'].mask('CMP0')
        assert a['bit'] and a['bit'] == r['flags'].mask('CMP0'), mcu
        a['vector'] = d['interrupts']['TCA0_CMP0']
        a['steps'] = steps(r['control_a'], 'CLKSEL', r['control_a'].mask('ENABLE'))
        return {'TCA0': a}
    out = {}
    for t in '1345':
        r = dict(control_a=chip.register(f'TC{t}', f'TCCR{t}A'), control_b=chip.register(f'TC{t}', f'TCCR{t}B'),
                 count=chip.register(f'TC{t}', f'TCNT{t}'), compare=chip.register(f'TC{t}', f'OCR{t}A'),
                 mask=chip.register(f'TC{t}', f'TIMSK{t}', 'TIMSK' if t == '1' else 'ETIMSK'),
                 flags=chip.register(f'TC{t}', f'TIFR{t}', 'TIFR' if t == '1' else 'ETIFR'))
        #  Some timers 4 have only 8 or 10 bits
        if not r['count'] or not r['compare'] or r['count'].size != 16:
            continue
        a = {k: x.address for k, x in r.items()}
        a['bit'] = r['mask'].mask(f'OCIE{t}A')
        assert a['bit'] and a['bit'] == r['flags'].mask(f'OCF{t}A'), (mcu, t)
        a['vector'] = d['interrupts'][f'TIMER{t}_COMPA']
        a['steps'] = steps(r['control_b'], next(f for f in r['control_b'].fields if f.startswith(f'CS{t}')), 0)
        out[f'Timer{t}'] = a
    return out


def clock(chip):
    """The clock of the processor, which starts with its oscillator divided by 6"""
    control, fuse = chip.register('CLKCTRL', 'MCLKCTRLB'), chip.register('FUSE', 'OSCCFG')
    division = {int(k.strip('VX')): v + control.mask('PEN') for k, v in control.fields['PDIV'][1].items()}
    return {'control': control.address, 'division': {'1': 0} | {str(k): v for k, v in sorted(division.items())},
            'fuse': fuse.address, 'fuse_mask': fuse.mask('FREQSEL'), 'fuse_16_MHz': fuse.value('FREQSEL', 'V16MHZ')}


def read(folder):
    names = sorted((n[:-4] for n in os.listdir(folder) if n.endswith('.svd')), key=order)
    names = [n for n in names if n not in NO_RAM + NOT_IN_THE_COMPILER]
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        found = pool.map(lambda n: facts(n, svd.Chip(f'{folder}/{n}.svd')), names)
        return dict(zip(names, found))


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
#define AVR_SREG            {d["sreg"]:#x}
#define AVR_SPL             {d["spl"]:#x}
#define AVR_RESET_FLAGS     {d["reset_flags"]:#x}
#define AVR_SLEEP           {d["sleep"]:#x}
#define AVR_SLEEP_ENABLE    {d["sleep_enable"]:#x}
'''
    for name in ('sph', 'eind', 'rampz'):
        if name in d:
            t += f'#define AVR_{name.upper():15} {d[name]:#x}\n'
    if 'usb' in d:
        t += f'#define AVR_USB_CONTROL     {d["usb"]["control"]:#x}\n'
        t += f'#define AVR_USB_FROZEN      {d["usb"]["frozen"]:#x}\n'
        t += f'#define AVR_USB_ENABLE      {d["usb"]["enable"]:#x}\n'
    if 'ccp' in d:
        t += f'#define AVR_CCP             {d["ccp"]:#x}\n'
        t += f'#define AVR_CCP_KEY         {d["ccp_key"]:#x}\n'
    if 'software_reset' in d:
        t += f'#define AVR_SOFTWARE_RESET  {d["software_reset"]:#x}\n'
        t += f'#define AVR_SOFTWARE_RESET_ENABLE {d["software_reset_enable"]:#x}\n'
    else:
        t += f'#define AVR_WDT             {d["wdt"]:#x}\n'
        t += f'#define AVR_WDT_ENABLE      {d["wdt_enable"]:#x}\n'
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
--  names of the SVD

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

with Interfaces;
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
    t += '\n'
    for n in PRESCALERS:
        t += wrap(f'   Start_{n} : constant :=', choose({ids[x]: str(a['steps'][str(n)]) for x, a in ts.items()}))
    t += f'   --  Control_{"A" if "TCA0" in ts else "B"} for a clock divided by 8, 64 or 256\n'
    c = d.get('clock')
    return t + clock_of(c, d) + '\nend System.AVR_Timers;\n'


def clock_of(c, d):
    """What sets the clock of the processor, on a chip with TCA0"""
    t = '\n   --  The clock of the processor' + ('' if c else ': nothing to set') + '\n\n'
    for ada, value in (('Protection_Address', based(d['ccp']) if c else '0'),
                       ('Protection_Key', based(d['ccp_key']) if c else '0'),
                       ('Clock_Address', based(c['control']) if c else '0'),
                       ('Fuse_Address', based(c['fuse']) if c else '0'),
                       ('Fuse_Mask', c['fuse_mask'] if c else '0'),
                       ('Fuse_16_MHz', c['fuse_16_MHz'] if c else '0')):
        t += f'   {ada:18} : constant := {value};\n'
    t += '\n   function Clock_Control (Division : Positive) return Interfaces.Unsigned_8 is\n'
    if not c:
        return t + '     (0);\n'
    lines = [f'when {k:2} => {based(v)}' for k, v in c['division'].items()]
    return t + '     (case Division is\n         ' + ',\n         '.join(lines + ['when others => 0']) + ');\n'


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
    p.add_argument('--svd', metavar='DIR')
    p.add_argument('--check', action='store_true')
    args = p.parse_args()
    table = read(f'{args.svd or gen_registers.svds()}/avr')
    files = {}
    for mcu, d in table.items():
        files[f'devices/{mcu}/device.inc'] = device_inc(mcu, d)
        files[f'devices/{mcu}/avr_device.ads'] = avr_device(mcu, d)
        if 'timers' in d:
            files[f'devices/{mcu}/tasking/a-intnam.ads'] = names_of_interrupts(mcu, d)
            files[f'devices/{mcu}/tasking/s-avrtim.ads'] = timers_of(mcu, d)
    files['devices.json'] = '{\n' + ',\n'.join(
        f' {json.dumps(k)}: {json.dumps(v)}' for k, v in table.items()) + '\n}\n'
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
