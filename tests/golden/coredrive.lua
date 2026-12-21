-- The core's golden driver (tests/golden/core.mjs; docs/DETERMINISM.md): what the Playdate
-- plays, since it vendors core/ alone and applies no tune. A few of `tools/physmatch.lua
-- --core`'s matches, the same teams, first team and computer's hand (autothrow.rng(seed *
-- 7919 + game)), every throw simulated by core/world to rest and cut short at a turn limit,
-- with a hash after every throw: FNV-1a over the game file so far (match.file) and every body's place,
-- orientation, toppled and out flags at rest, numbers written with %.17g, so a change to
-- the core's defaults that moves anything a player could see moves a hash. Pure core: no
-- session, no tune, nothing from the web's or the iPhone's set.
--
-- golden.core.matches(): the matches. golden.core.play(match): { name, start, actions =
-- { { type, hash }, ... }, winner, turns }.
import "core/match"
import "core/world"
import "core/autothrow"
import "core/notation"
import "core/cpu"
local match, world, autothrow, notation = tw.match, tw.world, tw.autothrow, tw.notation

local core = {}

local function fnv(text)
	local h = 0x811c9dc5
	for i = 1, #text do h = ((h ~ text:byte(i)) * 0x01000193) & 0xffffffff end
	return string.format("%08x", h)
end

local NAMES = { A = { "Alex", "Kim", "Max", "Nell", "Otto", "Pia" }, B = { "Sam", "Lee", "Dana", "Rae", "Sol", "Tam" } }
local function team(side, size)
	local ps = {}
	for j = 1, size do ps[j] = { name = NAMES[side][j] } end
	return { name = "Team " .. side, players = ps }
end

-- physmatch's games at seed 1 (`--core --seed 1 --surface ...`), the computer level
-- physmatch throws at when none is given, each played out (physmatch's own limit, 40
-- turns, then the side to throw resigns): games 1 to 3 one a surface, game 4 on grass.
function core.matches()
	return {
		{ name = "c01-grass", game = 1, seed = 1, surface = "Grass", maxTurns = 40 },
		{ name = "c02-sand", game = 2, seed = 1, surface = "Sand", maxTurns = 40 },
		{ name = "c03-snow", game = 3, seed = 1, surface = "Snow", maxTurns = 40 },
		{ name = "c04-grass", game = 4, seed = 1, surface = "Grass", maxTurns = 40 },
	}
end

local function num(v) return string.format("%.17g", v) end

-- The bodies at rest, in id order.
local function restText(res)
	local ids = {}
	for id in pairs(res.bodies) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
	local out = { num(res.time), tostring(res.steps), tostring(res.completion) }
	for _, id in ipairs(ids) do
		local b = res.bodies[id]
		out[#out + 1] = table.concat({ tostring(id), b.kind, num(b.x), num(b.y), num(b.z), num(b.qw), num(b.qx),
			num(b.qy), num(b.qz), tostring(b.toppled), tostring(b.out) }, " ")
	end
	return table.concat(out, "\n")
end

function core.play(m)
	local gi = m.game
	local base = { year = 2026, month = 11, day = 20, hour = 9, min = 0 }
	local start = notation.addMinutes(base, (gi - 1) * 41)
	local g = match.new { start = start, first = (gi % 2 == 0) and "B" or "A", surface = m.surface,
		teams = { A = team("A", (gi - 1) % 6 + 1), B = team("B", (gi + 1) % 6 + 1) } }
	g.game.raisePolicy = tw.cpu.raisePolicy(nil)
	local r = autothrow.rng(m.seed * 7919 + gi)
	-- the game file so far (match.file), its finish time fixed
	local function file() return (match.file(g, base, "0.0.1")) end
	local res = { name = m.name, start = fnv(file()), actions = {} }
	while not match.over(g) do
		if g.game.turn > m.maxTurns then
			match.resign(g)
			res.actions[#res.actions + 1] = { type = "resign", hash = fnv(file()) }
			break
		end
		local s = match.setup(g)
		if not s then break end
		local a = autothrow.choose(s, r)
		local w = world.new { surface = s.surface or "grass", pieces = match.worldPieces(s) }
		autothrow.launch(w, s, a)
		world.run(w)
		local rest = world.result(w)
		match.resolve(g, rest, not a.legal)
		res.actions[#res.actions + 1] = { type = s.kind == "toss" and "toss" or "throw",
			hash = fnv(file() .. "\n" .. restText(rest)) }
	end
	res.winner = g.game.winner and match.teamName(g.game.winner) or false
	res.turns = g.game.turn
	return res
end

tw.golden = tw.golden or {}
tw.golden.core = core
