// A small Lua for the desk, on musl's maths, with the physics in C beside it: what the tests
// and the benchmark run (make native). KUBB_LUA=1 leaves the C out.
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
int kubb_physics_open(lua_State *L);
static int l_clock(lua_State *L) {   // seconds, to the nanosecond
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	lua_pushnumber(L, (double)t.tv_sec + (double)t.tv_nsec * 1e-9);
	return 1;
}
static int trace(lua_State *L) { luaL_traceback(L, L, lua_tostring(L, 1), 1); return 1; }
int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: kubblua script.lua [args]\n"); return 2; }
	lua_State *L = luaL_newstate();
	luaL_openlibs(L);
	lua_register(L, "nanoclock", l_clock);
	if (!getenv("KUBB_LUA")) { kubb_physics_open(L); lua_pop(L, 1); }
	lua_createtable(L, argc, 1);
	for (int i = 0; i < argc; i++) { lua_pushstring(L, argv[i]); lua_rawseti(L, -2, i - 1); }
	lua_setglobal(L, "arg");
	lua_pushcfunction(L, trace);
	int bad = luaL_loadfile(L, argv[1]);
	if (!bad) { for (int i = 2; i < argc; i++) lua_pushstring(L, argv[i]); bad = lua_pcall(L, argc - 2, 0, 1); }
	if (bad) fprintf(stderr, "%s\n", lua_tostring(L, -1));
	lua_close(L);
	return bad ? 1 : 0;
}
