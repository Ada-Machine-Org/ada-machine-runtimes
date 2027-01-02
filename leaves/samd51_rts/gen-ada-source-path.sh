#!/bin/sh
#  gen-ada-source-path.sh -- make the runtime directories of this crate:
#  rts/<profile>-<compiler>/ with ada_source_path, ada_object_path and adalib/,
#  the same in rts/debug/ and rts/checked/, and rts/config/ with the settings.
#  For some compilers there is also runtime.xml.
#
#  Run by Alire as this crate's `post-fetch` AND `pre-build` action
#  (alire.toml [[actions]]); the working directory is the crate root. A project
#  takes one of the directories, `for Runtime ("Ada") use
#  Target_Options.Runtime_Dir`. This script makes all of them, so it need not
#  know the profile and the compiler.
#
#  WHY GENERATED. ada_source_path lists directories that belong to OTHER
#  crates. Their location is known only after Alire has resolved and deployed
#  the dependencies: a fetched crate lands under
#  <cache>/builds/<crate>_<version>_<id>/<hash>/, a path-pinned one at its pin,
#  and no relative path is right for both. Alire exports the root of every
#  crate in the solution as <CRATE>_ALIRE_PREFIX (in post-fetch, pre-build and
#  post-build alike); this script substitutes them.
#
#  TEMPLATE. <profile>/ada_source_path.in, one directory per line, in search
#  order: a unit is taken from the first directory that has it.
#    a plain line      a directory inside THIS crate, written relative to it
#    @crate@/subdir    a directory inside dependency <crate>
#  {Name} in a line is the value of that configuration variable, for sources
#  that depend on one, such as a directory for each chip. The name of the
#  runtime directory then ends with this value: rts/light-llvm-atmega2560/.
#  Blank lines and lines starting with '#' are dropped. The template MUST
#  list exactly the Source_Dirs of the profile, except those of one compiler.
#  GNAT reads this file at bind time and for subunits at compile time, and
#  treats a missing entry as an error and a stale one as nothing at all -- so
#  this script is strict where GNAT is not: a directory that does not exist
#  stops the build, naming the directory. Only if the line has a {Name}, the
#  reason may be that the chip does not have this profile. Then the script goes
#  on without this profile, and target_options.gpr stops if it is the chosen one.
#
#  SETTINGS. Alire writes gnat_config/ again when another project is built with
#  this crate, and not in one step. A compiler that reads a file at this moment
#  finds only a part of it. So the project files and the compiler take the copy
#  in rts/config/: this script waits until a file is complete.
#
#  CLEAN. "alr clean" calls gprclean, and that cleans only what the project files
#  name: the directory of the profile and the compiler that are chosen now. So
#  rts/config/rts_clean.gpr names an abstract project in each directory for
#  objects or libraries, also if it is empty now: this script does not see an
#  option -X of the build. gprclean deletes in the directory of an abstract
#  project what the package Clean of the main project names. target_options.gpr
#  has both.
#
#  Idempotent, and leaves a file untouched (timestamp too) when the content is
#  unchanged, so it is safe to run on every build. A new file replaces the old
#  one in one step, so two builds can run the script at the same time.
#
#  MODE ($1: post-fetch | pre-build; default pre-build). Strict only where it
#  can be: in pre-build, which is immediately before the compile. In
#  post-fetch a directory or the settings may not be there yet: that is no
#  error, the script does not write the file, and leaves the verdict to
#  pre-build.
set -eu

me=gen-ada-source-path
mode=${1:-pre-build}
case $mode in
  post-fetch | pre-build) ;;
  *) echo "$me: unknown mode '$mode' (post-fetch | pre-build)" >&2; exit 1 ;;
esac

mkdir -p rts/config
new=rts/new.$$
trap 'rm -f "$new" "$new.object" "$new.copy" "$new.all"' EXIT

#  replace FILE NEW: if they are different. All are in the same file system, so
#  the "mv" is one step
replace() {
  if cmp -s "$2" "$1"; then return; fi
  cp "$2" "$new.copy"
  mv -f "$new.copy" "$1"
}

#  settings FILE: copies it to rts/config when its last line is there
settings() {
  tries=10
  while :; do
    cat "$1" > "$new" 2>/dev/null || :
    case $(tail -n 1 "$new") in
      end\ *_Config\;) replace "rts/config/${1##*/}" "$new"; return ;;
    esac
    [ "$mode" = pre-build ] || return 0
    [ "$tries" -gt 0 ] || { echo "$me: '$1' is not there or not complete" >&2; exit 1; }
    tries=$((tries - 1))
    sleep 1
  done
}

#  paths TEMPLATE: writes $new; $bad counts the directories that are not there,
#  $other is set if one of them depends on a setting, $part is the value of it,
#  and $unknown is set if it has no value yet
paths() {
  : > "$new"
  bad=0
  other=
  part=
  unknown=
  while IFS= read -r line || [ -n "$line" ]; do
    chosen=
    case $line in
      '' | '#'*) continue ;;
      *'{'*'}'*)
        chosen=yes
        name=${line#*'{'}
        name=${name%%'}'*}
        value=$(sed -n "s/^ *$name *\(:[^=]*\)\{0,1\}:= *\"\(.*\)\";.*/\2/p" rts/config/*_config.gpr 2>/dev/null | head -n 1)
        if [ -z "$value" ]; then
          [ "$mode" = post-fetch ] || echo "$me: no value for $name in rts/config/ (from '$line')" >&2
          bad=$((bad + 1)); unknown=yes; continue
        fi
        part=-$value
        line=${line%%'{'*}$value${line#*'}'} ;;
    esac
    case $line in
      @*@*)
        name=${line#@}
        name=${name%%@*}
        rest=${line#@"$name"@}
        var=$(printf '%s' "$name" | tr 'a-z-' 'A-Z_')_ALIRE_PREFIX
        case $var in
          *[!A-Z0-9_]*) echo "$me: bad crate name '$name' in $1" >&2; bad=$((bad + 1)); continue ;;
        esac
        eval "prefix=\${$var:-}"
        if [ -z "$prefix" ]; then
          bad=$((bad + 1))
          case " $told " in *" $var "*) continue ;; esac
          told="$told $var"
          echo "$me: $var is not set -- is '$name' in this crate's dependency closure, and is this running under alr?" >&2
          continue
        fi
        path=$prefix$rest ;;
      *) path=$PWD/$line ;;
    esac
    if [ -d "$path" ]; then
      printf '%s\n' "$path" >> "$new"
    elif [ -n "$chosen" ]; then
      other=yes
    else
      #  In post-fetch a missing directory is expected (see MODE): count, don't shout.
      [ "$mode" = post-fetch ] || echo "$me: '$path' (from '$line') is not a directory" >&2
      bad=$((bad + 1))
    fi
  done < "$1"
}

for file in gnat_config/*_config.ads gnat_config/*_config.gpr; do
  settings "$file"
done

#  project DIR: one for gprclean, for the files in rts/DIR
project() {
  name=rts_clean_$(printf '%s' "$1" | tr '/-' '__')
  {
    echo "--  For gprclean, by $me"
    echo "abstract project $name is"
    echo "   for Source_Dirs use ();"
    echo "end $name;"
  } > "$new"
  replace "rts/$1/$name.gpr" "$new"
  echo "with \"../$1/$name.gpr\";" >> "$new.all"
}

told=
missing=0
for template in */ada_source_path.in; do
  [ -f "$template" ] || { echo "$me: no */ada_source_path.in in $PWD (the working directory must be the crate root)" >&2; exit 1; }
  profile=${template%/*}
  paths "$template"
  missing=$((missing + bad))
  [ -z "$unknown" ] || continue
  for list in "$profile"/runtime.gnat.*.lst; do
    compiler=${list#*.gnat.}
    compiler=${compiler%.lst}
    #  One directory for each value of RTS_BUILD
    for build in '' debug/ checked/; do
      dir=rts/$build$profile-$compiler$part
      mkdir -p "$dir/adalib" "$dir/obj/gnat"
      [ ! -f "$profile/runtime.gnarl.lst" ] || mkdir -p "$dir/obj/gnarl"
      #  What GPRbuild does not know about the target of this compiler
      [ ! -f "runtime.$compiler.xml" ] || replace "$dir/runtime.xml" "runtime.$compiler.xml"
      [ "$bad" -ne 0 ] || [ -n "$other" ] || replace "$dir/ada_source_path" "$new"
      echo adalib > "$new.object"
      replace "$dir/ada_object_path" "$new.object"
    done
  done
done

#  These directories, and those of other settings that were chosen before
: > "$new.all"
for dir in rts/*/adalib rts/debug/*/adalib rts/checked/*/adalib; do
  dir=${dir%/adalib}
  dir=${dir#rts/}
  for part in adalib obj/gnat obj/gnarl; do
    [ ! -d "rts/$dir/$part" ] || project "$dir/$part"
  done
done
{
  cat "$new.all"
  echo "abstract project Rts_Clean is"
  echo "   for Source_Dirs use ();"
  echo "end Rts_Clean;"
} > "$new"
replace rts/config/rts_clean.gpr "$new"

if [ "$missing" -ne 0 ]; then
  [ "$mode" = post-fetch ] || exit 1
  echo "$me: post-fetch: $missing template director(ies) not there yet; pre-build will check" >&2
fi
