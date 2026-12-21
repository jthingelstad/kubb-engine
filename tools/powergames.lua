-- Power Kubb, measured: seeded computer matches with real physics (core/match driven by
-- core/autothrow, as tools/physmatch.lua plays Kubb), each side buying as its level does
-- (modes/power/buyer.lua) or not at all, and what the power did.
--
--   lua5.4 tools/powergames.lua [--n 20] [--seed 1] [--level beginner|club|pro]
--     [--buys both|A|none] [--only move] [--without move] [--maxturns 60] [--table 1] [-v]
--
-- --buys A: only side A buys (who starts alternates), so A's wins are what buying is worth;
-- none: the economy alone. --only and --without limit the shop to one move, or take one out.
-- Prints power earned and moves bought a turn, how often each move is bought, wins, turns a
-- game, and how the side that led in power fared (does the leader run away?).
-- --table 1 prints one table in place of that: for each move its price, how often a side buys
-- it a game when both shop freely, how many of --n games a side wins that may buy it (and
-- nothing else) from one that buys nothing, and what it adds to a game's length. Half of --n
-- is what a move worth nothing wins. It plays --n games ten times over.
-- modes/power/README.md keeps what was found.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/.."
import = dofile(here .. "/import.lua")(sourceDir)
import "core/match"
import "core/world"
import "core/autothrow"
import "modes/list"
dofile(here .. "/pieces.lua")(arg, sourceDir)
local match, world, autothrow, power = tw.match, tw.world, tw.autothrow, tw.power

local o = { n = 20, table = 0, seed = 1, level = "club", buys = "both", maxturns = 60 }
local i = 1
while i <= #arg do
	local a = arg[i]
	if a == "-v" then o.v = true
	else
		local k = a:match("^%-%-(%w+)$")
		if not k then error("unknown argument " .. a) end
		o[k] = tonumber(arg[i + 1]) or arg[i + 1]
		i = i + 1
	end
	i = i + 1
end
local why = power.why
power.why = function(g, id, a)
	if (o.only and id ~= o.only) or (o.without and id == o.without) then return "none" end
	return why(g, id, a)
end

local def = tw.modes.get("power")
local function play()
local T = { turns = 0, earned = 0, bought = {}, moves = 0, wins = { A = 0, B = 0 }, how = {}, throws = 0,
	left = 0, capped = 0, lead = { 0, 0 }, half = { 0, 0 }, first = 0, long = 0, felled = {}, thrown = {}, stuck = 0, rock = { toss = 0, baton = 0, faced = 0 }, stopped = 0 }
for gi = 1, o.n do
	local team = function(side) return { name = "Team " .. side, players = { { name = side == "A" and "Alex" or "Sam",
		cpu = true, level = o.level } } } end
	local first = gi % 2 == 0 and "B" or "A"
	local m = match.new { scene = "forge", surface = "Grass", first = first, variant = "power", cpu = { A = true, B = true },
		teams = { A = team "A", B = team "B" }, mode = "Computer vs Computer" }
	local r = autothrow.rng(o.seed * 7919 + gi)
	local shop = autothrow.rng(o.seed * 104729 + gi)
	local g = m.game
	local v = g.variant
	local atHalf = nil
	while not match.over(m) do
		if g.turn > o.maxturns then T.long = T.long + 1 match.resign(m) break end
		local s = match.setup(m)
		if not s then break end
		if o.buys == "both" or o.buys == s.side then
			for _ = 1, 3 do
				local a = def.cpu({ m = m }, shop)
				if not a then break end
				local ok, why = def.act({ m = m }, a)
				assert(ok, tostring(why))
				T.bought[a.move] = (T.bought[a.move] or 0) + 1
				T.moves = T.moves + 1
				if o.v then print(string.format("  turn %d %s buys %s (%d left)", g.turn, s.side, a.move, v.power[s.side])) end
				s = match.setup(m)
			end
		end
		local armed, side = v.armed or "plain", s.side
		local a = autothrow.choose(s, r, nil, o.level)
		local w = world.new { surface = s.surface or "grass", pieces = match.worldPieces(s), side = side, special = s.special }
		autothrow.launch(w, s, a)
		world.run(w)
		if world.completion(w) == "deadline" then T.stuck = T.stuck + 1 end
		local up = #g:onPitch(function(k) return k.half == g.defender end)
		local kind, turn = s.kind, g.turn
		local res = world.result(w)
		if s.special and s.special.boxes then
			T.rock.faced = T.rock.faced + 1
			if res.firstHit and res.firstHit.with == "boulder" then T.rock[s.kind] = T.rock[s.kind] + 1 end
		end
		if res.shieldHit then T.stopped = T.stopped + 1 end
		match.resolve(m, res, not a.legal)
		T.throws = T.throws + 1
		if kind == "baton" then
			local n = 0
			for _, e in ipairs(v.events) do
				if e.kind == "earn" and (e.why == "field" or e.why == "base") then n = n + 1 end
			end
			T.thrown[armed] = (T.thrown[armed] or 0) + 1
			T.felled[armed] = (T.felled[armed] or 0) + n
		end
		if g.turn ~= turn and g.turn == 5 then atHalf = v.totals.A.earned - v.totals.B.earned end
		if o.v then print(string.format("turn %d %s -> %s  [A %d  B %d]", turn, s.label, m.text, v.power.A, v.power.B)) end
		assert(not def.shape(g), def.shape(g))
	end
	T.turns = T.turns + g.turn
	T.earned = T.earned + v.totals.A.earned + v.totals.B.earned
	T.left = T.left + v.power.A + v.power.B
	T.wins[g.winner] = T.wins[g.winner] + 1
	if g.winner == first then T.first = T.first + 1 end
	T.how[g.how] = (T.how[g.how] or 0) + 1
	if atHalf and atHalf ~= 0 then
		T.half[2] = T.half[2] + 1
		if (atHalf > 0) == (g.winner == "A") then T.half[1] = T.half[1] + 1 end
	end
end
return T
end

local n = o.n
if o.table ~= 0 then
	o.buys, o.only, o.without = "both", nil, nil
	local both = play()
	o.buys = "none"
	local none = play()
	print(string.format("%s, %d games a line, seed %d. Nobody buying: %.1f turns a game, A wins %d. Both buying: %.1f turns, %.0f power and %.2f moves a turn.",
		o.level, n, o.seed, none.turns / n, none.wins.A, both.turns / n, both.earned / both.turns, both.moves / both.turns))
	print("| Move | Price | Bought a side a game | Wins of " .. n .. " with it alone | Turns a game |")
	print("| --- | --- | --- | --- | --- |")
	for _, m in ipairs(power.moves) do
		o.buys, o.only = "A", m.id
		local t = play()
		print(string.format("| %s | %d | %.1f | %d%s | %.1f |", m.name, m.cost, (both.bought[m.id] or 0) / (2 * n), t.wins.A,
			(t.bought[m.id] or 0) == 0 and " (never bought)" or "", t.turns / n))
	end
	return
end
local T = play()
print(string.format("powergames: %s, %d games, seed %d, buys %s%s%s", o.level, n, o.seed, o.buys,
	o.only and (", only " .. o.only) or "", o.without and (", without " .. o.without) or ""))
print(string.format("  turns a game %.1f (%d cut at %d); power earned a turn %.0f; moves a turn %.2f; power left a side %.0f; deadline throws %d",
	T.turns / n, T.long, o.maxturns, T.earned / T.turns, T.moves / T.turns, T.left / (2 * n), T.stuck))
print(string.format("  wins A %d B %d; first to throw %d; ahead in power earned after turn 4 won %d of %d",
	T.wins.A, T.wins.B, T.first, T.half[1], T.half[2]))
local line = {}
for _, mv in ipairs(power.moves) do line[#line + 1] = string.format("%s %d", mv.id, T.bought[mv.id] or 0) end
print("  bought: " .. table.concat(line, ", "))
line = {}
for _, id in ipairs { "plain", "lowg", "giant", "bomb" } do
	if T.thrown[id] then line[#line + 1] = string.format("%s %.2f (%d)", id, T.felled[id] / T.thrown[id], T.thrown[id]) end
end
print("  kubbs down a baton: " .. table.concat(line, ", "))
print(string.format("  throws past a boulder %d, hit first by %d kubbs thrown in and %d batons; batons stopped by a shield %d",
	T.rock.faced, T.rock.toss, T.rock.baton, T.stopped))
line = {}
for h, c in pairs(T.how) do line[#line + 1] = h .. " " .. c end
table.sort(line)
print("  ended: " .. table.concat(line, ", "))
