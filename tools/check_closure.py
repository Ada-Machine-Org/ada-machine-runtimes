#!/usr/bin/env python3
"""Checks that a built runtime is complete: every unit that one of its units
depends on is in the library too, and nothing undefined is left but the symbols
that applications supply.

    check_closure.py ADALIB

ADALIB is the directory adalib of a runtime that is built, such as
rts/light-llvm/adalib in its crate. README.md says how it is called.
"""
import collections
import glob
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_leaves  # noqa: E402

#  Supplied by the linker script, by the binder, or by the application
ALLOWED = re.compile(r'^(main|__\w*(start|end|load|size|reserve)|_end|__data_load|'
                     r'__vectors|__gnat_ada_main_program_name|adainit|adafinal)$')

lib = os.path.abspath(sys.argv[1])
crate = lib.rsplit('/rts/', 1)[0]
profile, compiler = lib.split('/')[-2].split('-')[:2]
with open(f'{crate}/alire.toml', encoding='utf-8') as f:
    family = gen_leaves.load('families/%s.toml' % re.search(r'^#  families/(\w+)\.toml', f.read(), re.M)[1])


def linker_symbols():
    """What the linker scripts of the runtime define, and its --defsym"""
    names = set(re.findall(r'--defsym=([\w$]+)', open(f'{crate}/target_options.gpr').read()))
    folders = gen_leaves.Leaf(family, profile).ld_dirs()
    for c, folder in folders + [(c, f'ld/{compiler}') for c, folder in folders if folder == 'ld']:
        for script in glob.glob(f'{gen_leaves.ROOT}/{c}/{folder}/*.ld'):
            names |= set(re.findall(r'^\s*(?:PROVIDE\()?([\w$]+)\s*=', open(script).read(), re.M))
    return names


def compiler_libraries():
    """With GCC, its libraries have the support routines. GNAT-LLVM has none."""
    if compiler != 'gcc':
        return []
    gcc = gen_leaves.GCC[family['arch']]
    cmd = [f'{gcc["target"]}-gcc', *gcc['switches']]
    if 'mcu' in family:
        config = open(glob.glob(f'{crate}/gnat_config/*.gpr')[0]).read()
        cmd.append(gcc['device'] + re.search(rf'^ *{family["mcu"]} .*:= "(.*)";', config, re.M)[1])
    names = [f'lib{x[2:]}.a' for x in gcc.get('libs', ['-lgcc'])]
    return [subprocess.run([*cmd, f'-print-file-name={n}'], capture_output=True, text=True,
                           check=True).stdout.strip() for n in names]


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
for a in compiler_libraries():
    out = subprocess.run(['llvm-nm', '--defined-only', a], capture_output=True,
                         text=True).stdout
    defined |= {line.split()[-1] for line in out.splitlines() if len(line.split()) == 3}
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
