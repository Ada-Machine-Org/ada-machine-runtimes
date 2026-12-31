#!/bin/sh
#  fetch-compiler.sh llvm DIR: downloads the release of GNAT-LLVM that
#  compilers/llvm/compiler.toml names
#  fetch-compiler.sh gcc DIR FAMILY: the GNAT with GCC for the processor of this
#  family, from compilers/gcc/compiler.toml
set -eu
here=$(cd "$(dirname "$0")" && pwd)
set -- "$1" "$2" $(python3 - "$here/.." "$1" "${3:-}" <<'END'
import sys
import tomllib


def load(path):
    with open(f'{sys.argv[1]}/{path}', 'rb') as f:
        return tomllib.load(f)


release, driver = load(f'compilers/{sys.argv[2]}/compiler.toml')['release'], 'llvm'
if sys.argv[2] == 'gcc':
    arch = load(f'families/{sys.argv[3]}.toml')['arch']
    driver = load('compilers/gcc/arch.toml')[arch]['target']
    release = release[driver]
print(release['url'], release['sha256'], driver)
END
)
"$here/fetch.sh" "$3" "$4" "$2"
"$2/bin/$5-gcc" --version | head -1
