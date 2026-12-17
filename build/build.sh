#!/bin/sh
# platform: host-agnostic
# spec: tests/build-test.sh
. "$(dirname "$0")/lib.sh"
mkdir -p "${1:?scratch directory required}"
o=$(cd "$1" && pwd -P)
cd "$ROOT"
work=$(mktemp -d "$o/build.XXXXXX")
cat UPSTREAM_VERSION UPSTREAM_SHA256 components/*/version >"$work/inputs"
for name in ca-certs openssl35; do
  sh build/fetch-deps.sh "$name" "$work/deps/$name"
done
sh build/fetch-source.sh "$work/src"
for change in "$ROOT"/patches/*.patch; do (cd "$work/src" && patch -F0 -p1 <"$change") || exit 1; done
cp build/layout.cmake "$work/src/mavergreen-layout.cmake"
echo 'include("${CMAKE_CURRENT_SOURCE_DIR}/mavergreen-layout.cmake")' >>"$work/src/CMakeLists.txt"
sh build/configure.sh "$work" >"$work/config.log" 2>&1 || { cat "$work/config.log"; exit 1; }
if grep 'Manually-specified variables were not used' "$work/config.log"; then cat "$work/config.log"; exit 1; fi
shipyard-cmake --build "$work/obj" --parallel "${JOBS:-4}"
sh build/stage-tree.sh "$work"
sh tests/build-test.sh "$work"
sh tests/macho-test.sh "$work/tree"
for path in tree obj inputs; do
  if [ -L "$o/$path" ]; then unlink "$o/$path"; fi
  [ ! -e "$o/$path" ] || exit 1
  ln -s "${work##*/}/$path" "$o/$path"
done
