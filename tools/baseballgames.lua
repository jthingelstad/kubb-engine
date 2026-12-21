-- Whole games of Baseball Kubb, computer against computer, on the real physics:
--   lua5.4 tools/baseballgames.lua <level away> <level home> <seed> <games> [--core]
-- prints a line a game and a summary.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
import = dofile(here .. "/import.lua")(here .. "/..")
import "core/match"
import "core/world"
import "core/autothrow"
import "modes/baseball/mode"
local match, world, auto = tw.match, tw.world, tw.autothrow

-- One game. levels: { A = level, B = level };
local function play(levels, seed)
	local m = match.new { variant = "baseball", first = "A", surface = "Grass", start = { year = 2026, month = 12, day = 21, hour = 9, min = 0 },
		teams = { A = { name = "Away", players = { { name = "Away" } } }, B = { name = "Home", players = { { name = "Home" } } } } }
	local r = auto.rng(seed)
	local n = { batons = 0, tosses = 0, refills = 0, early = 0, crowd = 0, time = 0 }
	while m.game.phase ~= "over" do
		m.game.raisePolicy = tw.cpu.raisePolicy(levels[m.game.defender])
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
		for _, e in ipairs(m.game.variant.events) do
			if e.kind == "refill" then n.refills = n.refills + 1 end
			if e.kind == "strike" and e.why == "early" then n.early = n.early + 1 end
		end
		for _, side in ipairs { "A", "B" } do n.crowd = math.max(n.crowd, #m.game:baseKubbs(side)) end
		assert(n.batons + n.tosses < 3000, "a game that does not end")
	end
	return m, n
end

dofile(here .. "/pieces.lua")(arg, here .. "/..")
local levels = { A = arg[1] or "club", B = arg[2] or "club" }
local seed, games = tonumber(arg[3]) or 1, tonumber(arg[4]) or 10
local sum, how = { A = 0, B = 0, kings = 0, batons = 0, tosses = 0, early = 0, home = 0 }, {}
for i = 1, games do
	local m, n = play(levels, seed * 7919 + i)
	local g, b = m.game, m.game.variant.box
	sum.A, sum.B, sum.kings = sum.A + b.A.runs, sum.B + b.B.runs, sum.kings + b.A.kings + b.B.kings
	sum.batons, sum.tosses, sum.early = sum.batons + n.batons, sum.tosses + n.tosses, sum.early + n.early
	if g.winner == "B" then sum.home = sum.home + 1 end
	how[g.how] = (how[g.how] or 0) + 1
	print(string.format("%d\t%d-%d\tK %d-%d\t%s\t%s\tbatons %d\ttosses %d\trefills %d\tearly %d\tcrowd %d\t%.0f s\t%s | %s", i, b.A.runs, b.B.runs,
		b.A.kings, b.B.kings, g.winner, g.how, n.batons, n.tosses, n.refills, n.early, n.crowd, n.time,
		table.concat(g.variant.innings.A, " "), table.concat(g.variant.innings.B, " ")))
end
local hows = {}
for k, v in pairs(how) do hows[#hows + 1] = k .. " " .. v end
table.sort(hows)
print(string.format("mean %.1f-%.1f  kings %.2f  batons %.0f  tosses %.0f  early kings %.2f  home wins %d of %d  (%s)",
	sum.A / games, sum.B / games, sum.kings / games, sum.batons / games, sum.tosses / games, sum.early / games, sum.home, games, table.concat(hows, ", ")))
