// Lua 5.4 with the physics in C, as one WebAssembly module: what the web page, the pitch server
// and the replay checker run (docs/NATIVE.md "On the web"). Built by tools/native/web.sh and
// driven by native/web/runtime.mjs, the only thing that calls these. Text goes in through
// kubb_room's buffer and comes out as a pointer with kubb_length bytes, good until the next call.
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#define API(name) __attribute__((export_name(#name))) name
#ifndef KUBB_BUILT_FROM
#define KUBB_BUILT_FROM ""
#endif

int kubb_physics_open(lua_State *L);
__attribute__((import_module("kubb"), import_name("clock"))) double host_clock(void);

static size_t length;
static int l_clock(lua_State *L) { lua_pushnumber(L, host_clock()); return 1; }

static const char *answer(lua_State *L) {
	const char *s = luaL_tolstring(L, -1, &length);   // stays on the stack until the next call
	return s;
}
static int trace(lua_State *L) {
	const char *s = lua_tostring(L, 1);
	luaL_traceback(L, L, s ? s : "error without words", 1);
	return 1;
}

// The hash of the C this was built from: tools/manifest.mjs holds it to native/.
const char *API(kubb_built_from)(void) { length = strlen(KUBB_BUILT_FROM); return KUBB_BUILT_FROM; }
size_t API(kubb_length)(void) { return length; }
void *API(kubb_room)(size_t n) { return malloc(n ? n : 1); }
void API(kubb_free)(void *p) { free(p); }

// A Lua state. No io, os or package: the engine uses none of them.
lua_State *API(kubb_new)(void) {
	static const luaL_Reg LIBS[] = {
		{ LUA_GNAME, luaopen_base }, { LUA_COLIBNAME, luaopen_coroutine }, { LUA_TABLIBNAME, luaopen_table },
		{ LUA_STRLIBNAME, luaopen_string }, { LUA_MATHLIBNAME, luaopen_math }, { LUA_UTF8LIBNAME, luaopen_utf8 },
		{ LUA_DBLIBNAME, luaopen_debug }, { NULL, NULL } };
	lua_State *L = luaL_newstate();
	if (!L) return NULL;
	for (const luaL_Reg *l = LIBS; l->func; l++) { luaL_requiref(L, l->name, l->func, 1); lua_pop(L, 1); }
	lua_register(L, "__kubbClock", l_clock);
	lua_newtable(L);
	lua_setglobal(L, "__kubbSources");
	return L;
}
// The physics in C, before the engine it belongs to is loaded (runtime.mjs decides which that is).
void API(kubb_physics)(lua_State *L) { kubb_physics_open(L); lua_pop(L, 1); }
void API(kubb_close)(lua_State *L) { lua_close(L); }
// Lua's memory, in bytes.
double API(kubb_memory)(lua_State *L) { return lua_gc(L, LUA_GCCOUNT) * 1024.0 + lua_gc(L, LUA_GCCOUNTB); }

// One module's source, by name.
void API(kubb_module)(lua_State *L, const char *name, size_t n, const char *text, size_t m) {
	lua_settop(L, 0);
	lua_getglobal(L, "__kubbSources");
	lua_pushlstring(L, name, n);
	lua_pushlstring(L, text, m);
	lua_rawset(L, -3);
	lua_settop(L, 0);
}

static int bad;
int API(kubb_failed)(void) { return bad; }

// A chunk of Lua; its first result as text (nil is "nil"), or the error with where it came from.
const char *API(kubb_run)(lua_State *L, const char *text, size_t n) {
	lua_settop(L, 0);
	lua_pushcfunction(L, trace);
	bad = luaL_loadbufferx(L, text, n, "=host", "t");
	if (!bad) bad = lua_pcall(L, 0, 1, 1);
	return answer(L);
}

// kubbCall(method, arguments): the engine's one door.
const char *API(kubb_call)(lua_State *L, const char *method, size_t n, const char *text, size_t m) {
	lua_settop(L, 0);
	lua_pushcfunction(L, trace);
	lua_getglobal(L, "kubbCall");
	lua_pushlstring(L, method, n);
	lua_pushlstring(L, text, m);
	bad = lua_pcall(L, 2, 1, 1);
	if (!bad && lua_type(L, -1) != LUA_TSTRING) { bad = 1; lua_pushliteral(L, "no result"); }
	return answer(L);
}
