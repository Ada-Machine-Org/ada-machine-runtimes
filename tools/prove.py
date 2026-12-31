#!/usr/bin/env python3
"""Runs GNATprove on the units of proof/projects.toml.

    prove.py [NAME...]            checks; fails if a check is unproved that
                                  proof/unproved.txt does not list, or if a
                                  listed one is proved now
    prove.py --update [NAME...]   writes the list

A line of the list names a check that nobody has proved yet: project, file,
subprogram or line text, kind of check. It is a debt, not a justification; the
sources contain neither assumptions nor justified messages.

The analysis runs with the host's Ada runtime, as the units depend on nothing
of the target but System and the settings.

A project with "client" is a directory of packages that use a runtime ("units":
only these of them). They are proved as an application is, against each runtime
of "leaves": the project uses the runtime crate, and GNATprove sees only the
specifications of the runtime.
"""
import argparse
import itertools
import os
import re
import shutil
import subprocess
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_leaves  # noqa: E402
import rts  # noqa: E402

ROOT = os.path.dirname(HERE)
LIST = f'{ROOT}/proof/unproved.txt'

PROJECT = '''project Proof is
   for Source_Dirs use ("src");
   for Object_Dir use "obj";
   package Compiler is
      for Default_Switches ("Ada") use ("-gnatg", "-gnat2022", "-gnatws");
   end Compiler;
end Proof;
'''


CLIENT = '''with "runtime_build.gpr"; %swith "target_options.gpr";
project Client is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Source_Dirs use ("%s");
   for Object_Dir use "obj";
   for Create_Missing_Dirs use "True";
   package Builder renames Target_Options.Builder;
   package Compiler extends Target_Options.Compiler is
      for Default_Switches ("Ada") use ("-gnat2022");
   end Compiler;
end Client;
'''


def spec_file(unit):
    """The name of the file with the specification of a unit"""
    if unit.split('.')[0] in ('ada', 'gnat', 'interfaces', 'system'):
        return subprocess.run(['llvm-gnatkr', unit + '.ads'], capture_output=True,
                              text=True, check=True).stdout.strip()
    return unit.replace('.', '-') + '.ads'


def path_of(leaf, name):
    """The file of the runtime with this name"""
    crate, sub, _ = leaf.found[name]
    return f'{leaf.place(f"leaves/{crate}" if crate == leaf.crate else crate, sub)}/{name}'


def closure(leaf, units):
    """The files of the runtime that the units need, except those the host's
    runtime has in the same form."""
    host = {'system.ads', 'interfac.ads', 's-stoele.ads', 's-stoele.adb',
            's-maccod.ads', 'ada.ads'}
    todo, done = list(units), set()
    while todo:
        f = todo.pop()
        if f in done or f in host or f not in leaf.found:
            continue
        done.add(f)
        text = open(path_of(leaf, f)).read()
        other = f[:-4] + ('.adb' if f.endswith('.ads') else '.ads')
        todo.append(other)
        for m in re.finditer(r'^\s*(?:private\s+|limited\s+)*with\s+([^;]+);', text, re.M):
            for name in m[1].split(','):
                name = name.strip().lower()
                while re.fullmatch(r'[\w.]+', name):
                    todo.append(spec_file(name))
                    if '.' not in name:
                        break
                    name = name.rsplit('.', 1)[0]
    return done


def messages(name, work, project, level, units, folders, jobs, env=None):
    """Runs GNATprove -> set of unproved checks, number of checks"""
    #  A level gives each prover 1 or 5 seconds, and a slower machine then fails
    #  to prove what another one just managed
    cmd = ['gnatprove', '-P', f'{work}/{project}.gpr', f'--level={level}',
           '--timeout=20', f'-j{jobs}', '--report=fail', '--output=oneline', '--checks-as-errors=off',
           '-u'] + units
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    text = r.stdout + r.stderr
    result = f'{work}/obj/gnatprove/gnatprove.out'
    m = re.search(r'^Total\s+(\d+)', open(result).read() if os.path.exists(result) else '', re.M)
    if r.returncode or not m or int(m[1]) == 0:
        print(text)
        sys.exit(f'{name}: GNATprove failed')
    unproved = set()
    for line in text.splitlines():
        m2 = re.match(r'^([\w-]+\.ad[sb]):(\d+):\d+: (?:high|medium|low): (.*)$', line)
        if m2:
            path = [f'{d}/{m2[1]}' for d in folders if os.path.exists(f'{d}/{m2[1]}')]
            source = open(path[0]).read().splitlines()[int(m2[2]) - 1].strip() if path else m2[2]
            what = re.sub(r', cannot prove .*| \[.*', '', m2[3])
            what = re.sub(r' \(e\.g\..*', '', what)
            unproved.add(f'{name} | {m2[1]} | {source} | {what}')
            print('   ', line)
    return unproved, int(m[1])


def prove_client(name, spec, jobs):
    """-> set of unproved checks, number of checks"""
    folder = f'{ROOT}/{spec["client"]}'
    files = sorted(os.listdir(folder))
    units = spec.get('units', [f for f in files
                               if f.endswith('.adb') or f[:-4] + '.adb' not in files])
    unproved, total = set(), 0
    for n, (leaf, variant) in enumerate(itertools.product(
            spec.get('leaves', [spec.get('leaf')]), spec.get('variants', [{}]))):
        settings = {k: str(v) for k, v in variant.items()}
        work = f'{rts.OUT}/proof/{name}-{n}'
        runtime = f'{work}/runtime'
        env, _ = rts.prepare(leaf, settings, runtime)
        tasking = os.path.exists(f'{runtime}/ravenscar_build.gpr')
        rts.gprbuild(f'{runtime}/{"ravenscar" if tasking else "runtime"}_build.gpr',
                     env, jobs, False)
        rts.write(f'{work}/client.gpr',
                  CLIENT % ('with "ravenscar_build.gpr"; ' if tasking else '', folder))
        found, checks = messages(name, work, 'client', spec.get('level', 1), units,
                                 [folder], jobs, env)
        check_analyzed(name, work, units, folder)
        unproved |= found
        total += checks
    return unproved, total


def check_analyzed(name, work, units, folder):
    """Stops if GNATprove has left out a part of a unit: it does that without a
    message where SPARK_Mode is missing, and reports success. Instances of the
    runtime's generic units may be left out."""
    def is_instance(part):
        if part[3]:
            return True
        text = open(f'{folder}/{part[1]}').read().split('\n', int(part[2]) - 1)[-1]
        return re.search(r'\bis\s+new\b', text.split(';')[0]) is not None

    text = open(f'{work}/obj/gnatprove/gnatprove.out').read()
    done = {}
    for report in re.split(r'^in unit ', text, flags=re.M)[1:]:
        m = re.match(r'([\w.]+), (\d+) subprograms and packages out of', report)
        if m:
            left_out = re.finditer(r'^  \S+ at ([\w.-]+):(\d+)(, instantiated at \S+)? skipped',
                                   report, re.M)
            done[m[1]] = int(m[2]) and all(is_instance(x) for x in left_out)
    for unit in units:
        if not done.get(unit[:-4].replace('-', '.')):
            sys.exit(f'{name}: GNATprove has not analyzed all of {unit}')


def runs(spec):
    return len(spec.get('leaves', [0])) * len(spec.get('variants', [{}]))


def prove(name, spec, jobs):
    """-> set of unproved checks, number of checks"""
    if 'client' in spec:
        return prove_client(name, spec, jobs)
    match = re.fullmatch('(light_tasking|light|embedded)_(.*)', spec['leaf'])
    leaf = gen_leaves.Leaf(gen_leaves.load(f'families/{match[2]}.toml'), match[1])
    files = closure(leaf, spec['units'])
    unproved, total = set(), 0
    for n, variant in enumerate(spec.get('variants', [{}])):
        work = f'{rts.OUT}/proof/{name}-{n}'
        if os.path.isdir(f'{work}/src'):
            shutil.rmtree(f'{work}/src')
        os.makedirs(f'{work}/src')
        with open(f'{ROOT}/leaves/{spec["leaf"]}/alire.toml', 'rb') as f:
            manifest = tomllib.load(f)
        values = rts.config(manifest, {k: str(v) for k, v in variant.items()})
        rts.write_config(spec['leaf'], manifest['version'], values, f'{work}/config')
        shutil.copy(f'{work}/config/{spec["leaf"]}_config.ads', f'{work}/src')
        for f in files:
            shutil.copy(path_of(leaf, f), f'{work}/src')
        rts.write(f'{work}/proof.gpr', PROJECT)
        found, checks = messages(name, work, 'proof', spec.get('level', 1), spec['units'],
                                 [f'{work}/src'], jobs)
        unproved |= found
        total += checks
    return unproved, total


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--update', action='store_true')
    p.add_argument('-j', '--jobs', default='2')
    p.add_argument('names', nargs='*')
    args = p.parse_args()
    projects = gen_leaves.load('proof/projects.toml')
    listed = set(open(LIST).read().splitlines()) if os.path.exists(LIST) else set()
    result, bad = set(), 0
    names = args.names or list(projects)
    for name in names:
        unproved, total = prove(name, projects[name], args.jobs)
        result |= unproved
        print(f'{name}: {total} checks in {runs(projects[name])} variants, '
              f'{len(unproved)} different ones unproved')
    old = {x for x in listed if x.split(' | ')[0] in names}
    if args.update:
        rest = listed - old
        with open(LIST, 'w') as f:
            f.write(''.join(x + '\n' for x in sorted(rest | result)))
        return
    for x in sorted(result - old):
        bad += 1
        print(f'new unproved check: {x}')
    for x in sorted(old - result):
        bad += 1
        print(f'proved now, remove it from proof/unproved.txt: {x}')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
