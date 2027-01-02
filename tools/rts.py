#!/usr/bin/env python3
"""Builds a runtime with a test program, and runs it in a simulator.

    rts.py build RUNTIME TEST [NAME=VALUE...]    writes OUT/RUNTIME/TEST/<test>.elf
    rts.py run   RUNTIME TEST [NAME=VALUE...]    builds it, runs it, checks it
    rts.py lib   RUNTIME [NAME=VALUE...]         only the runtime library

NAME=VALUE sets a configuration variable of the crate, as [configuration.values]
does in the alire.toml of an application. RUNTIME is <profile>_<family>, for
example light_tasking_rp2040: the crate leaves/rp2040_rts with this profile. TEST
is one of tests/. The tool does what Alire does before a build (it writes
gnat_config/ and the runtime directories), but in a copy of the crate, so that
the checkout stays clean and several builds can run at the same time.

The compiler and gprbuild are taken from PATH. RTS_COMPILER=gcc in the
environment builds with GNAT with GCC (arm-eabi-gcc, avr-gcc, riscv64-elf-gcc,
xtensa-esp32-elf-gcc) instead of GNAT-LLVM. The tools that look at the result
are those of LLVM (llvm-nm, llvm-readelf, llvm-objcopy) in both cases.
"""
import argparse
import os
import re
import subprocess
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_leaves  # noqa: E402
import simulate  # noqa: E402

ROOT = os.path.dirname(HERE)
COMPILER = os.environ.get('RTS_COMPILER', 'llvm')
OUT = os.environ.get('RTS_OUT', os.path.join(ROOT, 'out'))


def write(path, text):
    """Keeps the time stamp of a file that does not change."""
    if os.path.exists(path) and open(path).read() == text:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


def config(manifest, settings):
    """The variables with their values, checked as Alire checks them."""
    out = {}
    for name, v in manifest['configuration']['variables'].items():
        value = settings.pop(name, None)
        kind = v['type']
        if value is None:
            if 'default' not in v:
                sys.exit(f'{name} has no default')
            value = v['default']
        elif kind == 'Integer':
            value = int(value.replace('_', ''))
        elif kind == 'Boolean':
            value = {'true': True, 'false': False}[value.lower()]
        if kind == 'Integer' and not v.get('first', value) <= value <= v.get('last', value):
            sys.exit(f'{name}={value} is out of range')
        if kind == 'Enum' and value not in v['values']:
            sys.exit(f'{name}={value}: not one of {", ".join(v["values"])}')
        out[name] = (kind, value, v)
    if settings:
        sys.exit(f'no such variable: {", ".join(settings)}')
    return out


def examples(leaf):
    """Values for the variables without a default"""
    profile, family = gen_leaves.split_name(leaf)
    found = gen_leaves.variables(gen_leaves.load(f'families/{family}.toml'))
    return {n: str(v['example'][profile]) for n, v in found.items() if profile in v['example']}


def adalib(work, leaf, settings, build):
    """Where the libraries of a runtime are: as Runtime_Dir in its target_options.gpr"""
    profile, family = gen_leaves.split_name(leaf)
    name = f'{profile}-{COMPILER}'
    device = gen_leaves.load(f'families/{family}.toml').get('mcu')
    if device:
        name += '-' + {**examples(leaf), **settings}[device]
    return f'{work}/rts/{"" if build == "release" else build + "/"}{name}/adalib'


def write_config(crate, version, variables, where):
    """The two files that Alire generates from the variables."""
    cfg = gen_leaves.ada_name(crate) + '_Config'
    ads = f'''pragma Restrictions (No_Elaboration_Code);
pragma Style_Checks (Off);

package {cfg} is
   pragma Pure;

   Crate_Version : constant String := "{version}";
   Crate_Name : constant String := "{crate}";

'''
    gpr = f'''abstract project {cfg} is
   Crate_Version := "{version}";
   Crate_Name := "{crate}";

'''
    for n, (kind, value, v) in variables.items():
        if kind == 'Enum':
            ads += f'   type {n}_Kind is ({", ".join(v["values"])});\n'
            ads += f'   {n} : constant {n}_Kind := {value};\n\n'
            gpr += f'   type {n}_Kind is ({", ".join(chr(34) + x + chr(34) for x in v["values"])});\n'
            gpr += f'   {n} : {n}_Kind := "{value}";\n\n'
        elif kind == 'Integer':
            for b in ('first', 'last'):
                if b in v:
                    ads += f'   {n}_{b.capitalize()} : constant := {v[b]};\n'
            ads += f'   {n} : constant := {value};\n\n'
            gpr += f'   {n} := "{value}";\n\n'
        else:
            #  "True" and "False" in both files, as Alire writes them
            ads += f'   {n} : constant {kind} := {value};\n\n'
            gpr += f'   {n} := "{value}";\n\n'
    write(f'{where}/{crate}_config.ads', ads + f'end {cfg};\n')
    write(f'{where}/{crate}_config.gpr', gpr + f'end {cfg};\n')


def prepare(leaf, settings, work):
    """A copy of the crate, ready to be built with this profile."""
    profile, family = gen_leaves.split_name(leaf)
    crate = gen_leaves.crate_name(family)
    source = f'{ROOT}/leaves/{crate}'
    if not os.path.isdir(f'{source}/{profile}'):
        sys.exit(f'no runtime {leaf}')
    with open(f'{source}/alire.toml', 'rb') as f:
        manifest = tomllib.load(f)
    for folder, _, files in os.walk(source):
        sub = os.path.relpath(folder, source)
        if sub.split(os.sep)[0] in gen_leaves.WRITTEN:
            continue
        for name in files:
            write(os.path.join(work, sub, name), open(os.path.join(folder, name)).read())
    variables = config(manifest, {**examples(leaf), **settings})
    write_config(crate, manifest['version'], variables, f'{work}/gnat_config')
    env = dict(os.environ, RTS_ROOT=ROOT, RTS_PROFILE=profile)
    paths = set()
    for pin in manifest['pins']:
        for name, p in pin.items():
            env[name.upper() + '_ALIRE_PREFIX'] = f'{ROOT}/{name}'
            paths.add(f'{ROOT}/{name}')
    subprocess.run(['sh', 'gen-ada-source-path.sh', 'pre-build'], cwd=work, env=env, check=True)
    env['GPR_PROJECT_PATH'] = ':'.join([work] + sorted(paths))
    return env, variables


APP = '''--  Written by tools/rts.py
with "runtime_build.gpr";
with "ravenscar_build.gpr";
with "target_options.gpr";
project Test_App is
   for Languages use ({langs});
   for Target use Target_Options.Target_Name;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Source_Dirs use ({dirs});
   for Object_Dir use "obj";
   for Exec_Dir use ".";
   for Create_Missing_Dirs use "True";
   for Main use ("{main}.adb");
   package Builder extends Target_Options.Builder is
      for Executable ("{main}.adb") use "{main}.elf";
   end Builder;
   package Compiler extends Target_Options.Compiler is
      for Default_Switches ("Ada") use
        ("{opt}", "-g", "-gnata", "-gnatwa", "-gnatw.X");
      for Default_Switches ("C") use ("{opt}", "-g");
   end Compiler;
   package Binder is
      for Default_Switches ("Ada") use ({bind});
   end Binder;
   package Linker is
      for Default_Switches ("Ada") use Target_Options.Linker_Switches
        & ("-Wl,-Map=" & Project'Project_Dir & "{main}.map"{link});
   end Linker;
end Test_App;
'''


def gprbuild(project, env, jobs, verbose):
    cmd = ['gprbuild', '-p', f'-j{jobs}', '-P', project]
    if COMPILER == 'llvm':
        cmd.insert(2, '--target=llvm')      # else GPRbuild warns about assembler
    if not verbose:
        cmd.insert(1, '-q')
    r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.stdout.strip():
        print(r.stdout.rstrip())
    if r.returncode:
        sys.exit(f'gprbuild failed: {project}')


def check_hooks(elf, adalib):
    """A weak reference takes no object out of a library. Whoever calls an
    optional routine that way, as the start-up code calls the clock set-up, must
    also ask the linker for it; else the image lacks it without any message."""
    def symbols(path):
        r = subprocess.run(['llvm-nm', path], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                           text=True, check=True)
        return [line.split() for line in r.stdout.splitlines() if line and not line.endswith(':')]
    weak, defined = set(), set()
    for lib in os.listdir(adalib):
        if lib.endswith('.a'):
            for s in symbols(f'{adalib}/{lib}'):
                if len(s) == 2 and s[0] in 'wv':
                    weak.add(s[1])
                elif len(s) == 3 and s[1] in 'TDBR':
                    defined.add(s[2])
    there = {s[2] for s in symbols(elf) if len(s) == 3 and int(s[0], 16)}
    lost = sorted((weak & defined) - there)
    if lost:
        sys.exit(f'{elf}: the runtime has {", ".join(lost)}, but the image does not')


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('command', choices=['lib', 'build', 'run'])
    p.add_argument('leaf')
    p.add_argument('rest', nargs='*')
    p.add_argument('-j', '--jobs', default='4')
    p.add_argument('-v', '--verbose', action='store_true')
    p.add_argument('--write-checks', action='store_true',
                   help='write the names of the checks to checks.txt of the test, for the sheets of tools/board.py')
    p.add_argument('--name', help='name of the work directory; default: made of the settings')
    p.add_argument('--signal', default=f'{ROOT}/tests/signal_none', help='how a test shows its result')
    p.add_argument('--extra', help='one more source directory for the test')
    p.add_argument('--timeout', type=float, default=0)
    args = p.parse_args()
    settings, words = {}, []
    for a in args.rest:
        if '=' in a:
            k, v = a.split('=', 1)
            settings[k] = v
        else:
            words.append(a)
    tag = args.name or '-'.join([args.leaf] + [f'{k}_{v}' for k, v in sorted(settings.items())]
                                + [os.environ[x] for x in ('RTS_BUILD', 'RTS_COMPILER') if x in os.environ])
    work = f'{OUT}/{tag}/runtime'
    env, variables = prepare(args.leaf, settings, work)
    if args.command == 'lib':
        gprbuild(f'{work}/ravenscar_build.gpr', env, args.jobs, args.verbose)
        return
    if len(words) != 1:
        sys.exit('one test, please')
    test = words[0]
    folder = f'{ROOT}/tests/{test}'
    with open(f'{folder}/test.toml', 'rb') as f:
        spec = tomllib.load(f)
    app = f'{OUT}/{tag}/{test}'
    profile, family = gen_leaves.split_name(args.leaf)
    tasking = profile != 'light'
    if profile not in spec.get('profiles', gen_leaves.PROFILES):
        sys.exit(f'{test} is not for the profile {profile}')
    if family not in spec.get('families', [family]):
        sys.exit(f'{test} is not for the family {family}')
    dirs = [folder]
    core = [n for p in tomllib.load(open(f'{work}/alire.toml', 'rb'))['pins']
            for n in p if n.startswith('rts_core_')][0][len('rts_core_'):]
    for d in (family, core, profile, 'tasking' if tasking else 'no_tasking'):
        if os.path.isdir(f'{folder}/{d}'):
            dirs.append(f'{folder}/{d}')
    if spec.get('common', True) and os.path.isdir(f'{ROOT}/tests/common'):
        nowhere = f'{ROOT}/tests/nowhere/{family}'
        dirs += [f'{ROOT}/tests/common', args.signal,
                 nowhere if os.path.isdir(nowhere) else f'{ROOT}/tests/nowhere/default']
        choice = f'{args.signal}/{"tasking" if tasking else "no_tasking"}'
        if os.path.isdir(choice):
            dirs.append(choice)
    if args.extra:
        dirs.append(args.extra)
    write(f'{app}/test_app.gpr', APP.format(
        dirs=', '.join(f'"{d}"' for d in dirs), main=spec['main'],
        opt='", "'.join(spec.get(f'optimize_{COMPILER}', {}).get(
            family, spec.get('optimize', '-O2')).split()),
        langs=', '.join(f'"{x}"' for x in spec.get('languages', ['Ada'])),
        bind=', '.join(f'"{x}"' for x in spec.get('binder', [])) or '',
        link=''.join(f', "{x}"' for x in spec.get('linker', []))))
    elf = f'{app}/{spec["main"]}.elf'
    if os.path.exists(elf):
        os.remove(elf)          # gprbuild does not see a change of a linker script
    gprbuild(f'{app}/test_app.gpr', env, args.jobs, args.verbose)
    check_hooks(elf, adalib(work, args.leaf, settings, os.environ.get('RTS_BUILD', 'release')))
    if args.command == 'build':
        print(elf)
        return
    with open(f'{ROOT}/families/{family}.toml', 'rb') as f:
        simulator = tomllib.load(f).get('simulator')
    result = simulate.run(elf, simulator, {n: v[1] for n, v in variables.items()},
                          spec, args.timeout or spec.get('timeout', 20))
    label = f'{tag} {test}'
    if result.get('skip'):
        print(f'SKIP {label}: {result["skip"]}')
        return
    text = result['console']
    write(f'{app}/console.txt', text)
    print(text.rstrip())
    listed = f'{folder}/checks.txt'
    names = re.findall(r'^ok     (.*)$', text, re.M)
    if args.write_checks:
        write(listed, ''.join(f'{n}\n' for n in names))
    missing = [e for e in spec.get('expect', []) if not re.search(e, text, re.M)]
    refused = [e for e in spec.get('refuse', []) if re.search(e, text, re.M)]
    if missing or refused:
        sys.exit(f'FAIL {label}: missing {missing}, unwanted {refused}')

    #  The LED of a board shows the number of a check. The families test_* are
    #  no boards, and leave out what their simulator does not have.

    if os.path.exists(listed) and 'result' not in spec and not family.startswith('test_') \
            and names != open(listed).read().splitlines():
        sys.exit(f'FAIL {label}: the checks are not those of {listed}; see --write-checks')
    print(f'PASS {label} ({result["simulator"]})')


if __name__ == '__main__':
    main()
