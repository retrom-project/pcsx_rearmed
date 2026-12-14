#!/usr/bin/env bash
set -euo pipefail
umask 022

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
output=${1:?absolute empty output directory is required}
python3 "$root/.github/rpg-runtime/candidate_descriptor.py" prepare "$output"
mkdir -p "$root/.retrom-build"
work=$(mktemp -d "$root/.retrom-build/retrom-pcsx-rearmed-web.XXXXXX")
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/raw" "$work/build"
python3 "$root/.github/rpg-runtime/test-expose-content-io-asyncify.py"
source_digest=$(python3 "$root/.github/rpg-runtime/candidate_descriptor.py" digest "$output")
python3 "$root/.github/rpg-runtime/candidate_descriptor.py" paths "$output" > "$work/source-files"
tar --no-recursion --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=go-w \
  -C "$root" --null --verbatim-files-from -T "$work/source-files" -cf "$work/source.tar"

export RETROM_HOST_UID="$(id -u)"
export RETROM_HOST_GID="$(id -g)"
export RETROM_BUILD_JOBS="${RETROM_BUILD_JOBS:-4}"
if ! docker run --rm --platform linux/amd64 --hostname retrom-pcsx-rearmed \
  --env RETROM_HOST_UID --env RETROM_HOST_GID --env RETROM_BUILD_JOBS \
  --volume "$work/source.tar:/source.tar:ro" \
  --volume "$root/.github/rpg-runtime:/recipe:ro" \
  --volume "$work/build:/work" \
  --volume "$work/raw:/output" \
  emscripten/emsdk@sha256:af45409f3199d88db4b1b03af0098532c8fb33a375ac257463eeb0a622870d06 \
  /recipe/build-emulatorjs-core.sh pcsx_rearmed \
  >"$work/build.log" 2>&1; then
  tail -200 "$work/build.log" >&2
  exit 1
fi
if grep -q 'undefined symbol:' "$work/build.log"; then
  tail -100 "$work/build.log" >&2
  exit 1
fi

test "$source_digest" = "$(python3 "$root/.github/rpg-runtime/candidate_descriptor.py" digest "$output")"
stage="$work/stage"
mkdir -p "$stage"
install -m 0644 "$work/raw/pcsx_rearmed_libretro.js" "$stage/"
install -m 0644 "$work/raw/pcsx_rearmed_libretro.wasm" "$stage/"
python3 "$root/.github/rpg-runtime/expose-content-io-asyncify.py" "$stage/pcsx_rearmed_libretro.js"
python3 "$root/.github/rpg-runtime/test-expose-content-io-asyncify.py" \
  --built-js "$stage/pcsx_rearmed_libretro.js" \
  --built-wasm "$stage/pcsx_rearmed_libretro.wasm"
install -m 0644 "$root/COPYING" "$stage/license.txt"
printf '%s\n' '{"minimumEJSVersion":"4.2.3","version":"2.0.2"}' > "$stage/build.json"
printf '%s\n' '{"name":"pcsx_rearmed","extensions":["bin","cue","img","mdf","pbp","toc","cbn","m3u","ccd","chd"],"makeoptions":{"buildpath":"./","makescript":"Makefile.libretro","arguments":[]},"options":{"defaultWebGL2":true},"save":"srm","license":"COPYING","repo":"https://github.com/retrom-project/pcsx_rearmed"}' > "$stage/core.json"

(cd "$stage" && 7z a -mtm=off -mta=off -mtc=off -bd -bso0 -bsp0 -t7z "$output/pcsx_rearmed-wasm.data" \
  pcsx_rearmed_libretro.js pcsx_rearmed_libretro.wasm build.json core.json license.txt)
install -m 0644 "$root/COPYING" "$output/COPYING"

gzip -n -c "$work/source.tar" > "$output/source.tar.gz"
