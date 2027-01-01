#!/bin/sh
#  gen-ada-source-path.sh -- write ada_source_path from ada_source_path.in.
#
#  Run by Alire as this crate's `post-fetch` AND `pre-build` action
#  (alire.toml [[actions]]); the working directory is the crate root, which is
#  the runtime directory (`for Runtime ("Ada") use Project'Project_Dir`).
#
#  WHY GENERATED. ada_source_path lists directories that belong to OTHER
#  crates. Their location is known only after Alire has resolved and deployed
#  the dependencies: a fetched crate lands under
#  <cache>/builds/<crate>_<version>_<id>/<hash>/, a path-pinned one at its pin,
#  and no relative path is right for both. Alire exports the root of every
#  crate in the solution as <CRATE>_ALIRE_PREFIX (in post-fetch, pre-build and
#  post-build alike); this script substitutes them.
#
#  TEMPLATE. One directory per line, in search order: a unit is taken from the
#  first directory that has it.
#    a plain line      a directory inside THIS crate, written relative to it
#    @crate@/subdir    a directory inside dependency <crate>
#  {Name} in a line is the value of that configuration variable, for sources
#  that depend on one, such as a directory for each chip.
#  Blank lines and lines starting with '#' are dropped. The template MUST
#  list exactly the leaf's Source_Dirs (plus its own gnat_config/ and src/).
#  GNAT reads this file at bind time and for subunits at compile time, and
#  treats a missing entry as an error and a stale one as nothing at all -- so
#  this script is strict where GNAT is not: a directory that does not exist
#  stops the build, naming the directory.
#
#  Idempotent, and leaves the file untouched (timestamp too) when the content
#  is unchanged, so it is safe to run on every build.
#
#  MODE ($1: post-fetch | pre-build; default pre-build). Strict only where it
#  can be: in pre-build, which is immediately before the compile. In
#  post-fetch a directory may not be there yet: that is no error, the script
#  writes nothing, says so, and leaves the verdict to pre-build.
set -eu

mode=${1:-pre-build}
case $mode in
  post-fetch | pre-build) ;;
  *) echo "gen-ada-source-path: unknown mode '$mode' (post-fetch | pre-build)" >&2; exit 1 ;;
esac

tpl=ada_source_path.in
out=ada_source_path
me=gen-ada-source-path

[ -f "$tpl" ] || { echo "$me: $PWD/$tpl not found (the working directory must be the crate root)" >&2; exit 1; }

tmp=$out.tmp.$$
trap 'rm -f "$tmp"' EXIT
: > "$tmp"
bad=0
told=

while IFS= read -r line || [ -n "$line" ]; do
  case $line in
    '' | '#'*) continue ;;
    *'{'*'}'*)
      name=${line#*'{'}
      name=${name%%'}'*}
      value=$(sed -n "s/^ *$name *\\(:[^=]*\\)\\{0,1\\}:= *\"\\(.*\\)\";.*/\\2/p" gnat_config/*_config.gpr 2>/dev/null | head -n 1)
      if [ -z "$value" ]; then
        [ "$mode" = post-fetch ] || echo "$me: no value for $name in gnat_config/ (from '$line')" >&2
        bad=$((bad + 1)); continue
      fi
      line=${line%%'{'*}$value${line#*'}'} ;;
  esac
  case $line in
    @*@*)
      name=${line#@}
      name=${name%%@*}
      rest=${line#@"$name"@}
      var=$(printf '%s' "$name" | tr 'a-z-' 'A-Z_')_ALIRE_PREFIX
      case $var in
        *[!A-Z0-9_]*) echo "$me: bad crate name '$name' in $tpl" >&2; bad=1; continue ;;
      esac
      eval "prefix=\${$var:-}"
      if [ -z "$prefix" ]; then
        case " $told " in *" $var "*) continue ;; esac
        told="$told $var"
        echo "$me: $var is not set -- is '$name' in this crate's dependency closure, and is this running under alr?" >&2
        bad=1; continue
      fi
      path=$prefix$rest ;;
    *) path=$line ;;
  esac
  if [ ! -d "$path" ]; then
    #  In post-fetch a missing directory is expected (see MODE): count, don't shout.
    [ "$mode" = post-fetch ] || echo "$me: '$path' (from '$line') is not a directory" >&2
    bad=$((bad + 1)); continue
  fi
  printf '%s\n' "$path" >> "$tmp"
done < "$tpl"

if [ "$bad" -ne 0 ]; then
  if [ "$mode" = post-fetch ]; then
    echo "$me: post-fetch: $bad template director(ies) not there yet; $out not written, pre-build will check" >&2
    exit 0
  fi
  exit 1
fi
[ -s "$tmp" ] || { echo "$me: $tpl lists no directories" >&2; exit 1; }

if [ -f "$out" ] && cmp -s "$tmp" "$out"; then
  :
else
  mv "$tmp" "$out"
fi
