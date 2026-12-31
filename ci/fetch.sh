#!/bin/sh
#  fetch.sh URL SHA256 DIR: downloads an archive, checks it, unpacks it into DIR
set -eu
[ ! -d "$3" ] || exit 0
tmp=$(mktemp)
curl -sSfL --retry 3 -o "$tmp" "$1"
echo "$2  $tmp" | sha256sum -c -
mkdir -p "$3"
tar -C "$3" --strip-components=1 -xf "$tmp"
rm "$tmp"
