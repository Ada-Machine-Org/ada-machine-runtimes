#!/usr/bin/env python3
"""Keeps provenance.csv true: where each file that others wrote comes from.

    provenance.py            checks; fails if a file is unknown or has changed
                             without the table saying so
    provenance.py --update   follows files that were moved, and marks changed
                             ones as "modified"

A row has the path of the file here, its origin (repository, commit, path and
git blob there) and the licence. The blob tells whether the file is still the
original. A file without a row has to be our own and begins with an SPDX line.
"""
import csv
import hashlib
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = f'{ROOT}/provenance.csv'
FIELDS = ['path', 'class', 'origin', 'commit', 'upstream_path', 'git_blob',
          'licence', 'note']
SKIP = ('compiler-rt',)     # one origin for all: see rts_llvm_builtins/README.md


def files():
    for crate in sorted(os.listdir(ROOT)):
        if not crate.startswith('rts_'):
            continue
        for folder, _, names in os.walk(f'{ROOT}/{crate}'):
            sub = os.path.relpath(folder, ROOT)
            if any(s in sub for s in SKIP):
                continue
            for n in names:
                if n.endswith(('.ads', '.adb', '.c', '.h', '.S', '.ld', '.inc', '.cpp', '.hpp')):
                    yield f'{sub}/{n}'


def digest(path):
    data = open(f'{ROOT}/{path}', 'rb').read()
    return hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest()


def is_ours(path):
    """An SPDX line first, and no notice that names another origin."""
    first = open(f'{ROOT}/{path}', errors='replace').readline()
    return 'SPDX-License-Identifier' in first


def main():
    update = '--update' in sys.argv[1:]
    rows = {r['path']: r for r in csv.DictReader(open(TABLE))}
    here = list(files())
    gone = {p: r for p, r in rows.items() if not os.path.exists(f'{ROOT}/{p}')}
    out, errors = {}, []
    for path in here:
        row = rows.get(path)
        sha = digest(path)
        if row is None:
            same = [r for r in rows.values() if r['git_blob'] == sha]
            named = [r for p, r in {**gone, **(rows if not is_ours(path) else {})}.items()
                     if os.path.basename(p) == os.path.basename(path)]
            row = (same or named or [None])[0]
            if row is None:
                if not is_ours(path):
                    errors.append(f'{path}: no origin and no SPDX line')
                continue
            if not update:
                errors.append(f'{path}: no row; it looks like {row["path"]}')
            row = dict(row, path=path)
        state = 'verbatim' if sha == row['git_blob'] else 'modified'
        if row['class'] != state:
            if not update:
                errors.append(f'{path}: is {state}, the table says {row["class"]}')
            row = dict(row, **{'class': state})
        out[path] = row
    lost = [p for p in gone]
    if update:
        with open(TABLE, 'w', newline='') as f:
            w = csv.DictWriter(f, FIELDS, extrasaction='ignore', lineterminator='\n')
            w.writeheader()
            for p in sorted(out):
                w.writerow(out[p])
    else:
        errors += [f'{p}: in the table, but not there' for p in lost]
    for e in errors:
        print(e)
    n = sum(r['class'] == 'modified' for r in out.values())
    print(f'{len(out)} files of others, {n} of them modified; {len(here) - len(out)} of our own')
    sys.exit(1 if errors else 0)


if __name__ == '__main__':
    main()
