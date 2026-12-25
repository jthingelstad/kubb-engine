-- Whole games of Baseball Kubb, computer against computer, on the real physics:
--   lua5.4 tools/baseballgames.lua <level away> <level home> <seed> <games> [--fear k] [--innings n] [--core]
-- prints a line a game and a summary. --fear sets baseball.tune.kingFear (1: the computer
-- keeps Kubb's margins from the king); --innings is how long a game is (6 to 9, 6 when not
-- given). Changes nothing in the engine.
--
-- A game's line: its number, the runs, the kings, the winner and how, then the batons, the
-- tosses, the refills, the early kings, the kings on the rebound, the bases stood up again
-- because the baton struck a base before the last field kubb ("first"), the bases down early
-- with a field kubb standing ("early base"), the most kubbs on one baseline, the seconds of
-- physics, and the line score.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
import = dofile(here .. "/import.lua")(here .. "/..")
import "core/match"
import "core/world"
import "core/autothrow"
import "modes/baseball/mode"
local match, world, auto = tw.match, tw.world, tw.autothrow

local innings
for k = #arg - 1, 1, -1 do
	if arg[k] == "--innings" then
		innings = assert(math.tointeger(tonumber(arg[k + 1])), "--innings takes a number")
		table.remove(arg, k + 1); table.remove(arg, k)
	end
end
for k = #arg - 1, 1, -1 do
	if arg[k] == "--fear" then
		tw.baseball.tune.kingFear = assert(tonumber(arg[k + 1]), "--fear takes a number")
		table.remove(arg, k + 1); table.remove(arg, k)
	end
end

-- One game. levels: { A = level, B = level };
local function play(levels, seed)
	local m = match.new { variant = "baseball", variantOptions = tw.modes.get("baseball").options { innings = innings },
		first = "A", surface = "Grass", start = { year = 2026, month = 12, day = 21, hour = 9, min = 0 },
		teams = { A = { name = "Away", players = { { name = "Away" } } }, B = { name = "Home", players = { { name = "Home" } } } } }
	local r = auto.rng(seed)
	local n = { batons = 0, tosses = 0, refills = 0, early = 0, rebound = 0, first = 0, earlyBase = 0, crowd = 0, time = 0 }
	while m.game.phase ~= "over" do
		m.game.raisePolicy = tw.cpu.raisePolicy(levels[m.game.defender])
		local g = m.game
		while g.variant.phase == "place" do assert(g:placeKubb(g.variant.wait, g:autoPlace())) end
		local s = match.setup(m)
		if not s then break end
		local a = auto.choose(s, r, nil, levels[s.side])
		local w = world.new { surface = s.surface, pieces = match.worldPieces(s) }
		auto.launch(w, s, a)
		world.run(w)
		local res = world.result(w)
		n.time = n.time + res.time
		n[s.kind == "toss" and "tosses" or "batons"] = n[s.kind == "toss" and "tosses" or "batons"] + 1
		match.resolve(m, res, not a.legal)
		local returned, field, strike = false, false, false
		for _, e in ipairs(m.game.variant.events) do
			if e.kind == "refill" then n.refills = n.refills + 1 end
			if e.kind == "early" then n.early = n.early + 1 end
			if e.kind == "king" and e.rebound then n.rebound = n.rebound + 1 end
			if e.kind == "returned" then returned = true end
			if e.kind == "field" then field = true end
			if e.kind == "strike" then strike = true end
		end
		if returned and field then n.first = n.first + 1 end
		if returned and strike then n.earlyBase = n.earlyBase + 1 end
		for _, side in ipairs { "A", "B" } do n.crowd = math.max(n.crowd, #m.game:baseKubbs(side)) end
		assert(n.batons + n.tosses < 3000, "a game that does not end")
	end
	return m, n
end

dofile(here .. "/pieces.lua")(arg, here .. "/..")
local levels = { A = arg[1] or "club", B = arg[2] or "club" }
local seed, games = tonumber(arg[3]) or 1, tonumber(arg[4]) or 10
local sum = { A = 0, B = 0, kings = 0, batons = 0, tosses = 0, early = 0, rebound = 0, first = 0, earlyBase = 0,
	home = 0, blowouts = 0, ties = 0 }
local how = {}
for i = 1, games do
	local m, n = play(levels, seed * 7919 + i)
	local g, b = m.game, m.game.variant.box
	sum.A, sum.B, sum.kings = sum.A + b.A.runs, sum.B + b.B.runs, sum.kings + b.A.kings + b.B.kings
	for _, k in ipairs { "batons", "tosses", "early", "rebound", "first", "earlyBase" } do sum[k] = sum[k] + n[k] end
	if g.winner == "B" then sum.home = sum.home + 1 end
	if math.abs(b.A.runs - b.B.runs) >= 10 then sum.blowouts = sum.blowouts + 1 end
	if g.how == "kings" or g.how == "throwoff" then sum.ties = sum.ties + 1 end
	how[g.how] = (how[g.how] or 0) + 1
	print(string.format("%d\t%d-%d\tK %d-%d\t%s\t%s\tbatons %d\ttosses %d\trefills %d\tearly %d\trebound %d\tfirst %d\tearly base %d\tcrowd %d\t%.0f s\t%s | %s",
		i, b.A.runs, b.B.runs, b.A.kings, b.B.kings, g.winner, g.how, n.batons, n.tosses, n.refills, n.early, n.rebound,
		n.first, n.earlyBase, n.crowd, n.time, table.concat(g.variant.innings.A, " "), table.concat(g.variant.innings.B, " ")))
end
local hows = {}
for k, v in pairs(how) do hows[#hows + 1] = k .. " " .. v end
table.sort(hows)
print(string.format("mean %.1f-%.1f  kings %.2f  batons %.0f  tosses %.0f  early kings %d  rebound kings %d  bases after the field %d  early bases %d  blowouts %d  ties %d  home wins %d of %d  (%s)",
	sum.A / games, sum.B / games, sum.kings / games, sum.batons / games, sum.tosses / games, sum.early, sum.rebound,
	sum.first, sum.earlyBase, sum.blowouts, sum.ties, sum.home, games, table.concat(hows, ", ")))
