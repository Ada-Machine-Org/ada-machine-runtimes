#!/usr/bin/env python3
"""Checks that a built runtime is complete: every unit that one of its units
depends on is in the library too, and nothing undefined is left but the symbols
that applications supply.

    check_closure.py ADALIB
"""
import collections
import glob
import os
import re
import subprocess
import sys

#  Supplied by the linker script, by the binder, or by the application
ALLOWED = re.compile(r'^(main|__\w*(start|end|load|size|reserve)|_end|__data_load|'
                     r'__vectors|__gnat_ada_main_program_name|adainit|adafinal)$')

lib = sys.argv[1]


def linker_symbols():
    """What the linker scripts of the runtime define, and its --defsym"""
    options = open(f'{lib}/../target_options.gpr').read()
    names = set(re.findall(r'--defsym=([\w$]+)', options))
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for crate, folder in re.findall(r'(\w+)\.Dir & "(ld[^"]*)"', options):
        for script in glob.glob(f'{root}/{crate.lower()}/{folder}/*.ld'):
            names |= set(re.findall(r'^\s*(?:PROVIDE\()?([\w$]+)\s*=', open(script).read(), re.M))
    return names


from_linker = linker_symbols()
have = {os.path.basename(a)[:-4] for a in glob.glob(f'{lib}/*.ali')}
lost = collections.defaultdict(set)
for ali in glob.glob(f'{lib}/*.ali'):
    for line in open(ali, errors='replace'):
        if line[:2] in ('W ', 'Z ', 'Y '):
            part = line.split()
            if len(part) > 3 and part[-1].endswith('.ali') or len(part) >= 4:
                unit = [p for p in part if p.endswith('.ali')]
                for u in unit:
                    if u[:-4] not in have:
                        lost[u[:-4]].add(os.path.basename(ali)[:-4])
defined, undefined = set(), collections.defaultdict(set)
for a in sorted(glob.glob(f'{lib}/lib*.a')):
    out = subprocess.run(['llvm-nm', '-A', a], capture_output=True, text=True, check=True).stdout
    for line in out.splitlines():
        m = re.match(r'^.*?:(\S+?): +(?:[0-9a-f]+)? *(\w) (\S+)$', line)
        if not m:
            continue
        if m[2] == 'U':
            undefined[m[3]].add(m[1])
        elif m[2] not in 'vw':
            defined.add(m[3])
bad = 0
for u, by in sorted(lost.items()):
    bad += 1
    print(f'unit {u} is missing, needed by {" ".join(sorted(by))}')
for s, by in sorted(undefined.items()):
    if s not in defined | from_linker and not ALLOWED.match(s):
        bad += 1
        print(f'symbol {s} is undefined, needed by {" ".join(sorted(by)[:6])}')
print(f'{len(have)} units, {len(defined)} symbols' + (f', {bad} missing' if bad else ', complete'))
sys.exit(1 if bad else 0)
