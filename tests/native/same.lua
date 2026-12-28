-- The step in C against the step in Lua (docs/NATIVE.md), in one Lua that has both: the
-- same numbers to the last bit, or this fails. Desktop Lua and its own maths serve here:
-- both sides call the same ones.
--   LUA_CPATH=build/native/?.so lua5.4 tests/native/same.lua [part/parts]
-- 1. Games: every golden match (tests/golden/drive.lua) and one of each game mode, played
--    both ways; the hash after every action must agree, and no world may be refused or handed back partway.
-- 2. Steps: in three of the matches, every 7th step taken both ways from the same world,
--    every field of every piece compared.
require "kubbphys"
local native = rawget(_G, "kubbPhysics")

-- An engine of its own, in globals of its own: each game is played in a fresh one,
-- from a match table of its own (a game writes in the one it is given).
local function engine(inC)
	local env, loaded = {}, {}
	for k, v in pairs(_G) do env[k] = v end
	env._G, env.kubbPhysics = env, inC and native or nil
	env.test = function() end
	function env.import(name)
		name = name:gsub("%.lua$", "")
		if loaded[name] then return end
		loaded[name] = true
		return assert(loadfile(name .. ".lua", "t", env))()
	end
	env.import "tests/golden/drive"
	env.import "tests/lua/session/helpers"
	assert((env.tw.world.native and true or false) == inC, "the engine did not take the physics it was given")
	return env
end
local matches = engine(false).tw.golden.matches()
local part, parts = (arg[1] or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)

-- KUBB_TIGHT: the C was built with hardly any room (make native-test), so it is refused worlds
-- and drops steps halfway through throws, and the Lua must carry on from there unnoticed.
local tight = os.getenv("KUBB_TIGHT")
if part == parts then
	assert(loadfile("tests/native/bridge.lua", "t", engine(true)))(tight)
	print("same callbacks, counted slices and crowns")
end
local refused, runs, left = {}, 0, 0
for _, k in ipairs { "run", "advance" } do
	local f = native[k]
	native[k] = function(...)
		local a, b, more = f(...)
		if more then
			left = left + 1
			if not tight then refused[#refused + 1] = "partial " .. k end
		end
		if a then runs = runs + 1 elseif not tight then refused[#refused + 1] = b end
		return a, b, more
	end
end

local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local function mode(o)
	return function(e)
		local session = e.tw.web.session
		session.useTune("pointer")
		local function side(n) return { name = n, players = { { name = n, level = "pro", cpu = true } } } end
		local r = session.new { mode = "match", variant = o.variant, game = o.game, seed = 7, start = START, teams = { A = side "Alex", B = side "Sam" } }
		local out = {}
		for i, s in ipairs(r:cpuPlay {}.steps) do out[i] = tostring(s.h) end
		return out
	end
end
local games = {
	{ "kubb 99", function(e)
		e.tw.web.session.useTune("pointer")
		local out = {}
		for i, s in ipairs(e.manyRace(e.manyBots(8), 3):cpuPlay {}.steps) do out[i] = tostring(s.h) end
		return out
	end },
	{ "king race", mode { variant = "speed" } }, { "power", mode { variant = "power" } }, { "baseball", mode { variant = "baseball" } },
}
for k, m in ipairs(matches) do
	games[#games + 1] = { m.name, function(e)
		local out = {}
		for i, a in ipairs(e.tw.golden.play(e.tw.golden.matches()[k], 1 / 60).actions) do out[i] = type(a) == "table" and tostring(a.hash or a[2]) or tostring(a) end
		return out
	end }
end

local bad = 0
for i, g in ipairs(games) do
	if i % parts == part % parts then
		local c, l = g[2](engine(true)), g[2](engine(false))
		local at
		for k = 1, math.max(#c, #l) do if c[k] ~= l[k] then at = k; break end end
		if at then bad = bad + 1; print("FAIL " .. g[1] .. ": action " .. at .. " of " .. #l .. " differs") else print("same " .. g[1] .. " (" .. #l .. " actions)") end
	end
end

-- 2. Fields only one side keeps: a scratch frame, a hint, a step's own mark.
local APART = { manifoldFrame = true, awakeHint = true, isle = true }
local function copy(v, seen)
	if type(v) ~= "table" then return v end
	if seen[v] then return seen[v] end
	local c = {}
	seen[v] = c
	for k, x in pairs(v) do c[copy(k, seen)] = copy(x, seen) end
	return setmetatable(c, getmetatable(v))
end
local function differ(a, b, path, seen)
	if type(a) ~= "table" or type(b) ~= "table" then
		if type(a) == "function" or a == b or (a ~= a and b ~= b) then return nil end
		return path .. ": Lua " .. tostring(a) .. ", C " .. tostring(b)
	end
	if seen[a] then return nil end
	seen[a] = true
	for k, x in pairs(a) do
		local d = not APART[k] and differ(x, b[k], path .. "." .. tostring(k), seen)
		if d then return d end
	end
	for k in pairs(b) do if a[k] == nil and not APART[k] then return path .. "." .. tostring(k) .. ": Lua has none" end end
	return nil
end
for i, m in ipairs(matches) do
	if not tight and (i == 1 or i == 16 or i == 29) and i % parts == part % parts then
		local e = engine(true)
		local world, steps = e.tw.world, 0
		local step = world.step
		local function both(w)
			steps = steps + 1
			if steps % 7 ~= 0 then return step(w) end
			local c = copy(w, {})
			if c.onContact then c.onContact = function() end end
			if c.onGround then c.onGround = function() end end
			local _, epoch = debug.getupvalue(world.touch, 1)
			world.step, world.native = step, true
			local took = world.carry(c, "run", c.time + world.tune.dt, true)
			world.step, world.native = both, false
			debug.setupvalue(world.touch, 1, epoch)
			step(w)
			local d = took and differ(w, c, "world", {}) or not took and "refused"
			if d then error("step " .. steps .. ": " .. d, 0) end
			return w
		end
		world.native, world.step = false, both
		local ok, err = pcall(e.tw.golden.play, e.tw.golden.matches()[i], 1 / 60)
		if ok and steps > 100 then print("same " .. m.name .. ", step by step (" .. steps .. " steps)")
		else bad = bad + 1; print("FAIL " .. m.name .. ", step by step: " .. tostring(ok and steps .. " steps only" or err)) end
	end
end
-- 3. More touches than there is room for at all: a heap of boxes in one place, with the solver
--    that groups them on (tune.contactIterations).
if part == parts then
	local function heap(inC)
		local e = engine(inC)
		local world = e.tw.world
		world.tune.contactIterations = 4
		local w = world.new { stakes = false }
		for i = 1, 50 do world.addPiece(w, { id = "k" .. i, kind = "kubb", x = (i % 7) * 0.004, y = 4 + (i % 5) * 0.004, z = 0.3 + i % 3 * 0.01, yaw = i, qw = 0.8, qx = 0.6, qy = 0, qz = 0 }) end
		for i = 1, w.n do world.wake(w.bodies[i]) end
		world.run(w, 0.02)
		local t = {}
		for i = 1, w.n do local b = w.bodies[i]; t[i] = string.format("%a %a %a", b.x, b.y, b.vz) end
		return table.concat(t, "\n"), w.contacts
	end
	local n = #refused
	local c, l, touches = heap(true), heap(false)
	while #refused > n do refused[#refused] = nil end
	if c ~= l then bad = bad + 1; print("FAIL a heap of boxes") else print("same a heap of boxes (" .. touches .. " touches)") end
end
for _, why in ipairs(refused) do bad = bad + 1; print("FAIL a world was refused: " .. tostring(why)) end
if tight and left == 0 then bad = bad + 1; print("FAIL the C never ran out of room") end
print(string.format("%d runs in C, %d left to the Lua partway, %d wrong", runs, left, bad))
os.exit(bad == 0 and (runs > 0 or part > #games) and 0 or 1)
