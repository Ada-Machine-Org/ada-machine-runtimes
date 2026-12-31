#!/bin/sh
#  build-qemu.sh DIR [WORK]: builds QEMU with a machine for the ESP8266 and
#  installs it in DIR
#
#  It is the branch esp8266 of our fork of the QEMU of Espressif.
#  The boot ROM of the chip comes from the repository of the model for QEMU 2.1.
#  Espressif publishes the ROMs of its newer chips under a free licence, but not
#  this one, so it is not in our repository.
#
#  Needs a C compiler, ninja, python3 with venv, flex, bison, pkg-config and the
#  development files of glib, pixman, libgcrypt and libslirp.
set -eu

source=https://github.com/Ada-Machine-Org/qemu
commit=624f7bbb19121940d496e3692c4e1532ee0b1726
rom=https://raw.githubusercontent.com/OSLL/qemu-xtensa/eed6eaf5e92aa88d0c6c43339702be89647fb442/pc-bios/esp8266.rom
rom_sha=32f199bf10da9a08c6c4e1b556b29c7606656b8a6d04e4f17d5afa74e5d98c68

dir=$1
work=${2:-$(mktemp -d)}
mkdir -p "$dir/bin" "$dir/share/qemu" "$work"
dir=$(cd "$dir" && pwd)
work=$(cd "$work" && pwd)

git init -q "$work/qemu"
git -C "$work/qemu" fetch -q --depth 1 "$source" "$commit"
git -C "$work/qemu" checkout -q FETCH_HEAD

mkdir "$work/build"
cd "$work/build"
"$work/qemu/configure" --target-list=xtensa-softmmu --enable-gcrypt \
  --disable-docs --disable-werror --disable-tools --disable-guest-agent \
  --disable-gtk --disable-sdl --disable-vnc --enable-slirp
ninja qemu-system-xtensa
strip -o "$dir/bin/qemu-system-xtensa" qemu-system-xtensa

curl -sSfL --retry 3 -o "$work/esp8266.rom" "$rom"
echo "$rom_sha  $work/esp8266.rom" | sha256sum -c -
cp "$work/esp8266.rom" "$work"/qemu/pc-bios/esp32*.bin "$dir/share/qemu/"
