#!/bin/sh
#  fetch-compiler.sh DIR: downloads the compiler that families/compiler.toml names
set -eu
here=$(cd "$(dirname "$0")" && pwd)
value () { sed -n "s/^$1 = \"\(.*\)\"/\1/p" "$here/../families/compiler.toml"; }
"$here/fetch.sh" "$(value url)" "$(value sha256)" "$1"
"$1/bin/llvm-gcc" --version | head -1
