#!/usr/bin/env python3
"""Uses the crates of a release as a project does: Alire gets them from an index.

    test_release.py OUT INDEX WORK [RUNTIME...]

OUT and INDEX were made by tools/release.py. The files are not published yet, so
this serves them itself. In the new directory WORK it builds a program with each
runtime, <profile>_<family>, and GNAT-LLVM, and with GCC for one runtime of each
processor. Nothing runs: tools/test_all.py does that. It also checks

  - a program with two libraries that need tasks,
  - the messages for a program that does not name a profile, or one that the chip
    or a library does not allow, and that a program cannot have two runtimes,
  - that "alr clean" deletes the objects of all builds of a runtime.

With RUNTIME, only these are built, and the checks are made with their families.

Needs alr 2 and GPRbuild in PATH. Alire writes only to WORK. It gets the compilers
from GitHub, and the community index, which has those with GCC.
"""
import argparse
import collections
import functools
import glob
import hashlib
import http.server
import os
import re
import shutil
import subprocess
import sys
import threading

import gen_leaves
import release
import rts

GCC = 'light_tasking_avr', 'embedded_rp2040', 'embedded_esp32c3'
#  Programs with libraries
LIBRARIES_OF = {'light_tasking_rp2040': ['needs_tasks', 'needs_tasks_too'],
                'embedded_rp2040': ['needs_tasks', 'needs_exceptions']}

MANIFEST = '''name = "{name}"
description = "Test of a release"
version = "1.0.0"
authors = ["nobody"]
maintainers = ["nobody <nobody@example.com>"]
maintainers-logins = ["nobody"]
'''

PROJECT = '''with "runtime_build.gpr";
with "ravenscar_build.gpr";
{libraries}with "target_options.gpr";

project Main is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Object_Dir use "obj";
   for Exec_Dir use ".";
   for Create_Missing_Dirs use "True";
   for Main use ("main.adb");
   package Builder  renames Target_Options.Builder;
   package Compiler renames Target_Options.Compiler;
   package Linker   renames Target_Options.Linker;
   package Clean    renames Target_Options.Clean;
end Main;
'''

#  Libraries, and what they need
LIBRARIES = {
    'needs_tasks': 'RTS_NEEDS_TASKS',
    'needs_tasks_too': 'RTS_NEEDS_TASKS',
    'needs_exceptions': 'RTS_NEEDS_EXCEPTIONS',
}

LIBRARY_PROJECT = '''with "runtime_build.gpr";
with "ravenscar_build.gpr";
with "target_options.gpr";

library project {name} is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Library_Name use "{name}";
   for Library_Dir use "lib";
   for Object_Dir use "obj";
   for Create_Missing_Dirs use "True";
   package Builder  renames Target_Options.Builder;
   package Compiler renames Target_Options.Compiler;
end {name};
'''

LIBRARY = '''with Ada.Text_IO;

package body {name} is

   protected Calls is
      procedure Count;
   private
      Number : Natural := 0;
   end Calls;

   protected body Calls is
      procedure Count is
      begin
         Number := Number + 1;
      end Count;
   end Calls;

   procedure Hello is
   begin
      Calls.Count;
      Ada.Text_IO.Put_Line ("{name}");
   end Hello;

end {name};
'''

PROGRAMS = {
    'light': {'main.adb': '''with Ada.Text_IO;

procedure Main is
begin
   Ada.Text_IO.Put_Line ("no tasks");
end Main;
'''},
    'light_tasking': {'main.adb': '''with Ada.Text_IO;
with Worker;

procedure Main is
begin
   Worker.Done.Wait;
   Ada.Text_IO.Put_Line ("the task is done");
end Main;
''', 'worker.ads': '''package Worker is

   protected Done is
      procedure Set;
      entry Wait;
   private
      Is_Set : Boolean := False;
   end Done;

   task One;

end Worker;
''', 'worker.adb': '''package body Worker is

   protected body Done is
      procedure Set is
      begin
         Is_Set := True;
      end Set;

      entry Wait when Is_Set is
      begin
         null;
      end Wait;
   end Done;

   task body One is
   begin
      Done.Set;
      loop
         delay until Ada.Real_Time.Time_Last;
      end loop;
   end One;

end Worker;
'''}}
PROGRAMS['light_tasking']['worker.ads'] = 'with Ada.Real_Time;\n\n' + PROGRAMS['light_tasking']['worker.ads']
PROGRAMS['embedded'] = {**PROGRAMS['light_tasking'], 'main.adb': '''with Ada.Text_IO;
with Worker;

procedure Main is
   Here : exception;

   procedure Inner with No_Inline;
   procedure Inner is
   begin
      raise Here;
   end Inner;
begin
   Worker.Done.Wait;
   Inner;
exception
   when Here =>
      Ada.Text_IO.Put_Line ("the exception came here");
end Main;
'''}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def compiler():
    """A manifest for the release of GNAT-LLVM that the runtimes are tested with"""
    c = gen_leaves.COMPILERS['llvm']
    r = c['release']
    return f'''{MANIFEST.format(name=c['crate']).replace('1.0.0', r['version'])}licenses = "GPL-3.0-or-later"
provides = ["gnat={r['version']}"]
auto-gpr-with = false

[configuration]
disabled = true

[environment]
PATH.prepend = "${{CRATE_ROOT}}/bin"

[origin."case(os)".linux."case(host-arch)".x86-64]
binary = true
url = "{r['url']}"
hashes = ["sha256:{r['sha256']}"]
'''


def lines(text):
    """Without those of a download that show how far it is"""
    return re.sub(r'^.*\d%\n|^[#=O -]+\n', '', text.replace('\r', '\n'), flags=re.M)


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


class Test:
    def __init__(self, out, index, work):
        self.work = os.path.abspath(work)
        self.env = dict(os.environ, ALIRE_SETTINGS_DIR=f'{self.work}/settings')
        files = f'{self.work}/files'
        shutil.copytree(out, files)
        server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=files))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        here = f'http://127.0.0.1:{server.server_address[1]}'
        #  Only the address of the files is different from what goes into the real index
        there = f'{self.work}/index/index'
        shutil.copytree(index, there)
        for path in glob.glob(f'{there}/*/*/*.toml'):
            with open(path, encoding='utf-8') as f:
                text, n = re.subn(r'^url = ".*/', f'url = "{here}/', f.read(), flags=re.M)
            assert n == 1, path
            write(path, text)
        version = gen_leaves.COMPILERS['llvm']['release']['version']
        write(f'{there}/index.toml', 'version = "1.4.0"\n')
        write(f'{there}/gn/gnat_llvm/gnat_llvm-{version}.toml', compiler())
        for name, need in LIBRARIES.items():
            manifest = (MANIFEST.format(name=name) + 'licenses = "MIT"\n'
                        + f'\n[gpr-set-externals]\n{need} = "true"\n\n[[depends-on]]\nada_machine_rts = "*"\n')
            data = release.archive(name, {n: (text.encode(), False) for n, text in {
                'alire.toml': manifest, f'{name}.gpr': LIBRARY_PROJECT.format(name=name),
                f'{name}.ads': f'package {name} is\n   procedure Hello;\nend {name};\n',
                f'{name}.adb': LIBRARY.format(name=name)}.items()})
            with open(f'{files}/{name}.tar.gz', 'wb') as f:
                f.write(data)
            write(f'{there}/{name[:2]}/{name}/{name}-1.0.0.toml', manifest + f"""
[origin]
url = "{here}/{name}.tar.gz"
hashes = ["sha512:{hashlib.sha512(data).hexdigest()}"]
""")
        #  After 5 seconds, alr takes a solution without the crates it did not get to
        write(f'{self.work}/settings/settings.toml',
              '[toolchain]\nassistant = false\n\n[solver]\ntimeout = 120\n')
        self.alr(self.work, 'index', '--reset-community')
        self.alr(self.work, 'index', f'--add={self.work}/index', '--name=release')
        self.alr(self.work, 'index', '--check')

    def alr(self, where, *args, good=True):
        r = subprocess.run(['alr', '-n', '--no-tty', *args], cwd=where, env=self.env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, text=True)
        if good and r.returncode:
            sys.exit(f'{where}: alr {" ".join(args)} failed\n{lines(r.stdout)}')
        return r.stdout

    def program(self, name, runtime, gcc=False, libraries=(), profile=None):
        """Writes the program for a runtime, and returns its directory. profile: another
        value for RTS_PROFILE, or "" for none"""
        used, family = gen_leaves.split_name(runtime)
        crate = gen_leaves.crate_name(family)
        compilers = gen_leaves.COMPILERS['gcc' if gcc else 'llvm']
        externals = {'RTS_PROFILE': used if profile is None else profile, 'RTS_COMPILER': 'gcc' if gcc else ''}
        compiler = compilers['crate']
        if gcc:
            arch = gen_leaves.load(f'families/{family}.toml')['arch']
            compiler = compilers['release'][gen_leaves.GCC[arch]['target']]['crate']
        needs = {compiler: compilers['crate_version'], crate: f'={gen_leaves.VERSION}', **{n: '*' for n in libraries}}
        where = f'{self.work}/{name}'
        write(f'{where}/alire.toml', MANIFEST.format(name='main')
              + '\n[gpr-set-externals]\n' + ''.join(f'{n} = "{v}"\n' for n, v in externals.items() if v)
              + '\n[configuration.values]\n'
              + ''.join(f'{crate}.{n} = "{v}"\n' for n, v in rts.examples(runtime).items())
              + '\n[[depends-on]]\n' + ''.join(f'{n} = "{v}"\n' for n, v in needs.items()))
        write(f'{where}/main.gpr', PROJECT.format(libraries=''.join(f'with "{n}.gpr";\n' for n in libraries)))
        for n, text in PROGRAMS[used].items():
            if n == 'main.adb':
                text = ''.join(f'with {x};\n' for x in libraries) + text.replace(
                    '\nbegin\n', '\nbegin\n' + ''.join(f'   {x}.Hello;\n' for x in libraries))
            write(f'{where}/{n}', text)
        return where

    def build(self, programs):
        """Builds these programs: name -> arguments of "program\""""
        for name, args in programs.items():
            where = self.program(name, *args)
            #  One after the other: they share the rts_* crates, and two "alr build" that
            #  make the same crate in the cache of Alire 2.1.0 can stop with an error
            self.alr(where, 'build')
            made = [f for f in glob.glob(f'{where}/main*') if open(f, 'rb').read(4) == b'\x7fELF']
            if len(made) != 1:
                sys.exit(f'{name}: no program')
            print(f'{name}: {os.path.getsize(made[0])} bytes', flush=True)

    def clean(self, name):
        """This program was built. Builds it with another RTS_BUILD too, then "alr clean"
        has to delete the objects of both"""
        where = f'{self.work}/{name}'
        crate = gen_leaves.crate_name(gen_leaves.split_name(name)[1])
        place = re.search(rf'\b{crate.upper()}_ALIRE_PREFIX="(.*)"', self.alr(where, 'printenv')).group(1)

        def built():
            """The files of all builds of the runtime: directory -> number"""
            found = collections.Counter()
            for path in glob.glob(f'{place}/rts/**', recursive=True):
                if path.endswith(('.o', '.ali', '.a')):
                    found[os.path.relpath(os.path.dirname(path), f'{place}/rts')] += 1
            return dict(found)

        #  gen-ada-source-path.sh runs before this build, and does not see the option
        #  The program may be too large for the chip then, but the runtime is built
        text = self.alr(where, 'build', '--', '-XRTS_BUILD=checked', good=False)
        before = built()
        if not any(d.startswith('checked/') and d.endswith('/adalib') for d in before):
            sys.exit(f'{name}: the runtime was not built with RTS_BUILD=checked\n{lines(text)}')
        self.alr(where, 'clean')
        after = built()
        if {d.startswith('checked/') for d in before} != {True, False} or after:
            sys.exit(f'{name}: alr clean\nbefore: {before}\nafter: {after}')
        print(f'{name}: alr clean deletes {sum(before.values())} files of the runtime', flush=True)

    def refused(self, name, message, *args, **more):
        """The program must not build, and the message says why"""
        text = self.alr(self.program(name, *args, **more), 'build', good=False)
        if message not in text or 'RTS_PROFILE = "' not in text:
            sys.exit(f'{name}: no "{message}"\n{lines(text)}')
        print(f'{name}: {message}', flush=True)

    def one_runtime(self, crates):
        """Alire finds no solution with two of them"""
        where = f'{self.work}/two_runtimes'
        write(f'{where}/alire.toml', MANIFEST.format(name='main') + '\n[[depends-on]]\n'
              + f'{gen_leaves.COMPILERS["llvm"]["crate"]} = "*"\n'        # else it takes the native one
              + ''.join(f'{c} = "={gen_leaves.VERSION}"\n' for c in crates))
        text = self.alr(where, 'show', '--solve', good=False)
        if 'Dependencies (graph)' not in text or 'missing' not in text:
            sys.exit(f'{" and ".join(crates)}: should not go together\n{lines(text)}')
        print(f'{" and ".join(crates)}: do not go together', flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for n in ('out', 'index', 'work'):
        p.add_argument(n)
    p.add_argument('runtimes', nargs='*')
    args = p.parse_args()
    subprocess.run(['sha256sum', '-c', '--quiet', 'SHA256SUMS'], cwd=args.out, check=True)
    families = {n: gen_leaves.load(f'families/{n}.toml')['profiles'] for n in gen_leaves.family_names()
                if os.path.isdir(f'{args.index}/{gen_leaves.crate_name(n)[:2]}/{gen_leaves.crate_name(n)}')}
    runtimes = [f'{profile}_{n}' for n, profiles in families.items() for profile in profiles]
    if set(args.runtimes) - set(runtimes):
        sys.exit(f'not in {args.index}: {" ".join(set(args.runtimes) - set(runtimes))}')
    wanted = args.runtimes or runtimes
    test = Test(args.out, args.index, args.work)
    test.one_runtime([gen_leaves.crate_name(n) for n in list(families)[:2]])
    for n, profiles in families.items():
        mine = [r for r in wanted if gen_leaves.split_name(r)[1] == n]
        if not mine:
            continue
        #  GPRbuild reads only the project files for these
        test.refused(f'no_profile_{n}', f'{gen_leaves.crate_name(n)} has the profiles', f'light_{n}', profile='')
        if 'embedded' not in profiles:
            test.refused(f'no_embedded_{n}', f'{gen_leaves.crate_name(n)} has the profiles', f'light_{n}',
                         profile='embedded')
        test.refused(f'tasks_light_{n}', 'A library needs tasks', f'light_{n}', libraries=['needs_tasks'])
        test.refused(f'exceptions_light_tasking_{n}', 'A library needs exceptions', f'light_tasking_{n}',
                     libraries=['needs_exceptions'])
        #  The message names a profile that is enough for both
        test.refused(f'both_light_{n}', 'A library needs exceptions', f'light_{n}',
                     libraries=['needs_tasks', 'needs_exceptions'])
        test.build({r: (r,) for r in mine})
        test.build({f'libraries_{r}': (r, False, LIBRARIES_OF[r]) for r in mine if r in LIBRARIES_OF})
        test.build({f'{r}_gcc': (r, True) for r in mine if r in GCC})
    test.clean(wanted[0])


if __name__ == '__main__':
    main()
