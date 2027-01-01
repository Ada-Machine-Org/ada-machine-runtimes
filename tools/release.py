#!/usr/bin/env python3
"""Makes the files of a release from the committed state of this repository.

    release.py OUT INDEX

OUT gets what is published:

    CRATE-VERSION.tar.gz    each runtime crate, and each crate with its sources.
                            Not those that are only for our own tests
    SHA256SUMS, NOTES.md

INDEX gets a manifest for each crate, in the directories that the index of Ada
Machine has: copy them to its directory "index".

The manifests are those of the repository without the pins, which only work
there. The same commit gives the same files, byte by byte.
"""
import argparse
import csv
import gzip
import hashlib
import io
import os
import re
import subprocess
import sys
import tarfile
import tomllib

import gen_leaves

ROOT = gen_leaves.ROOT
TAG, VERSION = gen_leaves.RELEASE['version'], gen_leaves.VERSION
REPOSITORY = gen_leaves.RELEASE['website']
#  Part of a licence expression -> its texts: where they are in an archive, and here
LICENCES = {gen_leaves.SPDX: {'COPYING3': 'COPYING3', 'COPYING.RUNTIME': 'COPYING.RUNTIME'},
            'Apache-2.0': {'LICENSES/Apache-2.0.txt': 'LICENSES/Apache-2.0.txt'},
            'Apache-2.0 WITH LLVM-exception': {'LICENSES/LLVM.txt': 'rts_llvm_builtins/compiler-rt/LICENSE.TXT'},
            'BSD-3-Clause': {'LICENSES/BSD-3-Clause.txt': 'LICENSES/BSD-3-Clause.txt'},
            'CC-BY-4.0': {'LICENSES/CC-BY-4.0.txt': 'LICENSES/CC-BY-4.0.txt'},
            'MIT': {}}                          # The file has the text
#  Alire does not know it. The files have the text
REFERENCE_MANUAL = 'LicenseRef-Ada-Reference-Manual'


def git(*args):
    return subprocess.run(['git', '-C', ROOT, *args], stdout=subprocess.PIPE, check=True).stdout


def committed(directory):
    """name -> (content, is a program), without what Alire and GPRbuild write"""
    files = {}
    with tarfile.open(fileobj=io.BytesIO(git('archive', '--format=tar', f'HEAD:{directory}'))) as tar:
        for m in tar:
            if m.isfile():
                files[m.name] = tar.extractfile(m).read(), bool(m.mode & 0o100)
            elif not m.isdir():
                sys.exit(f'{directory}/{m.name}: neither a file nor a directory')
    return files


def archive(top, files):
    out = io.BytesIO()
    with gzip.GzipFile('', 'wb', 9, out, 0) as z, tarfile.open(fileobj=z, mode='w', format=tarfile.USTAR_FORMAT) as tar:
        for name, (content, program) in sorted(files.items()):
            info = tarfile.TarInfo(f'{top}/{name}')
            info.size, info.mode = len(content), 0o755 if program else 0o644
            info.mtime = 0x5E000000             # The same for all releases. 0 makes some programs complain
            tar.addfile(info, io.BytesIO(content))
    return out.getvalue()


def without_pins(text):
    """The comment in front of the pins goes, too"""
    text, n = re.subn(r'(\n#[^\n]*)*\n\[\[pins\]\]\n([^\n]+\n)*\Z', '', text)
    assert n == 1 and 'pins' not in tomllib.loads(text)
    return text


def add_licences(name, licences, files):
    """The texts. Every licence that a file names, or provenance.csv for it, has to be in the manifest"""
    with open(f'{ROOT}/provenance.csv', encoding='utf-8') as f:
        known = {r['path']: r['licence'] for r in csv.DictReader(f)}
    for path, (content, _) in files.items():
        found = re.findall(r'SPDX-License-Identifier: ([^*"\n]+)', content[:2000].decode(errors='replace'))
        for licence in ' AND '.join(found + [known.get(f'{name}/{path}') or gen_leaves.SPDX]).split(' AND '):
            if licence.strip() not in [*licences, REFERENCE_MANUAL]:
                sys.exit(f'{name}/{path}: {licence.strip()} is not in the licences of the crate')
    for licence in licences:
        for path, here in LICENCES[licence].items():
            files[path] = git('show', f'HEAD:{here}'), False


def crates():
    """name -> (directory, manifest, its dependencies), first the runtimes"""
    found, todo = {}, []
    for family in gen_leaves.family_names():
        if not family.startswith('test_'):
            for profile in gen_leaves.load(f'families/{family}.toml')['profiles']:
                todo.append((f'{profile}_{family}', f'leaves/{profile}_{family}'))
    for name, directory in todo:                # It grows
        if name in found:
            continue
        text = git('show', f'HEAD:{directory}/alire.toml').decode()
        pins = {n for p in tomllib.loads(text).get('pins', []) for n in p}
        if pins:
            text = without_pins(text)
        needs = {n: v for d in tomllib.loads(text).get('depends-on', []) for n, v in d.items()}
        for n in pins:
            assert needs[n] == f'={VERSION}', (name, n)
        todo += [(n, n) for n in sorted(pins)]
        found[name] = directory, text
    return found


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('out')
    p.add_argument('index')
    args = p.parse_args()
    for d in (args.out, args.index):
        if os.path.exists(d) and os.listdir(d):
            sys.exit(f'{d} is not empty')
        os.makedirs(d, exist_ok=True)
    if git('status', '--porcelain'):
        sys.exit('commit the changes first: a release has only what is committed')

    sums, families = [], set()
    for name, (directory, manifest) in crates().items():
        about = tomllib.loads(manifest)
        if (about['name'], about['version']) != (name, VERSION):
            sys.exit(f'{directory}/alire.toml: not {name} {VERSION}')
        files = committed(directory)
        files['alire.toml'] = manifest.encode(), False
        add_licences(name, about['licenses'].split(' AND '), files)
        full = f'{name}-{VERSION}'
        data = archive(full, files)
        with open(f'{args.out}/{full}.tar.gz', 'wb') as f:
            f.write(data)
        sums.append(f'{hashlib.sha256(data).hexdigest()}  {full}.tar.gz\n')
        shelf = f'{args.index}/{name[:2]}/{name}'
        os.makedirs(shelf)
        with open(f'{shelf}/{full}.toml', 'w', encoding='utf-8') as f:
            f.write(f'''{manifest}
[origin]
url = "{REPOSITORY}/releases/download/{TAG}/{full}.tar.gz"
hashes = [
"sha256:{hashlib.sha256(data).hexdigest()}",
"sha512:{hashlib.sha512(data).hexdigest()}",
]
''')
        if directory != name:
            family = gen_leaves.load(f'{directory}/alire.toml')['tags'][-1]
            families.add(family)
    with open(f'{args.out}/SHA256SUMS', 'w', encoding='utf-8') as f:
        f.writelines(sorted(sums, key=lambda s: s.split()[1]))
    svd = gen_leaves.load('tools/svd.toml')['version']
    llvm, gcc = (gen_leaves.COMPILERS[c]['crate_version'] for c in ('llvm', 'gcc'))
    with open(f'{args.out}/NOTES.md', 'w', encoding='utf-8') as f:
        f.write('\n'.join([
            f'Ada runtimes for {len(families)} families of chips, as Alire crates of version {VERSION}.', '',
            f'- Compiler: `gnat_llvm` {llvm}, or for most chips GNAT with GCC {gcc}',
            '- Registers: from the SVDs of [ada-machine-svd]'
            f'(https://github.com/Ada-Machine-Org/ada-machine-svd/releases/tag/{svd}) {svd}',
            f'- What was tested, and where: [docs/STATUS.md]({REPOSITORY}/blob/{TAG}/docs/STATUS.md)',
            f'- How to use a runtime: [README]({REPOSITORY}/blob/{TAG}/README.md#use-a-runtime)', '',
            'The files are for Alire, which gets them when this release is in its index. The crates `rts_*` have the sources of the others.', ''
        ]))
    print(f'{len(sums)} crates of version {VERSION}')


if __name__ == '__main__':
    main()
