#!/usr/bin/env python3
"""Writes the runtime crates leaves/<family>_rts from families/*.toml.

    gen_leaves.py [--check] [FAMILY...]

The generated crates are committed, so that Alire users need no generator. It
also copies version, maintainers and website from release.toml to the alire.toml
of the other crates.
--check changes nothing and fails if a committed crate differs from what its
description says (used in CI).

A crate has all profiles of its family. It holds only what depends on the
family: project files, the configuration variables, and for each profile a
directory with system.ads and the lists of the sources from the other crates.
The application chooses the profile with the GPR external RTS_PROFILE.

The other tools call a runtime <profile>_<family>, for example light_avr.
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
    'light': 'no tasking, only local exception handling',
    'light_tasking': 'Jorvik tasking, only local exception handling',
    'embedded': 'Jorvik tasking, exception propagation, controlled types',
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
UNWIND = load('rts_llvm_unwind/sets.toml')
#  Directories of a crate that Alire, GPRbuild and gen-ada-source-path.sh write
WRITTEN = 'rts', 'gnat_config', 'alire', 'config'


def licences(crates, more):
    """Of everything in a runtime. The register files say theirs in their first lines."""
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


def several(items, indent):
    """A list in Ada project syntax, one line for each expression"""
    return '(' + (',\n' + ' ' * (indent + 1)).join(items) + ')' if items else '()'


def words(items, last='and'):
    items = list(items)
    return f' {last} '.join([', '.join(items[:-1]), items[-1]] if items[1:] else items)


def sentence(text, indent, width=79):
    """A long string in Ada project syntax"""
    parts, line = [], ''
    for word in text.replace('"', '""').split():
        if len(line) + len(word) + indent + 5 > width:
            parts.append(f'"{line}"')
            line = ''
        line += word + ' '
    return ('\n' + ' ' * indent + '& ').join([*parts, f'"{line.rstrip()}"'])


def indented(text, indent):
    return ''.join(' ' * indent + line + '\n' for line in text.splitlines())


def ada_choices(values, indent):
    """"a" | "b" | ..., in lines"""
    out, line = [], ''
    for v in values:
        if len(line) + len(v) + 5 > 58:
            out.append(line.rstrip())
            line = ''
        line += f'"{v}" | '
    return ('\n' + ' ' * indent).join([*out, line.rstrip(' |')])


def head(family, c='--  '):
    return (f'{c}SPDX-License-Identifier: {SPDX}\n'
            f'{c.rstrip()}\n{c}Generated by tools/gen_leaves.py from\n'
            f'{c}families/{family["name"]}.toml. Do not edit.\n')


def withs(crates):
    return ''.join(f'with "{c}.gpr";\n' for c in sorted(crates))


def split_name(runtime):
    """light_tasking_avr -> light_tasking, avr"""
    m = re.fullmatch(f'({"|".join(sorted(PROFILES, reverse=True))})_(.*)', runtime)
    if not m:
        sys.exit(f'{runtime}: not <profile>_<family>')
    return m.groups()


def crate_name(family):
    return f'{family}_rts'


def variables(family):
    """The configuration variables: those of the family, then the common ones.

    "profiles" are those that have the variable; "default", "example" and
    "values" become tables with an entry for each of them. A number gets the
    key "auto" if its default is different for the profiles, or if not all have
    it: the value that stands for the default, 0 or, where that is a value like
    others, -1."""
    defaults = {**COMMON['defaults'], **family.get('defaults', {})}
    out = {}
    for name, v in {**COMMON['variables'], **family.get('variables', {})}.items():
        if name in family.get('without', []):
            continue
        profiles = [p for p in family['profiles'] if p in v.get('profiles', PROFILES)]
        v = {**v, 'profiles': profiles}
        if not profiles:
            continue
        for key in ('default', 'example', 'values'):
            value = defaults.get(name, v.get(key)) if key == 'default' else v.get(key)
            v[key] = {p: by_profile(value, p) for p in profiles if by_profile(value, p) is not None}
        assert set(v['example'] or v['default']) == set(profiles), (family['name'], name)
        different = set(v['default'].values())
        if len(different) > 1 or len(profiles) < len(family['profiles']) and different != {0}:
            if v['type'] == 'Integer':
                v['auto'] = 0 if v['first'] > 0 else v['first'] - 1
            else:
                assert len(different) == 1, (family['name'], name)
        out[name] = v
    #  Those of the family first
    return {n: out[n] for n in [*family.get('variables', {}), *out] if n in out}


class Leaf:
    """What one profile of a family takes from the other crates, and its directory in the crate"""
    def __init__(self, family, profile):
        self.fam = family
        self.profile = profile
        self.arch = ARCHES[family['arch']]
        self.tasking = profile != 'light'
        self.llvm = LLVM[family['arch']]
        self.gcc = GCC.get(family['arch'])      # None: for GNAT-LLVM only
        self.compilers = ['llvm'] + (['gcc'] if self.gcc else [])
        self.unwind = UNWIND[self.arch['unwind']] if profile == 'embedded' else None
        self.name = f'{profile}_{family["name"]}'
        self.crate = crate_name(family['name'])
        self.cfg = ada_name(self.crate) + '_Config'
        self.files = {}
        self.settings = variables(family)
        self.variables = {n: v for n, v in self.settings.items() if profile in v['profiles']}
        self.collect_dirs()
        self.collect_sources()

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
            assert x[1] in optional, f'{self.name}: no directory {x[0]}/{x[1]}'
        self.builtin_set = f.get('builtins', self.llvm['builtins'])

    def place(self, crate, sub):
        """The directory in this checkout; {Variable} stands for its example. The
        directories of all values have to hold files of the same names."""
        sub = re.sub(r'\{(\w+)\}', lambda m: self.variables[m[1]]['example'][self.profile], sub)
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
                    sys.exit(f'{self.name}: {crate}/{sub}/{f} is visible but not listed')
                found.setdefault(f, (crate, sub, lib))
        for crate, sub, lib in self.split:
            files = [sorted(f for f in os.listdir(f'{self.place(crate, sub)}/{c}'))
                     for c in ('llvm', 'gcc')]
            assert files[0] == files[1] and not set(files[0]) & set(found), (crate, sub)
            wanted |= set(files[0])
            found.update((f, (crate, sub + '/llvm', lib)) for f in files[0])
        #  The crate itself
        for f in ('system.ads', 'rts_config.ads'):
            wanted.add(f)
            found[f] = (self.crate, f'{self.profile}/src', 'gnat')
        lost = sorted(wanted - set(found))
        assert not lost, f'{self.name}: not found: {lost}'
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
            assert len(files) == len(set(files)), self.name
            base = [os.path.splitext(f)[0] for f in files]
            twice = {b for b in base if base.count(b) > 1}
            assert not twice, f'{self.builtin_set}: {twice}'
            self.builtin_dirs = s['dirs']
            for f in files:
                assert any(os.path.exists(f'{ROOT}/rts_llvm_builtins/{d}/{f}')
                           for d in s['dirs']), (self.builtin_set, f)
            clash = {os.path.splitext(f)[0] for f in self.lib['gnat']} & set(base)
            assert not clash, f'{self.name}: {clash}'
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
            assert all(f.endswith(('.c', '.h')) and f not in found for f in names), (self.name, sub)
            self.gcc_files += sorted(f for f in names if f.endswith('.c'))
        #  Objects are named after their sources
        names = [os.path.splitext(f)[0] for f in self.builtin_files + self.unwind_files]
        assert len(names) == len(set(names)), self.name

    def dir_expr(self, crate, sub):
        parts = split_variables(sub)
        parts[1::2] = [f'" & Target_Options.{v} & "' for v in parts[1::2]]
        text = f'{ada_name(crate)}.Dir & "{"".join(parts)}"'
        return text.removesuffix(' & ""')

    def source_dirs(self, lib):
        d = [f'{self.dir_expr(c, s)}' for c, s, l in self.dirs if l == lib]
        d += [self.dir_expr(c, s + '/{Compiler_Name}') for c, s, l in self.split if l == lib]
        return d

    def include_dirs(self):
        return ['"-I" & ' + self.dir_expr(c, s) for c, s, l in self.dirs
                if any(x.endswith(('.h', '.inc')) for x in os.listdir(self.place(c, s)))]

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

    #  Output: the files of this profile

    def generate(self):
        self.gen_system()
        self.gen_config()
        self.gen_lists()
        return self.files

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
        self.files[f'{self.profile}/src/system.ads'] = t

    def gen_config(self):
        t = head(self.fam) + f'''--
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
            if 'auto' in v:
                assert value == f'Cfg.{n}', (self.name, n)
                value = f'(if Cfg.{n} = {v["auto"]} then {ada_int(v["default"][self.profile])}\n      else Cfg.{n})'
            t += f'   {n} : constant {kind}:=\n     {value.strip()};\n'
        for n, v in COMMON['fixed'].items():
            if n not in self.variables:
                v = by_profile(self.fam.get('fixed', {}).get(n, v), self.profile)
                kind = 'Boolean ' if isinstance(v, bool) else ''
                t += f'   {n} : constant {kind}:= {v if isinstance(v, bool) else ada_int(v)};\n'
        self.files[f'{self.profile}/src/rts_config.ads'] = t + self.config_checks() + '\nend Rts_Config;\n'

    def config_checks(self):
        """What Alire cannot check, because it does not know the profile"""
        checks = []
        for n, v in self.settings.items():
            if n not in self.variables:
                value = v.get('auto', next(iter(v['default'].values())))
                wrong = f'Cfg.{n} /= {value}' if v['type'] != 'Enum' else f'Cfg."/=" (Cfg.{n}, Cfg.{value})'
                checks.append((n, wrong, f'not with RTS_PROFILE = {self.profile}'))
            elif 'auto' in v and v['auto'] + 1 < v['first']:
                checks.append((n, f'Cfg.{n} in {v["auto"] + 1} .. {v["first"] - 1}', f'at least {v["first"]}'))
        return ''.join(f'''
   pragma Compile_Time_Error
     ({wrong},
      "{self.crate}.{n}: {text}");
''' for n, wrong, text in checks)

    def gen_lists(self):
        t = head(self.fam, '#  ') + '''#
#  Template of ada_source_path, the list of source directories the compiler and
#  the binder read (gen-ada-source-path.sh).
rts/config
''' + f'{self.profile}/src\n'
        for lib in ('gnat', 'gnarl'):
            t += ''.join(f'@{c}@/{s}\n' for c, s, l in self.dirs if l == lib)
        self.files[f'{self.profile}/ada_source_path.in'] = t
        names = self.lib['gnat'] + [f'{self.crate}_config.ads']
        lists = {'gnat.llvm': names + self.builtin_files + self.unwind_files}
        if self.gcc:
            lists['gnat.gcc'] = names + self.gcc_files
        if self.tasking:
            lists['gnarl'] = self.lib['gnarl']
        for name, files in lists.items():
            self.files[f'{self.profile}/runtime.{name}.lst'] = '\n'.join(sorted(files)) + '\n'


class Crate:
    """The runtime crate of a family: the files of all its profiles, and the project files"""
    def __init__(self, family):
        self.fam = family
        self.leaves = {p: Leaf(family, p) for p in family['profiles']}
        self.any = next(iter(self.leaves.values()))     # for what is the same in all
        self.name, self.cfg, self.variables = self.any.crate, self.any.cfg, self.any.settings
        self.files = {}

    def write(self, name, text, mode=0o644):
        self.files[name] = (text if text.endswith('\n') else text + '\n', mode)

    def generate(self):
        for leaf in self.leaves.values():
            for name, text in leaf.generate().items():
                self.write(name, text)
        self.gen_alire()
        self.gen_target_options()
        self.gen_runtime_build()
        self.gen_ravenscar_build()
        self.write('ada_target_properties', open(f'{ROOT}/families/{self.any.arch["properties"]}').read())
        self.write('gen-ada-source-path.sh', open(f'{HERE}/gen-ada-source-path.sh').read(), 0o755)
        self.write('.gitignore', ''.join(f'/{d}/\n' for d in WRITTEN))
        return self.files

    def case(self, text_of, indent=3, subject='Target_Options.Profile', new=''):
        """The text for each profile in a "case"; only the text if it is the same for
        all. new: a variable that the texts set; a "case" cannot declare it"""
        found = {}
        for p, leaf in self.leaves.items():
            found.setdefault(text_of(leaf), []).append(f'"{p}"')
        if len(found) == 1:
            return ''.join(' ' * indent + line + '\n' for line in next(iter(found)).splitlines())
        t = (new and f'{new} := ();\n') + f'case {subject} is\n'
        for text, profiles in found.items():
            lines = text.splitlines()
            if len(lines) > 1:
                t += f'   when {" | ".join(profiles)} =>\n' + ''.join(f'      {x}\n' for x in lines)
            else:
                t += f'   when {" | ".join(profiles)} => {text.strip() or "null;"}\n'
        return ''.join(' ' * indent + line + '\n' for line in (t + 'end case;').splitlines())

    def profile_line(self, profiles):
        """What to write into alire.toml"""
        return ('in alire.toml, below [gpr-set-externals], write RTS_PROFILE = '
                + words([f'"{p}"' for p in profiles], 'or'))

    #  ---- alire.toml

    def gen_alire(self):
        f, gcc = self.fam, self.any.gcc
        unwind = any(leaf.unwind for leaf in self.leaves.values())
        crates = ['rts_sources', 'rts_llvm_builtins'] + (['rts_llvm_unwind'] if unwind else [])
        crates += dict.fromkeys(f['crates'].values())
        names = [p.replace('_', '-') for p in self.leaves]
        description = f'{f["title"]} runtime: {", ".join(names)}'
        assert len(description) <= 72, description
        compiler = COMPILERS['gcc' if gcc else 'llvm']
        t = head(f, '#  ') + f'''
name = "{self.name}"
description = "{description}"
long-description = """
The Ada runtime for {f['description']}.

The program chooses the profile with `RTS_PROFILE`, below `[gpr-set-externals]`:

''' + ''.join(f'- `{p}`: {PROFILES[p]}\n' for p in self.leaves) + f'''
{'For GNAT-LLVM, or GNAT with GCC.' if gcc else 'For GNAT-LLVM only.'} README.md and docs/chips of the repository say
how to use it, docs/STATUS.md what has been tested on a board.
"""
{SHARED['version']}
licenses = "{licences(dict.fromkeys(f['crates'].values()), f.get('licenses', ''))}"
authors = ["AdaCore", "Free Software Foundation", "Ada-Machine contributors"]
{SHARED['maintainers']}
{SHARED['maintainers-logins']}
{SHARED['website']}
tags = ["embedded", "runtime", "{f['name'].replace('_', '-')}"]
project-files = ["runtime_build.gpr", "ravenscar_build.gpr"]

#  The name that all runtimes have. A program has only one of them
provides = ["ada_machine_rts={VERSION}"]
[[forbids]]
ada_machine_rts = "*"

[configuration]
output_dir = "gnat_config"
generate_c = false
'''
        for n, v in self.variables.items():
            t += f'\n{comment(self.help(v), "#  ")}\n[configuration.variables.{n}]\ntype = "{v["type"]}"\n'
            if v['type'] == 'Enum':
                values = list(dict.fromkeys(sum(v['values'].values(), [])))
                t += 'values = [' + (', '.join(f'"{x}"' for x in values) if len(values) <= 6
                                     else '\n' + wrap_toml(values)) + ']\n'
            first = v.get('auto', v.get('first'))
            t += ''.join(f'{k} = {x}\n' for k, x in (('first', first), ('last', v.get('last'))) if x is not None)
            if v['default']:
                value = v.get('auto', next(iter(v['default'].values())))
                t += f'default = {json.dumps(value)}\n'
        t += f'''
#  The application sets the profile, and a library what it needs: "true"
[gpr-externals]
RTS_PROFILE = [{', '.join(f'"{p}"' for p in self.leaves)}]
RTS_NEEDS_TASKS = ["false", "true"]
RTS_NEEDS_EXCEPTIONS = ["false", "true"]
'''
        if gcc:
            t += '''#  The project of the application names the crate of its compiler: "gnat" alone
#  gives the native one. The values are for gnat_llvm and for the crate of GNAT
#  for this target.
RTS_COMPILER = ["llvm", "gcc"]
'''
        t += f'''
[[depends-on]]
{compiler['crate']} = "{compiler['crate_version']}"
'''
        #  Exactly this version: the lists of the sources are only right for it
        t += ''.join(f'{c} = "={VERSION}"\n' for c in crates)
        t += '''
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

    def help(self, v):
        t = v['help']
        if 'auto' in v:
            found = {}
            for p, d in v['default'].items():
                found.setdefault(d, []).append(p)
            t += f' {v["auto"]} = ' + (', '.join(f'{d} for {words(ps)}' for d, ps in found.items())
                                       if len(found) > 1 else str(*found)) + '.'
            if v['auto'] + 1 < v['first']:
                t += f' Else at least {v["first"]}.'
        if len(v['profiles']) < len(self.leaves):
            t += f' Only for {words(v["profiles"])}.'
        return t

    #  ---- target_options.gpr

    def gen_target_options(self):
        f = self.fam
        asm = f.get('asm', {})
        defs = [f'-D{k}={v}' for k, v in asm.get('defines', {}).items()]
        opt = f.get('optimize', '-O2')
        crates = {c for leaf in self.leaves.values() for c, _ in leaf.ld_dirs()}
        t = head(f) + f'''--
--  Switches that every object of an image has to share, whether it belongs to
--  the runtime or to the application. An application renames the packages:
--
--     package Builder renames Target_Options.Builder;
--     package Compiler extends Target_Options.Compiler is ... end Compiler;
--     package Linker   renames Target_Options.Linker;

{withs(crates)}with "rts/config/{self.name}_config.gpr";

abstract project Target_Options is

   type Build_Kind is ("release", "debug", "checked");
   Build : Build_Kind := external ("RTS_BUILD", "release");
   --  How the runtime itself is compiled: "debug" without optimization,
   --  "checked" with run-time checks and assertions

'''
        t += self.gen_profile() + self.gen_compiler()
        t += f'''   Section_Switches := ("-ffunction-sections", "-fdata-sections");
   Ada_Switches := Target_Ada & Section_Switches;

   --  GNATprove accepts no switches for the code. But it has to know the sizes
   --  and alignments of the chip's types instead of those of the host.
   GPR_Tool := external ("GPR_TOOL", "");
   case GPR_Tool is
      when "gnatprove" =>
         Ada_Switches :=
           ("-gnateT=" & Project'Project_Dir & "ada_target_properties");
      when others      => null;
   end case;

   C_Switches   := Target_C & Section_Switches & ("-ffreestanding");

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
   Rts_Asm_Switches := Target_C & ("-g"){' & ' + gpr_list(defs, 7) if defs else ''};
'''
        t += self.case(lambda x: f'''Rts_Asm_Switches := Rts_Asm_Switches
  & ("-DRTS_TASKING={int(x.tasking)}", "-DRTS_UNWIND={int(x.profile == "embedded")}");
''', subject='Profile')
        t += '''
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

    def gen_profile(self):
        """The profile, and the variables that choose directories"""
        have = list(self.leaves)
        exceptions = (self.profile_line(['embedded']) if 'embedded' in have
                      else f'that is RTS_PROFILE = "embedded", which {self.name} does not have')
        t = f'''   --  A project file has no statement for an error. But GPRbuild stops at a
   --  value that is not in the list of its type, and prints it. So an error is
   --  a sentence in place of the value.

   type Profile_Kind is ({', '.join(f'"{p}"' for p in have)});
   Profile_Name     := external ("RTS_PROFILE", "");
   Needs_Tasks      := external ("RTS_NEEDS_TASKS", "false");
   Needs_Exceptions := external ("RTS_NEEDS_EXCEPTIONS", "false");
   case Profile_Name is
      when {' | '.join(f'"{p}"' for p in have)} => null;
      when others => Profile_Name :=
        {sentence(f'{self.name} has the profiles {words(have)}: {self.profile_line(have)}', 8)};
   end case;
   --  The profile with exceptions has tasks, too
   case Needs_Exceptions is
      when "true" =>
         case Profile_Name is
            when "light" | "light_tasking" => Profile_Name :=
              {sentence(f'A library needs exceptions that reach a caller: {exceptions}', 14)};
            when others => null;
         end case;
      when others => null;
   end case;
   case Needs_Tasks is
      when "true" =>
         case Profile_Name is
            when "light" => Profile_Name :=
              {sentence(f'A library needs tasks: {self.profile_line(p for p in have if p != "light")}', 14)};
            when others => null;
         end case;
      when others => null;
   end case;
   Profile : Profile_Kind := Profile_Name;

   type Compiler_Kind is ({', '.join(f'"{c}"' for c in self.any.compilers)});
   Compiler_Name : Compiler_Kind := external ("RTS_COMPILER", "llvm");
   --  {'GNAT-LLVM, or GNAT with GCC' if self.any.gcc else 'GNAT-LLVM only'}

   Runtime_Dir := Project'Project_Dir & "rts/" & Profile & "-" & Compiler_Name;
   --  Of this profile and compiler, with all that is built for them

'''
        used = {v for leaf in self.leaves.values() for _, s, _ in leaf.dirs for v in split_variables(s)[1::2]}
        for n in sorted(used):
            values = self.variables[n]['values']
            every = set().union(*values.values())

            def refuse(leaf):
                if set(values[leaf.profile]) == every:
                    return ''
                return f'''case {self.cfg}.{n} is
   when {ada_choices(values[leaf.profile], 6)} => null;
   when others => {n}_Name := "{self.name}.{n} = " & {n}_Name
     & " does not work with RTS_PROFILE = {leaf.profile}";
end case;
'''
            t += (f'   {n}_Name := {self.cfg}.{n};\n' + self.case(refuse, subject='Profile')
                  + f'   {n} : {self.cfg}.{n}_Kind := {n}_Name;\n\n')
        return t

    def gen_compiler(self):
        """What depends on the compiler: its names, and the switches"""
        f, llvm, gcc = self.fam, self.any.llvm, self.any.gcc
        strict = f.get('strict_align', False)
        t = '''   Target_Name := "";    --  as GPRbuild calls it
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
            return f'\n           & ("{table[key]}" & {f["mcu"]})' if 'mcu' in f else ''

        def names(items):
            return gpr_list(items, 11)

        def link(items_of):
            """The switches of each profile"""
            return self.case(lambda x: f'Link        := {gpr_list(items_of(x), 15)};' if items_of(x) else '', 9, 'Profile')

        ada = [f'--target={llvm["triple"]}'] + llvm['ada'] + (llvm['ada_strict_align'] if strict else [])
        c = [f'--target={llvm["triple"]}'] + llvm['c'] + (llvm['c_strict_align'] if strict else [])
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
'''
        t += link(lambda x: ['-fuse-ld=lld'] + llvm.get('link', []) + (x.unwind['link'] if x.unwind else []))
        if gcc:
            sw = gcc['switches'] + (gcc['strict_align'] if strict else [])
            t += f'''      when "gcc" =>
         Target_Name := "{gcc['target']}";
         C_Driver    := "{gcc['target']}-gcc";
         Target_Ada  :=
           {names(sw)}{device('device', gcc)};
         Target_C    := Target_Ada{' & ' + names(gcc['c']) if 'c' in gcc else ''};
         Target_Link := Target_Ada;
         No_Calls    := ("-fno-tree-loop-distribute-patterns");
         Libraries   := {names(gcc.get('libs', ['-lgcc']))};
'''
            #  _Unwind_Find_FDE: take ours before the linker sees that of libgcc
            t += link(lambda x: ['-Wl,-T,eh-frame-symbols.ld', '-Wl,-u,_Unwind_Find_FDE'] if x.gcc_dwarf() else [])
        return t + '   end case;\n\n'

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
                n, v = d['variable'], self.variables[d['variable']]
                value = f'{cfg}.{n}'
                if 'auto' in v:
                    assert v['profiles'] == list(self.leaves), (self.name, n)
                    t += f'''   {n} := {cfg}.{n};
   case {cfg}.{n} is
      when "{v['auto']}" =>
'''
                    t += self.case(lambda x: f'{n} := "{v["default"][x.profile]}";', 9, 'Profile')
                    t += '      when others => null;\n   end case;\n\n'
                    value = n
                syms.append((sym, value + (f' & "{d["unit"]}"' if d.get('unit') else '')))
            else:
                syms.append((sym, f'"{d["value"]}"'))
        script = f['linker']['script']
        t += '   Script := "%s";\n' % (script if isinstance(script, str) else next(iter(script['table'].values())))
        if not isinstance(script, str):
            t += f'   case {cfg}.{script["from"]} is\n'
            for k, v in script['table'].items():
                t += f'      when "{k}" => Script := "{v}";\n'
            t += '      when others => null;\n   end case;\n'
        def script_dirs(leaf):
            lines = [f'"-L" & {ada_name(c)}.Dir & "{s}"' for c, s in leaf.ld_dirs()]
            #  ld/llvm and ld/gcc hold what differs between the linkers
            lines += [f'"-L" & {ada_name(c)}.Dir & "ld/" & Compiler_Name'
                      for c, s in leaf.ld_dirs() if s == 'ld' and os.path.isdir(f'{ROOT}/{c}/ld/llvm')]
            return f'Script_Dirs :=\n  {several(lines, 2)};'
        lines = ['"-Wl,-T," & Script']
        lines += [f'"-Wl,--defsym={s}=" & {e}' for s, e in syms]
        t += f'''
{self.case(script_dirs, subject='Profile', new='Script_Dirs')}
   Linker_Switches := Target_Link
     & ("-nostdlib", "-nostartfiles", "-Wl,--gc-sections")
     & Script_Dirs
     & {several(lines, 7)}
     & Link;

   package Linker is
      for Default_Switches ("Ada") use Linker_Switches;
   end Linker;
'''
        return t

    #  ---- runtime_build.gpr

    def gen_runtime_build(self):
        f, leaves = self.fam, self.leaves.values()
        unwind = next((leaf for leaf in leaves if leaf.unwind), None)
        crates = {c for leaf in leaves for c, _, _ in leaf.dirs} | {'rts_llvm_builtins'}
        crates |= {'rts_llvm_unwind'} if unwind else set()
        path = self.any.dir_expr

        def more(dirs, includes, indent):
            """Statements that add directories"""
            return ''.join(f'{name} := {name}\n  & {several(items, 4)};\n'
                           for name, items in (('Dirs', dirs), ('Includes', includes)) if items)

        def own(leaf):
            return (f'Dirs :=\n  {several(leaf.source_dirs("gnat"), 2)};\n'
                    + (f'Includes :=\n  {several(leaf.include_dirs(), 2)};\n' if leaf.include_dirs() else ''))

        def unwinder(leaf):
            return more([path('rts_llvm_unwind', 'libunwind/src')],
                        ['"-I" & ' + path('rts_llvm_unwind', 'gnat')], 9) if leaf.unwind else ''

        def for_gcc(leaf):
            return more([path('rts_sources', s) for s in leaf.gcc_dirs],
                        ['"-I" & ' + path('rts_sources', 'gcc_unwind')] if leaf.unwind else [], 9)
        builtins = self.any.builtin_dirs
        also = SETS[self.any.builtin_set].get('include', []) if self.any.builtin_set else []
        t = head(f) + f'''--
--  libgnat: the units without tasking and the start-up code; with GNAT-LLVM
--  also the support routines of the compiler.
--  Applications "with" this project and ravenscar_build.gpr.

{withs(crates)}with "target_options.gpr";

project Runtime_Build is

   for Languages use ("Ada", "C", "Asm_Cpp");
   for Target use Target_Options.Target_Name;
   for Runtime ("Ada") use Target_Options.Runtime_Dir;
   for Library_Name use "gnat";
   for Library_Kind use "static";
   for Library_Dir use Target_Options.Runtime_Dir & "/adalib";
   for Object_Dir use Target_Options.Runtime_Dir & "/obj/gnat";

   --  In search order: the chip, its processor, then what all have in common.
   --  ada_source_path.in has to name the same directories, except those of one
   --  compiler.
   Dirs     := ();
   Includes := ();
{self.case(own)}
   case Target_Options.Compiler_Name is
      when "llvm" =>
         --  LLVM has no library of support routines
{indented(more([path('rts_llvm_builtins', s) for s in builtins],
               ['"-I" & ' + path('rts_llvm_builtins', s) for s in builtins + also], 9), 9)}{self.case(unwinder, 9)}'''
        if self.any.gcc:
            t += f'''      when "gcc" =>
{self.case(for_gcc, 9)}'''
        t += '''   end case;
   for Source_Dirs use
     ("rts/config", Target_Options.Profile & "/src") & Dirs;
   for Source_List_File use Target_Options.Profile
     & "/runtime.gnat." & Target_Options.Compiler_Name & ".lst";

   --  An application that proves itself must not analyse the runtime again
   GPR_Tool := external ("GPR_TOOL", "");
   case GPR_Tool is
      when "gnatprove" => for Externally_Built use "True";
      when others      => null;
   end case;
'''
        cpp = [u for u in unwind.unwind_files if u.endswith('.cpp')] if unwind else []
        if cpp:
            t += f'''
   --  Not the language C++: applications would be linked with a C++ compiler
   package Naming is
      case Target_Options.Compiler_Name is
         when "llvm" =>
{self.case(lambda x: f"""for Implementation_Exceptions ("C") use
  {gpr_list(cpp, 14)};
""" if x.unwind else '', 12)}         when others => null;
      end case;
   end Naming;
'''
        if unwind:
            t += f'''
   --  The unwinder of LLVM. Its unwind.h differs from that of clang.
   Unwind_Includes :=
     {several(['"-I" & ' + path('rts_sources', 'c_shims')]
              + ['"-I" & ' + path('rts_llvm_unwind', s) for s in UNWIND['include']], 5)};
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
            if any(unit in leaf.lib['gnat'] for leaf in leaves):
                base = {'.c': 'C', '.S': 'Asm'}.get(os.path.splitext(unit)[1], 'Ada')
                tail = '' if base == 'Ada' else ' & Includes'
                sw = 'Target_Options.No_Calls' if sw == ['no_calls'] else gpr_list(sw, 10)
                t += f'''      for Switches ("{unit}") use Target_Options.Rts_{base}_Switches{tail}
        & {sw};
'''
        if unwind:
            t += f'''
      --  GNAT's personality routine
      for Switches ("raise-gcc.c") use Target_Options.Rts_C_Switches
        & ("-fexceptions", "-funwind-tables", "-std=gnu11",
           "-DGXX_EH_INTEROP=0")
        & ("-I" & {path('rts_sources', 'c_shims')}) & Includes;
'''
            for u in unwind.unwind_files:
                kind = os.path.splitext(u)[1]
                base = {'.c': f'Rts_C_Switches & Unwind_Switches\n        & {gpr_list(UNWIND["c"], 10)}',
                        '.S': 'Rts_Asm_Switches & Unwind_Switches',
                        '.cpp': f'C_Switches & Unwind_Switches\n        & {gpr_list(["-x", "c++", "-g", "-fvisibility=hidden"] + UNWIND["cpp"], 10)}'}[kind]
                t += f'''      for Switches ("{u}") use
        Target_Options.{base};
'''
        t += '''   end Compiler;
''' + self.gen_libraries(['gnat'], lambda leaf: not leaf.tasking) + '''
end Runtime_Build;
'''
        self.write('runtime_build.gpr', t)

    def gen_libraries(self, libs, wanted):
        """GCC: what follows the program in the command of the linker"""
        if not self.any.gcc:
            return ''
        files = ''.join(f'\n   Target_Options.Runtime_Dir & "/adalib/lib{x}.a",' for x in libs)
        text = f'''for Linker_Options use
  ("-Wl,--start-group",{files[:-1]})
  & Target_Options.Libraries & ("-Wl,--end-group");
'''
        return f'''
   --  GNU ld reads each library once, and these need each other: the start-up
   --  code calls the kernel, and libgcc calls routines such as memcpy
   package Linker is
      case Target_Options.Compiler_Name is
         when "gcc" =>
{self.case(lambda x: text if wanted(x) else '', 12)}         when others => null;
      end case;
   end Linker;
'''

    #  ---- ravenscar_build.gpr

    def gen_ravenscar_build(self):
        tasking = [leaf for leaf in self.leaves.values() if leaf.tasking]
        crates = {c for leaf in tasking for c, _, lib in leaf.dirs if lib == 'gnarl'}
        has_asm = any(x.endswith('.S') for leaf in tasking for x in leaf.lib['gnarl'])

        def library(leaf):
            #  A project without sources cannot be a library
            return f'''for Library_Name use "gnarl";
for Library_Kind use "static";
for Library_Dir use Target_Options.Runtime_Dir & "/adalib";
for Source_Dirs use
  {several(leaf.source_dirs('gnarl'), 2)};
for Source_List_File use "{leaf.profile}/runtime.gnarl.lst";
''' if leaf.tasking else 'for Source_Dirs use ();\n'
        t = head(self.fam) + f'''--
--  libgnarl: the tasking kernel and Ada's tasking units. The project is empty
--  for the profile light, so that applications can always "with" it.

{withs(crates)}with "target_options.gpr";
with "runtime_build.gpr";

project Ravenscar_Build is

   for Languages use ({'"Ada", "Asm_Cpp"' if has_asm else '"Ada"'});
   for Target use Target_Options.Target_Name;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Object_Dir use Target_Options.Runtime_Dir & "/obj/gnarl";

{self.case(library)}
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
            if any(unit in leaf.lib['gnarl'] for leaf in tasking):
                base = 'Ada' if unit.endswith(('.adb', '.ads')) else 'Asm'
                t += f'''      for Switches ("{unit}") use Target_Options.Rts_{base}_Switches
        & {gpr_list(sw, 10)};
'''
        t += '''   end Compiler;
''' + self.gen_libraries(['gnarl', 'gnat'], lambda leaf: leaf.tasking) + '''
end Ravenscar_Build;
'''
        self.write('ravenscar_build.gpr', t)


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
        crate = Crate(family)
        files = crate.generate()
        target = f'{ROOT}/leaves/{crate.name}'
        for name, (text, mode) in files.items():
            path = f'{target}/{name}'
            old = open(path).read() if os.path.exists(path) else None
            if old == text:
                continue
            different += 1
            if args.check:
                print(f'differs: leaves/{crate.name}/{name}')
                continue
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write(text)
            os.chmod(path, mode)
        there = {os.path.relpath(f'{folder}/{f}', target) for folder, _, names in os.walk(target) for f in names}
        for name in sorted(there - set(files)):
            if name.split('/')[0] in WRITTEN:
                continue
            print(f'leaves/{crate.name}/{name} is not generated: remove it')
            different += 1
        if not args.check:
            for leaf in crate.leaves.values():
                print(f'{leaf.name}: {len(leaf.lib["gnat"])} + {len(leaf.lib["gnarl"])} units, '
                      f'{len(leaf.builtin_files)} support routines')
    for crate in sorted(set(os.listdir(f'{ROOT}/leaves')) - {crate_name(n) for n in family_names()}):
        print(f'leaves/{crate} belongs to no family: remove it')
        different += 1
    if args.check and different:
        sys.exit('run tools/gen_leaves.py and commit the result')


if __name__ == '__main__':
    main()
