#!/usr/bin/env python3
"""Writes the runtime crates leaves/<profile>_<family> from families/*.toml.

    gen_leaves.py [--check] [FAMILY...]

The generated crates are committed, so that Alire users need no generator. It
also copies version, maintainers and website from release.toml to the alire.toml
of the other crates.
--check changes nothing and fails if a committed crate differs from what its
description says (used in CI).

A leaf crate holds only what depends on the family and the profile: project
files, system.ads, the configuration variables, the list of the sources it
takes from the other crates, and the linker switches.
"""
import argparse
import glob
import json
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SPDX = 'GPL-3.0-or-later WITH GCC-exception-3.1'

PROFILES = {
    'light': dict(level=1, text='no tasking, only local exception handling'),
    'light_tasking': dict(level=2, text='Jorvik tasking, only local exception handling'),
    'embedded': dict(level=3, text='Jorvik tasking, exception propagation, controlled types'),
}


def load(name):
    with open(os.path.join(ROOT, name), 'rb') as f:
        return tomllib.load(f)


ARCHES = load('families/arch.toml')
COMMON = load('families/common.toml')
LLVM = load('compilers/llvm/arch.toml')
GCC = load('compilers/gcc/arch.toml')
COMPILERS = {c: load(f'compilers/{c}/compiler.toml') for c in ('llvm', 'gcc')}
RELEASE = load('release.toml')
assert re.fullmatch(r'\d{4}\.(0[1-9]|1[0-2])\.\d{3}', RELEASE['version']), 'release.toml: yyyy.mm.nnn'
#  Alire writes a version without the zeros in front
VERSION = '.'.join(str(int(x)) for x in RELEASE['version'].split('.'))
#  The lines that all crates have
SHARED = {'version': VERSION, **{k: RELEASE[k] for k in ('maintainers', 'maintainers-logins', 'website')}}
SHARED = {k: f'{k} = {json.dumps(v, ensure_ascii=False)}' for k, v in SHARED.items()}
#  What LLVM lacks; GCC has the same in libgcc
SETS = load('rts_llvm_builtins/sets.toml')
UNWIND = load('rts_llvm_unwind/sets.toml') if os.path.isdir(f'{ROOT}/rts_llvm_unwind') else {}


def licences(crates, more):
    """Of everything in a leaf. The register files say theirs in their first lines."""
    found = more.split(' AND ')[1:]
    for c in crates:
        path = f'{ROOT}/{c}/registers.toml'
        for e in sum(load(path).values(), []) if os.path.exists(path) else []:
            for name in e['file'] if isinstance(e['file'], dict) else [e['file']]:
                with open(f'{ROOT}/{c}/{name}') as f:
                    for tag in re.findall(r'SPDX-License-Identifier: ([^*\n]+)', f.read(2000)):
                        found += tag.strip().split(' AND ')
    return ' AND '.join([SPDX, 'Apache-2.0 WITH LLVM-exception', *sorted(set(found))])


def ada_name(name):
    return '_'.join(p[:1].upper() + p[1:].lower() for p in name.split('_'))


def ada_int(n):
    return f'{n:_}' if n >= 10000 else str(n)


def by_profile(value, profile):
    """A value, or a table with one value per profile (None: not there)."""
    return value.get(profile) if isinstance(value, dict) else value


def comment(text, lead='--  ', width=79):
    out, line = [], lead.rstrip()
    line = lead
    for word in text.split():
        if len(line) + len(word) > width and line != lead:
            out.append(line.rstrip())
            line = lead
        line += word + ' '
    out.append(line.rstrip())
    return '\n'.join(out)


def gpr_list(items, indent):
    """Ada project syntax for a list of strings, one line per few items."""
    items = [f'"{i}"' for i in items]
    if not items:
        return '()'
    out, line = [], ''
    for n, i in enumerate(items):
        i += ')' if n == len(items) - 1 else ','
        if line and len(line) + len(i) + 1 + indent > 77:
            out.append(line)
            line = ''
        line += (' ' if line else '') + i
    out.append(line)
    return '(' + ('\n' + ' ' * (indent + 1)).join(out)


def split_variables(sub):
    """A directory that depends on settings: "devices/{Device}/src" -> parts,
    every second one the name of a variable"""
    return re.split(r'\{(\w+)\}', sub)


class Leaf:
    def __init__(self, family, profile):
        self.fam = family
        self.profile = profile
        self.arch = ARCHES[family['arch']]
        self.tasking = profile != 'light'
        self.llvm = LLVM[family['arch']]
        self.gcc = GCC.get(family['arch'])      # None: for GNAT-LLVM only
        self.compilers = ['llvm'] + (['gcc'] if self.gcc else [])
        self.unwind = UNWIND[self.arch['unwind']] if profile == 'embedded' else None
        self.crate = f'{profile}_{family["name"]}'
        self.cfg = ada_name(self.crate) + '_Config'
        self.files = {}
        self.variables = self.collect_variables()
        self.collect_dirs()
        self.collect_sources()

    #  Configuration variables: those of the family, then the common ones

    def collect_variables(self):
        out = {}
        defaults = {**COMMON['defaults'], **self.fam.get('defaults', {})}
        for source in (self.fam.get('variables', {}), COMMON['variables']):
            for name, v in source.items():
                if self.profile not in v.get('profiles', PROFILES):
                    continue
                if name in self.fam.get('without', []):
                    continue
                v = dict(v)
                v['default'] = by_profile(v.get('default'), self.profile)
                if name in defaults and by_profile(defaults[name], self.profile) is not None:
                    v['default'] = by_profile(defaults[name], self.profile)
                assert v['default'] is not None, (self.crate, name)
                if 'values' in v:
                    v['values'] = by_profile(v['values'], self.profile)
                out.setdefault(name, v)
        return out

    #  Directories: (crate, subdirectory, library), in search order. The board
    #  shadows the core, and the core shadows the common sources.

    def collect_dirs(self):
        a, f = self.arch, self.fam
        crates = f['crates']
        src = f['sources']
        light = not self.tasking
        full = self.profile == 'embedded'
        d = []

        def add(crate, names, lib):
            for n in names:
                d.append((crates.get(crate, crate), n, lib))

        for part in ('support', 'core'):
            add(part, src.get(part, []), 'gnat')
            extra = src.get(self.profile, {})
            add(part, extra.get(part, []), 'gnat')
            if self.tasking:
                add(part, src['tasking'].get(part, []), 'gnarl')
        add('rts_sources', ['machine'], 'gnat')
        if self.tasking:
            add('rts_sources', ['machine_tasking'], 'gnarl')
        if full:
            add('rts_sources', ['machine_embedded'], 'gnat')
        n = a.get('sources', a['bits'])
        gnat = ['embedded', 'embedded_only', f'word{n}_embedded'] if full else ['light']
        gnat += [] if light else ['tasking']
        gnat += ['light_only'] if light else [] if full else ['light_tasking_only']
        gnat += [f'word{n}', f'param{n}' + ('_light' if light else ''), a['fma'],
                 f'sqrt_{a["sqrt_sp"]}sp', f'sqrt_{a["sqrt_dp"]}dp']
        gnat += ['zcx_' + a['unwind']] if full else []
        gnat = f.get('gnat_overlay', []) + gnat + ['common']
        add('rts_sources', ['gnat/' + g for g in gnat], 'gnat')
        if self.tasking:
            gnarl = [src.get('kernel', src['tasking'].get('kernel')),
                     'embedded' if full else 'light_tasking', 'common']
            add('rts_sources', ['gnarl/' + g for g in gnarl], 'gnarl')
        self.dirs = [x for x in d if os.path.isdir(self.place(x[0], x[1]))]
        missing = [x for x in d if x not in self.dirs]
        #  llvm and gcc in a directory hold what differs between the compilers
        self.split = [x for x in self.dirs
                      if x[1] != 'src' and os.path.isdir(f'{self.place(x[0], x[1])}/llvm')]
        optional = {'gnat/no_fma', 'gnat/fma', 'machine_embedded'}
        for x in missing:
            assert x[1] in optional, f'{self.crate}: no directory {x[0]}/{x[1]}'
        self.builtin_set = f.get('builtins', self.llvm['builtins'])

    def place(self, crate, sub):
        """The directory in this checkout; {Variable} stands for its default. The
        directories of all values have to hold files of the same names."""
        sub = re.sub(r'\{(\w+)\}', lambda m: self.variables[m[1]]['default'], sub)
        return os.path.join(ROOT, crate, sub)

    #  Sources: the common units of the profile (rts_sources/lists), and every
    #  file of the directories of core, support and machine

    def collect_sources(self):
        name = {'light': 'light', 'light_tasking': 'light_tasking',
                'embedded': 'embedded'}[self.profile] + str(self.arch['bits'])
        listed = open(f'{ROOT}/rts_sources/lists/{name}.lst').read().split()
        listed = [x for x in listed if not x.endswith('.h')]
        drop = set(self.fam['sources'].get('drop', []))
        drop |= set(self.fam['sources'].get(self.profile, {}).get('drop', []))
        found = {}   # file name -> (crate, dir, lib)
        wanted = set(listed) - drop
        for crate, sub, lib in self.dirs:
            own = not (crate == 'rts_sources' and sub.startswith(('gnat/', 'gnarl/')))
            for f in sorted(os.listdir(self.place(crate, sub))):
                if not f.endswith(('.ads', '.adb', '.c', '.S', '.cpp')):
                    continue
                if own and f not in drop:
                    wanted.add(f)
                if not own and f not in wanted and f not in drop:
                    #  The compiler uses what it can see, listed or not
                    sys.exit(f'{self.crate}: {crate}/{sub}/{f} is visible but not listed')
                found.setdefault(f, (crate, sub, lib))
        for crate, sub, lib in self.split:
            files = [sorted(f for f in os.listdir(f'{self.place(crate, sub)}/{c}'))
                     for c in ('llvm', 'gcc')]
            assert files[0] == files[1] and not set(files[0]) & set(found), (crate, sub)
            wanted |= set(files[0])
            found.update((f, (crate, sub + '/llvm', lib)) for f in files[0])
        #  The leaf itself
        for f in ('system.ads', 'rts_config.ads'):
            wanted.add(f)
            found[f] = (self.crate, 'src', 'gnat')
        lost = sorted(wanted - set(found))
        assert not lost, f'{self.crate}: not found: {lost}'
        self.lib = {'gnat': [], 'gnarl': []}
        for f in sorted(wanted):
            self.lib[found[f][2]].append(f)
        self.found = found
        #  Compiler support routines
        self.builtin_dirs, self.builtin_files = [], []
        if self.builtin_set:
            s = SETS[self.builtin_set]
            files = [f for u in s['use'] for f in SETS[u] if f not in s.get('drop', [])]
            files += s.get('add', [])
            assert len(files) == len(set(files)), self.crate
            base = [os.path.splitext(f)[0] for f in files]
            twice = {b for b in base if base.count(b) > 1}
            assert not twice, f'{self.builtin_set}: {twice}'
            self.builtin_dirs = s['dirs']
            for f in files:
                assert any(os.path.exists(f'{ROOT}/rts_llvm_builtins/{d}/{f}')
                           for d in s['dirs']), (self.builtin_set, f)
            clash = {os.path.splitext(f)[0] for f in self.lib['gnat']} & set(base)
            assert not clash, f'{self.crate}: {clash}'
            self.builtin_files = files
        self.unwind_files = self.unwind['files'] if self.unwind else []
        #  For GCC only: C and assembler, so that ada_source_path does not
        #  depend on the compiler
        self.gcc_dirs, self.gcc_files = [], []
        if self.gcc:
            self.gcc_dirs += ['gcc_atomics'] if self.gcc.get('atomics') else []
            self.gcc_dirs += ['gcc_unwind'] if self.unwind else []
            self.gcc_dirs += ['gcc_dwarf'] if self.gcc_dwarf() else []
        for sub in self.gcc_dirs:
            names = os.listdir(f'{ROOT}/rts_sources/{sub}')
            assert all(f.endswith(('.c', '.h')) and f not in found for f in names), (self.crate, sub)
            self.gcc_files += sorted(f for f in names if f.endswith('.c'))
        #  Objects are named after their sources
        names = [os.path.splitext(f)[0] for f in self.builtin_files + self.unwind_files]
        assert len(names) == len(set(names)), self.crate

    #  Output

    def write(self, name, text, mode=0o644):
        self.files[name] = (text if text.endswith('\n') else text + '\n', mode)

    def head(self, c='--  '):
        return (f'{c}SPDX-License-Identifier: {SPDX}\n'
                f'{c.rstrip()}\n{c}Generated by tools/gen_leaves.py from\n'
                f'{c}families/{self.fam["name"]}.toml. Do not edit.\n')

    def generate(self):
        self.gen_alire()
        self.gen_system()
        self.gen_config()
        self.gen_target_options()
        self.gen_runtime_build()
        if self.tasking:
            self.gen_ravenscar_build()
        self.gen_paths()
        return self.files

    def gen_alire(self):
        f = self.fam
        crates = ['rts_sources', 'rts_llvm_builtins'] + (['rts_llvm_unwind'] if self.unwind else [])
        crates += dict.fromkeys(f['crates'].values())
        t = self.head('#  ')
        p = PROFILES[self.profile]
        profile = self.profile.replace('_', '-')
        t += f'''
name = "{self.crate}"
description = "{(f['title'] + ' runtime, ' + profile + ' profile')[:72]}"
long-description = """
The Ada runtime for {f['description']}, profile `{profile}`: {p['text']}.

{'For GNAT-LLVM, or GNAT with GCC.' if self.gcc else 'For GNAT-LLVM only.'} README.md and docs/chips of the repository say
how to use it, docs/STATUS.md what has been tested on a board.
"""
{SHARED['version']}
licenses = "{licences(dict.fromkeys(f['crates'].values()), f.get('licenses', ''))}"
authors = ["AdaCore", "Free Software Foundation", "Ada-Machine contributors"]
{SHARED['maintainers']}
{SHARED['maintainers-logins']}
{SHARED['website']}
tags = ["embedded", "runtime", "{f['name'].replace('_', '-')}"]
project-files = [{', '.join('"%s"' % x for x in ['runtime_build.gpr'] + (['ravenscar_build.gpr'] if self.tasking else []))}]

#  1 = light, 2 = light-tasking, 3 = embedded; each has all of the ones before.
#  A library that needs tasks depends on ada_machine_rts = ">=2.0.0"
provides = ["ada_machine_rts={p['level']}.0.0"]

[configuration]
output_dir = "gnat_config"
generate_c = false
'''
        for n, v in self.variables.items():
            t += f'\n{comment(v["help"], "#  ")}\n[configuration.variables.{n}]\ntype = "{v["type"]}"\n'
            if v['type'] == 'Enum':
                t += 'values = [' + ', '.join(f'"{x}"' for x in v['values']) + ']\n'
                if len(v['values']) > 6:
                    t = t[:t.rindex('values = [')] + 'values = [\n' + wrap_toml(v['values']) + ']\n'
            for k in ('first', 'last'):
                if k in v:
                    t += f'{k} = {v[k]}\n'
            d = v['default']
            t += f'default = {"true" if d is True else "false" if d is False else d if isinstance(d, int) else chr(34) + d + chr(34)}\n'
        if self.gcc:
            t += f'''
#  The project of the application names the crate of its compiler: "gnat" alone
#  gives the native one. The values are for gnat_llvm and for the crate of GNAT
#  for this target.
[gpr-externals]
RTS_COMPILER = ["llvm", "gcc"]

[[depends-on]]
{COMPILERS['gcc']['crate']} = "{COMPILERS['gcc']['crate_version']}"
'''
        else:
            t += f'''
[[depends-on]]
{COMPILERS['llvm']['crate']} = "{COMPILERS['llvm']['crate_version']}"
'''
        #  Exactly this version: the lists of the sources are only right for it
        t += ''.join(f'{c} = "={VERSION}"\n' for c in crates)
        t += '''
#  A program has one runtime
[[forbids]]
ada_machine_rts = "*"

#  The place of the other crates is known only when Alire has fetched them
[[actions]]
type = "post-fetch"
command = ["sh", "gen-ada-source-path.sh", "post-fetch"]

[[actions]]
type = "pre-build"
command = ["sh", "gen-ada-source-path.sh", "pre-build"]

#  Only in the repository: a release has no pins
[[pins]]
'''
        t += ''.join(f'{c} = {{ path = "../../{c}" }}\n' for c in crates)
        self.write('alire.toml', t)

    def gen_system(self):
        f = self.fam
        light = self.profile == 'light'
        full = self.profile == 'embedded'
        pr = f.get('priorities', {})
        rs = []
        if not full:
            rs.append(('pragma Restrictions (No_Exception_Propagation);',
                       'Only local exception handling is supported in this profile'))
        rs.append(('pragma Restrictions (No_Exception_Registration);',
                   'Only needed by exception streams, which this run time does not support'))
        if not full:
            rs.append(('pragma Restrictions (No_Implicit_Dynamic_Code);',
                       'No access to nested subprograms: the compiler would have to build '
                       '"trampolines"'))
            rs.append(('pragma Restrictions (No_Finalization);',
                       'Controlled types are not supported in this run time'))
        if light:
            rs.append(('pragma Restrictions (No_Tasking);',
                       'Tasking is not supported in this run time'))
        else:
            rs.append(('pragma Profile (Jorvik);', 'This is a bare metal tasking run time'))
            if not pr.get('task_at_interrupt_priority', True):
                rs.append(('pragma Restrictions (No_Task_At_Interrupt_Priority);',
                           'The context switch runs at the lowest interrupt priority, so a '
                           'task cannot run at one'))
        text = '\n\n'.join(r + '\n' + comment(c) for r, c in rs)
        if light:
            hi, lo = 31, 30
        else:
            hi = pr.get('max_interrupt_priority', 255)
            lo = hi - pr['interrupt_levels']
        sub = {
            'title': f'({f["title"]}, {self.profile.replace("_", "-")})',
            'restrictions': text,
            'tick': '0.0' if light else f.get('tick', '0.000_001'),
            'max_priority': str(lo), 'max_interrupt_priority': str(hi),
            'default_priority': str(lo // 2),
            # light also is Always_Compatible_Rep: only the full profile lets
            # programs take the access of nested subprograms. As pairs of code
            # and frame they need no trampoline, which LLVM lacks on Arm.
            'tasking': str(self.tasking), 'light': str(not full),
            'atomic_primitives': str(self.arch.get('atomic_primitives', True)),
        }
        t = open(f'{ROOT}/rts_sources/templates/' + f.get('system_template', 'system.ads.in')).read()
        for k, v in sub.items():
            t = re.sub(r'\{\{%s(:[^}]*)?\}\}' % k,
                       lambda m: format(v, m[1][1:]) if m[1] else v, t)
        assert '{{' not in t
        self.write('src/system.ads', t)

    def gen_config(self):
        t = self.head()
        t += f'''--
--  Rts_Config: the settings of this runtime, for the common units, which do
--  not know the name of the crate. Applications set them in their alire.toml:
--
--     [configuration.values]
--     {self.crate}.{next(iter(self.variables))} = ...

pragma Restrictions (No_Elaboration_Code);

{"".join(f"with {u};" + chr(10) for u in [self.cfg] + self.fam.get("config", {}).get("with", []))}
package Rts_Config is
   pragma Pure;

   package Cfg renames {self.cfg};

'''
        for n, v in self.variables.items():
            if v['type'] == 'Enum' or v['type'] == 'String':
                continue
            kind = 'Boolean ' if v['type'] == 'Boolean' else ''
            value = self.fam.get('config', {}).get('values', {}).get(n, f'Cfg.{n}')
            t += f'   {n} : constant {kind}:=\n     {value.strip()};\n'
        have = set(self.variables)
        for n, v in COMMON['fixed'].items():
            if n not in have:
                v = by_profile(self.fam.get('fixed', {}).get(n, v), self.profile)
                kind = 'Boolean ' if isinstance(v, bool) else ''
                t += f'   {n} : constant {kind}:= {v if isinstance(v, bool) else ada_int(v)};\n'
        t += '\nend Rts_Config;\n'
        self.write('src/rts_config.ads', t)

    def gen_target_options(self):
        a, f = self.arch, self.fam
        full = self.profile == 'embedded'
        asm = f.get('asm', {})
        defs = [f'-D{k}={v}' for k, v in asm.get('defines', {}).items()]
        defs += [f'-DRTS_TASKING={int(self.tasking)}', f'-DRTS_UNWIND={int(full)}']
        opt = f.get('optimize', '-O2')
        t = self.head() + f'''--
--  Switches that every object of an image has to share, whether it belongs to
--  the runtime or to the application. An application renames the packages:
--
--     package Builder renames Target_Options.Builder;
--     package Compiler extends Target_Options.Compiler is ... end Compiler;
--     package Linker   renames Target_Options.Linker;

{self.withs(ld=True)}with "gnat_config/{self.crate}_config.gpr";

abstract project Target_Options is

   type Build_Kind is ("release", "debug", "checked");
   Build : Build_Kind := external ("RTS_BUILD", "release");
   --  How the runtime itself is compiled: "debug" without optimization,
   --  "checked" with run-time checks and assertions

'''
        t += self.gen_compiler()
        t += '''   Section_Switches := ("-ffunction-sections", "-fdata-sections");
'''
        self.write('ada_target_properties', open(f'{ROOT}/families/{a["properties"]}').read())
        properties = '("-gnateT=" & Project\'Project_Dir & "ada_target_properties")'
        t += f'''   Ada_Switches := Target_Ada & Section_Switches;

   --  GNATprove accepts no switches for the code. But it has to know the sizes
   --  and alignments of the chip's types instead of those of the host.
   GPR_Tool := external ("GPR_TOOL", "");
   case GPR_Tool is
      when "gnatprove" =>
         Ada_Switches :=
           {properties};
      when others      => null;
   end case;

'''
        t += f'''   C_Switches   := Target_C & Section_Switches & ("-ffreestanding");

   Optimize := ("{opt}", "-g");
   Checks   := ("-gnatp", "-gnatn2");
   case Build is
      when "release" => null;
      when "debug"   => Optimize := ("-O0", "-g");
      when "checked" => Checks := ("-gnata", "-gnatn2");
   end case;

   Rts_Ada_Switches := Ada_Switches & Optimize & Checks
     & ("-gnatg", "-gnatyN", "-gnatws", "-nostdinc");
   Rts_C_Switches   := C_Switches & Optimize & Rts_C
     & ("-fno-builtin", "-fomit-frame-pointer", "-std=c11",
        "-fvisibility=hidden", "-DVISIBILITY_HIDDEN",
        "-DIN_RTS", "-Dinhibit_libc");
   Rts_Asm_Switches := Target_C & ("-g")
     & {gpr_list(defs, 7)};

   package Builder is
      for Global_Compilation_Switches ("Ada")     use Ada_Switches;
      for Global_Compilation_Switches ("C")       use C_Switches;
      for Global_Compilation_Switches ("Asm_Cpp") use Target_C;
   end Builder;

   --  GPRbuild has no description of clang for these targets

   package Compiler is
      for Driver ("C") use C_Driver;
      for Leading_Required_Switches ("C") use ("-c");
      for Object_File_Suffix ("C") use ".o";
      for Object_File_Switches ("C") use ("-o", "");
      for Dependency_Switches ("C") use ("-MMD", "-MF", "");
      for Driver ("Asm_Cpp") use C_Driver;
      for Leading_Required_Switches ("Asm_Cpp") use
        ("-c", "-x", "assembler-with-cpp");
      for Object_File_Suffix ("Asm_Cpp") use ".o";
      for Object_File_Switches ("Asm_Cpp") use ("-o", "");
   end Compiler;

'''
        t += self.gen_linker() + '\nend Target_Options;\n'
        self.write('target_options.gpr', t)

    def gen_compiler(self):
        """What depends on the compiler: its names, and the switches"""
        f, llvm, gcc = self.fam, self.llvm, self.gcc
        strict = f.get('strict_align', False)
        t = ''
        if 'mcu' in f:      # the variable that chooses the processor
            t += f'   Mcu := {self.cfg}.{f["mcu"]};\n\n'
        used = {v for _, s, _ in self.dirs for v in split_variables(s)[1::2]}
        t += ''.join(f'   {v} := {self.cfg}.{v};\n' for v in sorted(used)) + ('\n' if used else '')
        kinds = ', '.join(f'"{c}"' for c in self.compilers)
        t += f'''   type Compiler_Kind is ({kinds});
   Compiler_Name : Compiler_Kind := external ("RTS_COMPILER", "llvm");
   --  ''' + ('GNAT-LLVM, or GNAT with GCC' if gcc else 'GNAT-LLVM only') + '''

   Target_Name := "";    --  as GPRbuild calls it
   C_Driver    := "";
   Target_Ada  := ();
   Target_C    := ();
   Target_Link := ();
   Rts_C       := ();    --  more for the C files of the runtime
   No_Calls    := ();    --  a loop must not become a call of memcpy
   Link        := ();
   Libraries   := ();    --  of the compiler

   case Compiler_Name is
'''

        def device(key, table):
            return f'\n           & ("{table[key]}" & Mcu)' if 'mcu' in f else ''

        def names(items):
            return gpr_list(items, 11)

        ada = [f'--target={llvm["triple"]}'] + llvm['ada'] + (llvm['ada_strict_align'] if strict else [])
        c = [f'--target={llvm["triple"]}'] + llvm['c'] + (llvm['c_strict_align'] if strict else [])
        link = ['-fuse-ld=lld'] + llvm.get('link', []) + (self.unwind['link'] if self.unwind else [])
        properties = ''
        if llvm.get('compiler_properties'):
            properties = '\n           & ("-gnateT=" & Project\'Project_Dir & "ada_target_properties")'
        t += f'''      when "llvm" =>
         Target_Name := "llvm";
         C_Driver    := "clang";
         Target_Ada  :=
           {names(ada)}{device('ada_device', llvm)}{properties};
         Target_C    :=
           {names(c)}{device('c_device', llvm)};
         Target_Link := Target_C;
         Rts_C       := {names(llvm.get('rts_c', []))};
         No_Calls    := ("-fno-builtin");
         Link        :=
           {names(link)};
'''
        if gcc:
            sw = gcc['switches'] + (gcc['strict_align'] if strict else [])
            #  _Unwind_Find_FDE: take ours before the linker sees that of libgcc
            link = ['-Wl,-T,eh-frame-symbols.ld', '-Wl,-u,_Unwind_Find_FDE'] if self.gcc_dwarf() else []
            t += f'''      when "gcc" =>
         Target_Name := "{gcc['target']}";
         C_Driver    := "{gcc['target']}-gcc";
         Target_Ada  :=
           {names(sw)}{device('device', gcc)};
         Target_C    := Target_Ada{' & ' + names(gcc['c']) if 'c' in gcc else ''};
         Target_Link := Target_Ada;
         No_Calls    := ("-fno-tree-loop-distribute-patterns");
         Link        := {names(link)};
         Libraries   := {names(gcc.get('libs', ['-lgcc']))};
'''
        return t + '   end case;\n\n'

    def gcc_dwarf(self):
        return self.profile == 'embedded' and self.arch['unwind'] == 'dwarf'

    def ld_dirs(self):
        """Where linker scripts are: pairs of crate and directory"""
        #  ld/unwind and ld/no_unwind hold what differs if exceptions propagate
        dirs = [(c, d) for c in dict.fromkeys(self.fam['crates'].values())
                for d in ('ld', 'ld/unwind' if self.unwind else 'ld/no_unwind')
                if os.path.isdir(f'{ROOT}/{c}/{d}')]
        if self.unwind and self.arch['unwind'] == 'dwarf':
            dirs.append(('rts_sources', 'ld'))
        return dirs

    def withs(self, ld=False):
        if ld:
            crates = {c for c, _ in self.ld_dirs()}
        else:
            crates = {c for c, _, _ in self.dirs} | {'rts_llvm_builtins'}
            crates |= {'rts_llvm_unwind'} if self.unwind else set()
        return ''.join(f'with "{c}.gpr";\n' for c in sorted(crates))

    def dir_expr(self, crate, sub):
        parts = split_variables(sub)
        parts[1::2] = [f'" & Target_Options.{v} & "' for v in parts[1::2]]
        text = f'{ada_name(crate)}.Dir & "{"".join(parts)}"'
        return text.removesuffix(' & ""')

    def source_dirs(self, lib):
        d = [f'{self.dir_expr(c, s)}' for c, s, l in self.dirs if l == lib]
        d += [self.dir_expr(c, s + '/{Compiler_Name}') for c, s, l in self.split if l == lib]
        return d

    def llvm_dirs(self):
        d = [self.dir_expr('rts_llvm_builtins', s) for s in self.builtin_dirs]
        if self.unwind:
            d.append(self.dir_expr('rts_llvm_unwind', 'libunwind/src'))
        return d

    def gen_runtime_build(self):
        f = self.fam
        dirs = ['"gnat_config"', '"src"'] + self.source_dirs('gnat')
        inc = ['"-I" & ' + self.dir_expr(c, s) for c, s, l in self.dirs
               if any(x.endswith(('.h', '.inc')) for x in os.listdir(self.place(c, s)))]
        more = SETS[self.builtin_set].get('include', []) if self.builtin_set else []
        llvm_inc = ['"-I" & ' + self.dir_expr('rts_llvm_builtins', s) for s in self.builtin_dirs + more]
        llvm_inc += ['"-I" & ' + self.dir_expr('rts_llvm_unwind', 'gnat')] if self.unwind else []
        gcc_inc = ['"-I" & ' + self.dir_expr('rts_sources', 'gcc_unwind')] if self.unwind else []

        def several(items, indent):
            return '(' + (',' + chr(10) + ' ' * (indent + 1)).join(items) + ')' if items else '()'
        gcc_case = '''      when "gcc" =>
         for Source_Dirs use Dirs%s;
         for Source_List_File use "runtime.gnat.gcc.lst";
%s''' % ((chr(10) + '           & ' + several([self.dir_expr('rts_sources', s) for s in self.gcc_dirs], 13))
         if self.gcc_dirs else '',
         f'         Includes := Includes & {several(gcc_inc, 31)};' + chr(10) if gcc_inc else '') if self.gcc else ''
        t = self.head() + f'''--
--  libgnat: the units without tasking and the start-up code; with GNAT-LLVM
--  also the support routines of the compiler.
--  Applications "with" this project{' and ravenscar_build.gpr' if self.tasking else ''}.

{self.withs()}with "target_options.gpr";

project Runtime_Build is

   for Languages use ("Ada", "C", "Asm_Cpp");
   for Target use Target_Options.Target_Name;
   for Runtime ("Ada") use Project'Project_Dir;
   for Library_Name use "gnat";
   for Library_Kind use "static";
   for Library_Dir use "adalib";
   for Object_Dir use "obj/gnat";

   --  In search order: the chip, its processor, then what all have in common.
   --  ada_source_path.in has to name the same directories, except those of one
   --  compiler.
   Dirs :=
     {several(dirs, 5)};
   Includes := {several(inc, 15)};
   case Target_Options.Compiler_Name is
      when "llvm" =>
         --  LLVM has no library of support routines
         for Source_Dirs use Dirs
           & {several(self.llvm_dirs(), 13)};
         for Source_List_File use "runtime.gnat.llvm.lst";
         Includes := Includes
           & {several(llvm_inc, 13)};
{gcc_case}   end case;

   --  An application that proves itself must not analyse the runtime again
   case external ("GPR_TOOL", "") is
      when "gnatprove" => for Externally_Built use "True";
      when others      => null;
   end case;
'''
        t = t.replace('''   case external ("GPR_TOOL", "") is
''', '''   GPR_Tool := external ("GPR_TOOL", "");
   case GPR_Tool is
''')
        cpp = [u for u in self.unwind_files if u.endswith('.cpp')]
        if cpp:
            t += f'''
   --  Not the language C++: applications would be linked with a C++ compiler
   package Naming is
      case Target_Options.Compiler_Name is
         when "llvm" =>
            for Implementation_Exceptions ("C") use
              {gpr_list(cpp, 14)};
         when others => null;
      end case;
   end Naming;
'''
        if self.unwind:
            t += f'''
   --  The unwinder of LLVM. Its unwind.h differs from that of clang.
   Unwind_Includes :=
     ({(',' + chr(10) + '      ').join(['"-I" & ' + self.dir_expr('rts_sources', 'c_shims')]
                                      + ['"-I" & ' + self.dir_expr('rts_llvm_unwind', s) for s in UNWIND['include']])});
   Unwind_Switches := Unwind_Includes
     & {gpr_list(UNWIND['switches'], 7)};
'''
        t += '''
   package Compiler extends Target_Options.Compiler is
      for Default_Switches ("Ada") use Target_Options.Rts_Ada_Switches;
      for Default_Switches ("C") use
        Target_Options.Rts_C_Switches & Includes;
      for Default_Switches ("Asm_Cpp") use
        Target_Options.Rts_Asm_Switches & Includes;

      --  A handler has to find the frames it expects
      for Switches ("a-except.adb") use Target_Options.Rts_Ada_Switches
        & ("-O1", "-fno-inline");
      for Switches ("s-macres.adb") use Target_Options.Rts_Ada_Switches
        & ("-fno-inline");
'''
        for unit, sw in {**COMMON.get('switches', {}), **f.get('switches', {})}.items():
            if unit in self.lib['gnat']:
                base = {'.c': 'C', '.S': 'Asm'}.get(os.path.splitext(unit)[1], 'Ada')
                tail = '' if base == 'Ada' else ' & Includes'
                sw = 'Target_Options.No_Calls' if sw == ['no_calls'] else gpr_list(sw, 10)
                t += f'''      for Switches ("{unit}") use Target_Options.Rts_{base}_Switches{tail}
        & {sw};
'''
        if self.unwind:
            t += f'''
      --  GNAT's personality routine
      for Switches ("raise-gcc.c") use Target_Options.Rts_C_Switches
        & ("-fexceptions", "-funwind-tables", "-std=gnu11",
           "-DGXX_EH_INTEROP=0")
        & ("-I" & {self.dir_expr('rts_sources', 'c_shims')}) & Includes;
'''
            for u in self.unwind['files']:
                kind = os.path.splitext(u)[1]
                base = {'.c': f'Rts_C_Switches & Unwind_Switches\n        & {gpr_list(UNWIND["c"], 10)}',
                        '.S': 'Rts_Asm_Switches & Unwind_Switches',
                        '.cpp': f'C_Switches & Unwind_Switches\n        & {gpr_list(["-x", "c++", "-g", "-fvisibility=hidden"] + UNWIND["cpp"], 10)}'}[kind]
                t += f'''      for Switches ("{u}") use
        Target_Options.{base};
'''
        t += '''   end Compiler;
'''
        if not self.tasking:
            t += self.gen_libraries()
        t += '''
end Runtime_Build;
'''
        self.write('runtime_build.gpr', t)
        names = self.lib['gnat'] + [f'{self.crate}_config.ads']
        self.write('runtime.gnat.llvm.lst', '\n'.join(sorted(names + self.builtin_files + self.unwind_files)))
        if self.gcc:
            self.write('runtime.gnat.gcc.lst', '\n'.join(sorted(names + self.gcc_files)))

    def gen_linker(self):
        """The linker switches with the sizes that follow from the settings."""
        f = self.fam
        cfg = self.cfg
        t = '   --  Sizes for the linker script\n\n'
        syms = []
        table_vars = {}
        #  Alire writes numbers as strings; "case" needs a typed variable only
        #  for exhaustive cases, so all of these have an "others".
        for sym, d in {**COMMON['defsyms'], **f.get('defsyms', {})}.items():
            if d.get('variable') and d['variable'] not in self.variables:
                if 'value' in d:
                    v = by_profile(d['value'], self.profile)
                    syms.append((sym, f'"{v}"'))
                continue
            name = 'Sym_' + ada_name(sym.strip('_'))
            if 'table' in d:
                default = next(iter(d['table'].values()))
                src = d.get('zero_from', d.get('from'))
                t += f'   {name} := "{default}";\n   case {cfg}.{src} is\n'
                groups = {}
                for k, v in d['table'].items():
                    groups.setdefault(v, []).append(k)
                for v, ks in groups.items():
                    lines, line = [], ''
                    for k in ks:
                        item = f'"{k}"'
                        if len(line) + len(item) > 58:
                            lines.append(line.rstrip())
                            line = ''
                        line += item + ' | '
                    lines.append(line.rstrip(' |'))
                    t += '      when ' + '\n         '.join(lines) + f' =>\n         {name} := "{v}";\n'
                t += '   end case;\n'
                if 'zero_from' in d:
                    var = d['variable']
                    t += (f'   case {cfg}.{var} is\n      when "0" => null;\n'
                          f'      when others => {name} := {cfg}.{var} & "{d.get("unit", "")}";\n'
                          '   end case;\n')
                t += '\n'
                syms.append((sym, name))
            elif 'variable' in d:
                unit = f' & "{d["unit"]}"' if d.get('unit') else ''
                syms.append((sym, f'{cfg}.{d["variable"]}{unit}'))
            else:
                syms.append((sym, f'"{by_profile(d["value"], self.profile)}"'))
        script = f['linker']['script']
        if not (isinstance(script, dict) and 'from' in script):
            script = by_profile(script, self.profile)
        elif script['from'] not in self.variables:      # not for this profile
            script = script['table'][f['variables'][script['from']]['default']]
        ld = self.ld_dirs()
        extra = list(by_profile(f['linker'].get('switches', []), self.profile) or [])
        t += '   Script := "%s";\n' % (script if isinstance(script, str) else next(iter(script['table'].values())))
        if not isinstance(script, str):
            t += f'   case {cfg}.{script["from"]} is\n'
            for k, v in script['table'].items():
                t += f'      when "{k}" => Script := "{v}";\n'
            t += '      when others => null;\n   end case;\n'
        lines = [f'"-L" & {ada_name(c)}.Dir & "{s}"' for c, s in ld]
        #  ld/llvm and ld/gcc hold what differs between the linkers
        lines += [f'"-L" & {ada_name(c)}.Dir & "ld/" & Compiler_Name'
                  for c, s in ld if s == 'ld' and os.path.isdir(f'{ROOT}/{c}/ld/llvm')]
        lines += ['"-Wl,-T," & Script']
        lines += [f'"-Wl,--defsym={s}=" & {e}' for s, e in syms]
        lines += [f'"{x}"' for x in extra]
        t += f'''
   Linker_Switches := Target_Link
     & ("-nostdlib", "-nostartfiles", "-Wl,--gc-sections",
        {(',' + chr(10) + '        ').join(lines)})
     & Link;

   package Linker is
      for Default_Switches ("Ada") use Linker_Switches;
   end Linker;
'''
        return t

    def gen_libraries(self):
        """GCC: what follows the program in the command of the linker"""
        if not self.gcc:
            return ''
        libs = ['gnarl', 'gnat'] if self.tasking else ['gnat']
        libs = ''.join(f'               Project\'Project_Dir & "adalib/lib{x}.a",\n' for x in libs)
        return f'''
   --  GNU ld reads each library once, and these need each other: the start-up
   --  code calls the kernel, and libgcc calls routines such as memcpy
   package Linker is
      case Target_Options.Compiler_Name is
         when "gcc" =>
            for Linker_Options use
              ("-Wl,--start-group",
{libs.rstrip()[:-1]})
              & Target_Options.Libraries & ("-Wl,--end-group");
         when others => null;
      end case;
   end Linker;
'''

    def gen_ravenscar_build(self):
        dirs = self.source_dirs('gnarl')
        crates = dict.fromkeys(c for c, _, l in self.dirs if l == 'gnarl')
        withs = ''.join(f'with "{c}.gpr";\n' for c in sorted(crates))
        has_asm = any(x.endswith('.S') for x in self.lib['gnarl'])
        t = self.head() + f'''--
--  libgnarl: the tasking kernel and Ada's tasking units

{withs}with "target_options.gpr";
with "runtime_build.gpr";

project Ravenscar_Build is

   for Languages use ({'"Ada", "Asm_Cpp"' if has_asm else '"Ada"'});
   for Target use Target_Options.Target_Name;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Library_Name use "gnarl";
   for Library_Kind use "static";
   for Library_Dir use "adalib";
   for Object_Dir use "obj/gnarl";

   for Source_Dirs use
     ({(',' + chr(10) + '      ').join(dirs)});
   for Source_List_File use "runtime.gnarl.lst";

   GPR_Tool := external ("GPR_TOOL", "");
   case GPR_Tool is
      when "gnatprove" => for Externally_Built use "True";
      when others      => null;
   end case;

   package Compiler extends Target_Options.Compiler is
      for Default_Switches ("Ada") use Target_Options.Rts_Ada_Switches;
      for Default_Switches ("Asm_Cpp") use Target_Options.Rts_Asm_Switches;

      --  Inline assembler that needs its constants in registers
      for Switches ("s-bbcppr.adb") use Target_Options.Rts_Ada_Switches
        & ("-O2");
'''
        for unit, sw in {**COMMON.get('switches', {}), **self.fam.get('switches', {})}.items():
            if unit in self.lib['gnarl']:
                base = 'Ada' if unit.endswith(('.adb', '.ads')) else 'Asm'
                t += f'''      for Switches ("{unit}") use Target_Options.Rts_{base}_Switches
        & {gpr_list(sw, 10)};
'''
        t += '''   end Compiler;
''' + self.gen_libraries() + '''
end Ravenscar_Build;
'''
        self.write('ravenscar_build.gpr', t)
        self.write('runtime.gnarl.lst', '\n'.join(sorted(self.lib['gnarl'])))

    def gen_paths(self):
        t = self.head('#  ')
        t += '''#
#  Template of ada_source_path, the list of source directories the compiler and
#  the binder read (gen-ada-source-path.sh).
gnat_config
src
'''
        for lib in ('gnat', 'gnarl'):
            t += ''.join(f'@{c}@/{s}\n' for c, s, l in self.dirs if l == lib)
        self.write('ada_source_path.in', t)
        self.write('ada_object_path', 'adalib\n')
        self.write('gen-ada-source-path.sh',
                   open(f'{HERE}/gen-ada-source-path.sh').read(), 0o755)
        self.write('.gitignore', '/ada_source_path\n/adalib/\n/obj/\n/gnat_config/\n/alire/\n/config/\n')


def wrap_toml(values):
    out, line = '', '  '
    for v in values:
        if len(line) + len(v) + 4 > 78:
            out += line.rstrip() + '\n'
            line = '  '
        line += f'"{v}", '
    return out + line.rstrip() + '\n'


def family_names():
    return sorted(f[:-5] for f in os.listdir(f'{ROOT}/families')
                  if f.endswith('.toml') and f not in ('arch.toml', 'common.toml'))


def with_shared_lines(path, text):
    """The alire.toml of a crate that is not generated, with the values of release.toml"""
    for key, line in SHARED.items():
        text, n = re.subn(rf'^{key} = .*$', lambda _: line, text, flags=re.M)
        assert n == 1, f'{path}: {n} lines with {key}'
    return text


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--check', action='store_true')
    p.add_argument('families', nargs='*')
    args = p.parse_args()
    names = args.families or family_names()
    different = 0
    for path in sorted(glob.glob(f'{ROOT}/rts_*/alire.toml')):
        with open(path) as f:
            old = f.read()
        if old != (text := with_shared_lines(path, old)):
            different += 1
            if args.check:
                print(f'differs: {os.path.relpath(path, ROOT)}')
                continue
            with open(path, 'w') as f:
                f.write(text)
    for n in names:
        family = load(f'families/{n}.toml')
        assert family['name'] == n
        for profile in family['profiles']:
            leaf = Leaf(family, profile)
            files = leaf.generate()
            target = f'{ROOT}/leaves/{leaf.crate}'
            for name, (text, mode) in files.items():
                path = f'{target}/{name}'
                old = open(path).read() if os.path.exists(path) else None
                if old == text:
                    continue
                different += 1
                if args.check:
                    print(f'differs: leaves/{leaf.crate}/{name}')
                    continue
                os.makedirs(os.path.dirname(path), exist_ok=True)
                with open(path, 'w') as f:
                    f.write(text)
                os.chmod(path, mode)
            there = {os.path.relpath(f'{folder}/{f}', target) for folder, _, names in os.walk(target) for f in names}
            for name in sorted(there - set(files)):
                if name.split('/')[0] in ('ada_source_path', 'adalib', 'obj', 'gnat_config', 'alire', 'config'):
                    continue
                print(f'leaves/{leaf.crate}/{name} is not generated: remove it')
                different += 1
            if not args.check:
                print(f'{leaf.crate}: {len(leaf.lib["gnat"])} + {len(leaf.lib["gnarl"])} units, '
                      f'{len(leaf.builtin_files)} support routines')
    known = {f'{p}_{n}' for n in family_names() for p in load(f'families/{n}.toml')['profiles']}
    for crate in sorted(set(os.listdir(f'{ROOT}/leaves')) - known):
        print(f'leaves/{crate} belongs to no family: remove it')
        different += 1
    if args.check and different:
        sys.exit('run tools/gen_leaves.py and commit the result')


if __name__ == '__main__':
    main()
