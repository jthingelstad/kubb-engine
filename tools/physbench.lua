-- How long the physics takes (docs/NATIVE.md): whole seeded computer games, with only the
-- runs of the world timed. Per game: the throws, a typical one, the slowest one in ten and
-- the slowest (ms from release to rest), the physics' whole time, and a digest that must be
-- the same whichever way the step ran. A measuring tool: it changes nothing in the engine.
--   build/native/kubblua tools/physbench.lua [game ...]     the step in C
--   KUBB_LUA=1 build/native/kubblua tools/physbench.lua     the same Lua without it
--   lua5.4 tools/physbench.lua                              a desktop Lua (a coarser clock)
-- Games: 99-8 (Kubb 99, eight players), 99-4, match (two pros), beach.
local imported = {}
if not import then
	function import(name)
		if imported[name] then return end
		imported[name] = true
		return assert(loadfile(name .. ".lua"))()
	end
end
function test() end
import "session/api"
import "tests/lua/session/helpers"
local world, playback, session = tw.world, tw.playback, tw.web.session
session.useTune("pointer")
local clock = rawget(_G, "nanoclock") or os.clock

local depth, spent, throws, steps = 0, 0, {}, 0
local function timed(f, after)
	return function(...)
		if depth > 0 then return f(...) end
		depth = 1
		local t = clock()
		local r = f(...)
		t = clock() - t
		depth, spent = 0, spent + t
		after(t, r, ...)
		return r
	end
end
local sums = {}
playback.advance = timed(playback.advance, function(t, n, pb)
	steps = steps + n
	local s = (sums[pb] or 0) + t
	sums[pb] = s
	if pb.done and n > 0 then throws[#throws + 1] = s * 1000; sums[pb] = nil end
end)
world.run = timed(world.run, function() end)

local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local function match(scene, seed)
	local function side(n) return { name = n, players = { { name = n, level = "pro", cpu = true } } } end
	return session.new { mode = "match", scene = scene, seed = seed, start = START, teams = { A = side "Alex", B = side "Sam" } }
end
local GAMES = {
	["99-8"] = function(k) return manyRace(manyBots(8), 2 + k) end,
	["99-4"] = function(k) return manyRace(manyBots(4), 2 + k) end,
	match = function(k) return match(nil, 10 + k) end,
	beach = function(k) return match("beach", 20 + k) end,
}
local want = #arg > 0 and arg or { "99-8", "99-4", "match", "beach" }
for _, name in ipairs(want) do
	local kind, k = name:match("^(.-):?(%d*)$")
	if not GAMES[kind] then kind, k = name, "" end
	local r = GAMES[kind](tonumber(k) or 1)
	spent, throws, steps = 0, {}, 0
	local whole = clock()
	local log = r:cpuPlay {}.steps
	whole = clock() - whole
	local h = 5381
	for _, s in ipairs(log) do local x = tostring(s.h); for i = 1, #x do h = (h * 33 + x:byte(i)) & 0xffffffff end end
	table.sort(throws)
	local n = #throws
	print(string.format("%-6s throws %d  typical %.2f  one in ten %.2f  slowest %.2f ms  physics %.2f s of %.2f  steps %d (%.1f us each)  digest %08x",
		name, n, throws[(n + 1) // 2] or 0, throws[math.max(1, n * 9 // 10)] or 0, throws[n] or 0, spent, whole, steps, spent / math.max(1, steps) * 1e6, h))
end
