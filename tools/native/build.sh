#!/bin/sh
# build/native/kubblua: Lua 5.4 and musl's maths as the iPhone and Android apps build them,
# with the physics in C. The sources of both are the apps'; KUBB_RUNTIME says where.
set -e
cd "$(dirname "$0")/../.."
R=${KUBB_RUNTIME:?"the folder that holds CLua and CMusl (throwingwood-kotlin/engine/src/main/cpp)"}
B=build/native; M=$R/CMusl/musl; CC=${CC:-clang}
mkdir -p $B/m $B/l
F="-O2 -ffp-contract=off -fno-builtin -fno-modules"
if [ ! -f $B/runtime.a ]; then
	for f in $M/src/math/*.c; do
		$CC -std=c99 $F -nostdinc -U__FP_FAST_FMA -include "$R/CMusl/config/twm_musl.h" -w -I$M/arch/aarch64 -I$M/arch/generic \
			-I$M/src/include -I$M/src/internal -I$M/include -I$R/CMusl/include -I$R/CMusl/config -c "$f" -o "$B/m/$(basename "$f" .c).o"
	done
	for f in $R/CLua/lua/*.c; do
		$CC -std=c99 $F -DLUA_USE_POSIX -include "$R/CLua/config/twl_config.h" -w -I$R/CLua/include -I$R/CLua/config -I$R/CMusl/include \
			-c "$f" -o "$B/l/$(basename "$f" .c).o"
	done
	ar rcs $B/runtime.a $B/m/*.o $B/l/*.o
fi
$CC -std=gnu11 $F -fno-strict-aliasing -Wall -Wno-unused-function -Wno-unused-variable -Wno-parentheses-equality -include "$R/CLua/config/twl_config.h" \
	-I$R/CLua/include -I$R/CLua/config -I$R/CMusl/include native/phys.c native/main.c $B/runtime.a -o $B/kubblua
