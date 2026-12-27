#!/bin/sh
# native/web/kubb.wasm: Lua 5.4 with the physics in C, for the web page, the pitch server and the
# replay checker (docs/NATIVE.md "On the web"). Built by hand after a change to native/ and kept in
# the repository, so no client needs a compiler; `node tools/manifest.mjs check` fails while it was
# built from other C. Then `make manifest`.
# Needs emcc (EM_CONFIG when Homebrew's guesses its folders wrong) and KUBB_RUNTIME, as build.sh does.
set -e
cd "$(dirname "$0")/../.."
R=${KUBB_RUNTIME:?"the folder that holds CLua (throwingwood-kotlin/engine/src/main/cpp)"}
FROM=$(node tools/native/built-from.mjs)
set --
for f in "$R"/CLua/lua/*.c; do
	case $f in */lua.c | */luac.c | */liolib.c | */loslib.c | */loadlib.c | */linit.c) ;; *) set -- "$@" "$f" ;; esac
done
emcc -O3 -ffp-contract=off -fno-strict-aliasing -w -DKUBB_BUILT_FROM="\"$FROM\"" \
	"-Dluai_makeseed(L)=((unsigned int)0x2a)" -I"$R/CLua/include" native/phys.c native/web.c "$@" \
	-sSUPPORT_LONGJMP=wasm -sSTANDALONE_WASM=1 --no-entry -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=1MB \
	-sINITIAL_MEMORY=16MB -o native/web/kubb.wasm
ls -l native/web/kubb.wasm
