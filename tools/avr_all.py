#!/usr/bin/env python3
"""Builds and tests the runtimes light_avr and light_tasking_avr for every chip.

    avr_all.py [-j N] [--keep] [--only TEST] [DEVICE...]

Every device gets tests/tiny; tests/console if its memory is large enough,
tests/tasking if light_tasking_avr supports it, and tests/heap_light if its
memory goes beyond 16#8000#.
One line for each: the program and the memory used, and the result. A build
directory has 15 MB, so it is deleted afterwards unless --keep is given.
"""
import argparse
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.environ.get('RTS_OUT', f'{ROOT}/out')
CONSOLE = ['Console_Size=400', 'Secondary_Stack_Size=64', 'Main_Stack_Size=200']
NO_TIMER5 = ('atmega1281', 'atmega128rfa1', 'atmega128rfr2')     # in simavr
TASKING = CONSOLE[1:] + ['Console_Size=200', 'Default_Task_Stack_Size=160',
                         'Interrupt_Stack_Size=128']


def sizes(elf):
    out = subprocess.run(['llvm-size', '-A', elf], capture_output=True, text=True).stdout
    s = {w[0]: int(w[1]) for w in map(str.split, out.splitlines())
         if len(w) == 3 and w[0].startswith('.')}
    symbols = subprocess.run(['llvm-nm', elf], capture_output=True, text=True).stdout
    mapped = not re.search(r'^0+ \w __flash_window$', symbols, re.M)
    flash = s.get('.text', 0) + s.get('.rodata', 0) + s.get('.data', 0)
    ram = sum(s.get(x, 0) for x in ('.data', '.bss', '.noinit')) + (0 if mapped else s.get('.rodata', 0))
    return flash, ram


def test(device, d, keep, only):
    mapped = d['flash_window'] and d['arch'] != 'avrtiny'
    todo = [('light', 'tiny', [])]
    if d['ram'] >= (1024 if mapped else 2048) and d['flash'] >= 8192:
        todo.append(('light', 'console', CONSOLE))
    if 'timers' in d:
        todo.append(('light_tasking', 'tasking', TASKING if d['ram'] < 8192 else []))
    if d['ram_start'] + d['ram'] > 0x8000 and not mapped:
        #  Memory on both sides of the largest Storage_Offset
        todo += [(p, 'heap_light', ['Main_Stack_Size=200']) for p in ('light', 'light_tasking')]
    row, good = f'{device:<17} {d["arch"]:<9} {d["flash"]:>6} {d["ram"]:>5}', True
    for profile, name, settings in todo:
        if only and name != only:
            continue
        if name == 'tasking' and device in NO_TIMER5:
            settings = settings + ['Tick_Timer=timer1']
        tag = f'all-{device}-{profile}-{name}'
        cmd = [sys.executable, f'{ROOT}/tools/rts.py', '--name', tag, '-j', '1', 'run',
               f'{profile}_avr', name, f'Device={device}'] + settings
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        last = r.stdout.strip().splitlines()[-1]
        passed = last.startswith('PASS')
        good = good and passed
        elf = f'{OUT}/{tag}/{name}/{name}_test.elf'
        flash, ram = sizes(elf) if os.path.exists(elf) else (0, 0)
        by = re.sub(r'.*\((\S+).*', r'\1', last) if passed else 'FAILED'
        row += f'  {name} {flash:>5} {ram:>4} {by}'
        if not passed:
            row += '\n    ' + next((x for x in r.stdout.splitlines()
                                    if 'error' in x or 'warning' in x or 'stopped' in x), last)[:200]
        elif 'warning' in r.stdout:
            row += ' with warnings'
        if not keep:
            shutil.rmtree(f'{OUT}/{tag}', ignore_errors=True)
    return row, good


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('-j', type=int, default=2)
    p.add_argument('--keep', action='store_true')
    p.add_argument('--only', metavar='TEST')
    p.add_argument('devices', nargs='*')
    args = p.parse_args()
    table = json.load(open(f'{ROOT}/rts_support_avr/devices.json'))
    bad = 0
    names = args.devices or [n for n in table
                             if args.only != 'tasking' or 'timers' in table[n]]
    print('device            processor  flash   ram  test, flash and ram used, simulator')
    with concurrent.futures.ThreadPoolExecutor(args.j) as pool:
        for row, good in pool.map(lambda n: test(n, table[n], args.keep, args.only), names):
            print(row, flush=True)
            bad += not good
    print(f'{len(names)} devices, {bad} with a failure')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
