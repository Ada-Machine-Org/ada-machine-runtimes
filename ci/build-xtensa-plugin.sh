#!/bin/sh
#  build-xtensa-plugin.sh DIR: builds xtensa_esp32.so in DIR. GNAT with GCC takes
#  the description of the ESP32's processor from this plug-in, when
#  XTENSA_GNU_CONFIG names it. Espressif has no release of it.
set -eu
plugin=905b913aa65638be53ac22029c379fa16dab31db
overlays=dd1cf19f6eb327a9db51043439974a6de13f5c7f

#  get REPOSITORY COMMIT DIR
get() {
   [ -d "$3/.git" ] || git init -q "$3"
   git -C "$3" fetch -q --depth 1 "https://github.com/espressif/$1" "$2"
   git -C "$3" checkout -q "$2"
}

get xtensa-dynconfig "$plugin" "$1"
get xtensa-overlays "$overlays" "$1/config"
make -C "$1" CC="${CC:-cc}" xtensa_esp32.so
