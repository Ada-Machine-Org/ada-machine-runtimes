#!/usr/bin/env python3
"""Uses the crates of a release as a project does: Alire gets them from an index.

    test_release.py OUT INDEX WORK [RUNTIME...]

OUT and INDEX were made by tools/release.py. The files are not published yet, so
this serves them itself. In the new directory WORK it builds a program with each
runtime and GNAT-LLVM, and with GCC for one runtime of each processor. Nothing
runs: tools/test_all.py does that. It also checks that a library can ask for
tasks, and that a program cannot have two runtimes.

Needs alr 2 and GPRbuild in PATH. Alire writes only to WORK. It gets the compilers
from GitHub, and the community index, which has those with GCC.
"""
import argparse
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

GCC = 'light_tasking_avr', 'embedded_rp2040', 'embedded_esp32c3'

MANIFEST = '''name = "{name}"
description = "Test of a release"
version = "1.0.0"
authors = ["nobody"]
maintainers = ["nobody <nobody@example.com>"]
maintainers-logins = ["nobody"]
'''

PROJECT = '''with "runtime_build.gpr";
{ravenscar}with "target_options.gpr";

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
end Main;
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
        #  A library that needs tasks. Nobody builds it
        library = (MANIFEST.format(name='needs_tasks')
                   + 'licenses = "MIT"\n\n[[depends-on]]\nada_machine_rts = ">=2.0.0"\n')
        data = release.archive('needs_tasks', {'alire.toml': (library.encode(), False)})
        with open(f'{files}/needs_tasks.tar.gz', 'wb') as f:
            f.write(data)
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
        write(f'{there}/ne/needs_tasks/needs_tasks-1.0.0.toml', library + f"""
[origin]
url = "{here}/needs_tasks.tar.gz"
hashes = ["sha512:{hashlib.sha512(data).hexdigest()}"]
""")
        write(f'{self.work}/settings/settings.toml', '[toolchain]\nassistant = false\n')
        self.alr(self.work, 'index', '--reset-community')
        self.alr(self.work, 'index', f'--add={self.work}/index', '--name=release')
        self.alr(self.work, 'index', '--check')

    def alr(self, where, *args, good=True):
        r = subprocess.run(['alr', '-n', '--no-tty', *args], cwd=where, env=self.env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, text=True)
        if good and r.returncode:
            sys.exit(f'{where}: alr {" ".join(args)} failed\n{lines(r.stdout)}')
        return r.stdout

    def project(self, name, needs, more=''):
        where = f'{self.work}/{name}'
        write(f'{where}/alire.toml', MANIFEST.format(name='main') + more
              + '\n[[depends-on]]\n' + ''.join(f'{n} = "{v}"\n' for n, v in needs.items()))
        return where

    def solves(self, *crates):
        """Alire finds releases of all these that go together"""
        name = 'solve_' + '_and_'.join(crates)
        #  The community index has other crates with some of these names
        where = self.project(name, {
            gen_leaves.COMPILERS['llvm']['crate']: '*',         # else it takes the native one
            **{c: '*' if c == 'needs_tasks' else f'={gen_leaves.VERSION}' for c in crates}})
        text = self.alr(where, 'show', '--solve', good=False)
        if 'Dependencies (graph)' not in text:
            sys.exit(f'{name}: no answer\n{lines(text)}')
        return 'missing' not in text

    def build(self, runtime, gcc):
        profile = re.match('light_tasking|light|embedded', runtime)[0]
        arch = gen_leaves.load(f'families/{runtime[len(profile) + 1:]}.toml')['arch']
        if gcc:
            driver = gen_leaves.GCC[arch]['target']
            compilers, name = gen_leaves.COMPILERS['gcc'], f'{runtime}_gcc'
            needs = {compilers['release'][driver]['crate']: compilers['crate_version']}
            more = '\n[gpr-set-externals]\nRTS_COMPILER = "gcc"\n'
        else:
            compilers, name, more = gen_leaves.COMPILERS['llvm'], runtime, ''
            needs = {compilers['crate']: compilers['crate_version']}
        where = self.project(name, {**needs, runtime: f'={gen_leaves.VERSION}'}, more)
        write(f'{where}/main.gpr', PROJECT.format(ravenscar='' if profile == 'light' else 'with "ravenscar_build.gpr";\n'))
        for n, text in PROGRAMS[profile].items():
            write(f'{where}/{n}', text)
        self.alr(where, 'build')
        made = [f for f in glob.glob(f'{where}/main*') if open(f, 'rb').read(4) == b'\x7fELF']
        if len(made) != 1:
            sys.exit(f'{name}: no program')
        print(f'{name}: {os.path.getsize(made[0])} bytes', flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for n in ('out', 'index', 'work'):
        p.add_argument(n)
    p.add_argument('runtimes', nargs='*')
    args = p.parse_args()
    subprocess.run(['sha256sum', '-c', '--quiet', 'SHA256SUMS'], cwd=args.out, check=True)
    runtimes = sorted(os.path.basename(d) for d in glob.glob(f'{args.index}/*/*')
                      if not os.path.basename(d).startswith('rts_'))
    if set(args.runtimes) - set(runtimes):
        sys.exit(f'not in {args.index}: {" ".join(set(args.runtimes) - set(runtimes))}')
    test = Test(args.out, args.index, args.work)
    for crates, good in ((('light_tasking_rp2040', 'needs_tasks'), True), (('embedded_rp2040', 'needs_tasks'), True),
                         (('light_rp2040', 'needs_tasks'), False), (('light_rp2040', 'light_rp2350'), False),
                         (('light_rp2040', 'embedded_rp2040'), False)):
        if test.solves(*crates) != good:
            sys.exit(f'{" and ".join(crates)}: should {"" if good else "not "}go together')
    print('the profiles are right', flush=True)
    for gcc, names in (False, runtimes), (True, GCC):
        for name in names:
            if name in (args.runtimes or runtimes):
                test.build(name, gcc)


if __name__ == '__main__':
    main()
