-- Baseball Kubb's rulebook (modes/baseball), driven by scripted outcomes: no physics.
import "core/match"
import "core/save"
import "modes/baseball/mode"
local baseball, rules, pitch, save, match = tw.baseball, tw.rules, tw.pitch, tw.save, tw.match
local def = baseball.def

-- How many innings the games of a test have: six, but in within(n, fn), and in lengths(), which
-- plays a test at all four.
local N, WORD = 6, { [6] = "six", [7] = "seven", [8] = "eight", [9] = "nine" }
local function chosen() return def.options { innings = N } end
local function newGame(first)
	return rules.new { def = def, first = first or "A", variantOptions = chosen(),
		teams = { A = { name = "Brad", players = { { name = "Brad" } } }, B = { name = "Andy", players = { { name = "Andy" } } } } }
end

local function within(n, fn)
	N = n
	local ok, err = pcall(fn)
	N = 6
	if not ok then error(err, 0) end
end
local function lengths(name, fn)
	for n = 6, 9 do test(name .. " (" .. n .. " innings)", function() within(n, fn) end) end
end

local function view(g) return baseball.view(g) end
local function shape(g) return def.shape(g, chosen()) end
local function events(g)
	local out = {}
	for i, e in ipairs(g.variant.events) do out[i] = e.kind end
	return table.concat(out, " ")
end

local function ten(g)
	local c = g:census()
	expect.eq(c.total, 10)
	expect.eq(c.pitch + c.hand + c.out + c.punish, 10)
end

-- Every kubb left standing goes where a person is offered it first.
local function place(g)
	while g.variant.phase == "place" do expect.truthy(g:placeKubb(g.variant.wait, g:autoPlace())) end
end

-- Every kubb due is thrown in, standing, spread over the target half (and the kubbs left
-- standing in the half before are placed).
local function inkast(g)
	place(g)
	local n = 0
	while g.phase ~= "batons" and g.phase ~= "over" do
		n = n + 1
		local y = g.defender == "B" and 6 or 2
		g:toss { rest = { x = -2.2 + 0.45 * n, y = y, standing = true, angle = 0 }, moved = {} }
	end
	return n
end

local function ids(list, n)
	local out = {}
	for i = 1, n do out[i] = assert(list[i], "not enough standing").id end
	return out
end

-- One baton by the film's codes: M miss, P a base down too early, F<n> field kubbs, B<n>
-- base kubbs, FB the last field kubb and a base (the baton struck the field kubb first), K
-- king; E the king early, H a helicopter. And BF: the last field kubb and a base, the baton
-- striking the base first; R everything left and then the king, on the rebound.
local function throw(g, code)
	local d = g.defender
	local field, base = g:fieldKubbs(d), g:baseKubbs(d)
	local o = {}
	if code == "P" then expect.truthy(#field > 0, "P needs a field kubb standing") o.toppled = ids(base, 1)
	elseif code == "K" then expect.truthy(g:need().kingShot, "the king is due") o.kingToppled = true
	elseif code == "E" then o.kingToppled = true
	elseif code == "H" then o.illegal, o.toppled = true, (#field > 0 or #base > 0) and ids(#field > 0 and field or base, 1) or {}
	elseif code == "FB" or code == "BF" then
		expect.eq(#field, 1)
		local f, b = field[1].id, base[1].id
		o.toppled = { f, b }
		o.batonT = { [f] = code == "FB" and 0.1 or 0.2, [b] = code == "FB" and 0.2 or 0.1 }
	elseif code == "R" then
		o.toppled, o.touchT, o.kingToppled = {}, { king = 2 }, true
		for i, k in ipairs(field) do o.toppled[#o.toppled + 1], o.touchT[k.id] = k.id, 0.1 * i end
		for i, k in ipairs(base) do o.toppled[#o.toppled + 1], o.touchT[k.id] = k.id, 0.5 + 0.1 * i end
		if #field > 0 then o.batonT = { [field[1].id] = 0.1 } end
	elseif code ~= "M" then
		local what, n = code:match("^([FB])(%d*)$")
		n = tonumber(n) or 1
		if what == "B" then expect.eq(#field, 0, "bases are due") end
		o.toppled = ids(what == "F" and field or base, n)
	end
	g:throwBaton(o)
	ten(g)
end

local function play(g, codes)
	local n = inkast(g)
	for code in codes:gmatch("%S+") do throw(g, code) end
	return n
end

-- ---------- the filmed game ----------

-- trials/baseball-kubb/halves.csv in the workstream's repository: the half, the kubbs
-- inkasted, the batons, the runs, the field kubbs left, and the score after it.
local FILM = {
	{ "T1", 0, "M M M", 0, 0, 0, 0 }, { "B1", 0, "B M M M", 1, 0, 0, 1 },
	{ "T2", 1, "F B B B B M", 4, 0, 4, 1 }, { "B2", 5, "F M F3 F B B", 2, 0, 4, 3 },
	{ "T3", 7, "F4 M F2 F M B", 1, 0, 5, 3 }, { "B3", 8, "F3 F P F F2 M", 0, 1, 5, 3 },
	{ "T4", 7, "F4 F F F K M", 1, 0, 6, 3 }, { "B4", 0, "M B B B M B", 4, 0, 6, 7 },
	{ "T5", 4, "F2 F2 M M B M", 1, 0, 7, 7 }, { "B5", 5, "F4 F B M K M", 2, 0, 7, 9 },
	{ "T6", 0, "M M B B M", 2, 0, 9, 9 }, { "B6", 2, "F M F M B B", 2, 0, 9, 11 },
	{ "T7", 4, "F F M M F F", 0, 0, 9, 11 }, { "B7", 4, "F4 M B M B M", 2, 0, 9, 13 },
	{ "T8", 6, "F2 F2 F F M M", 0, 0, 9, 13 }, { "B8", 6, "M F2 F2 F2 M M", 0, 0, 9, 13 },
	{ "T9", 6, "F2 F2 M F FB M B M", 2, 0, 11, 13 },
}

test("baseball: the filmed game, of nine innings, baton by baton, gives its line score", function() within(9, function()
	local g = newGame()
	local batons = 0
	for _, h in ipairs(FILM) do
		local v = g.variant
		expect.eq((v.half == "top" and "T" or "B") .. v.inning, h[1])
		local side = g.attacker
		local left = v.box[side].left
		expect.eq(play(g, h[3]), h[2], h[1] .. " inkast")
		local line = v.innings[side]
		expect.eq(line[#line], h[4], h[1] .. " runs")
		expect.eq(v.box[side].left - left, h[5], h[1] .. " left")
		expect.eq(v.box.A.runs, h[6], h[1] .. " away"); expect.eq(v.box.B.runs, h[7], h[1] .. " home")
		if h[1] == "B3" then
			place(g)
			expect.eq(#g:baseKubbs("A"), 3, "three bases behind Brad"); expect.eq(#g:baseKubbs("B"), 0)
		end
		for _ in h[3]:gmatch("%S+") do batons = batons + 1 end
	end
	expect.eq(batons, 98)
	expect.eq(g.phase, "over"); expect.eq(g.winner, "B"); expect.eq(g.how, "innings")
	local s = view(g)
	expect.eq(s.innings, 9); expect.eq(s.last, true)
	expect.eq(table.concat(s.line.A.innings, " "), "0 4 1 1 1 2 0 0 2")
	expect.eq(table.concat(s.line.B.innings, " "), "1 2 0 4 2 2 2 0")
	expect.eq(s.line.A.R, 11); expect.eq(s.line.B.R, 13)
	expect.eq(s.line.A.K, 1); expect.eq(s.line.B.K, 1); expect.eq(s.line.B.LS, 1)
	expect.eq(s.box.A.batons + s.box.B.batons, 98)
	expect.eq(events(g), "strike half final")
	expect.eq(shape(g), nil)
	-- what it says of each seat
	local m = { game = g, cpu = {}, lineup = { A = { { level = "pro", cpu = true, id = "x" } }, B = { { id = "y" } } } }
	local brad, andy = def.facts({ m = m }, "A"), def.facts({ m = m }, "B")
	expect.eq(brad.result, "lost"); expect.eq(brad.away, true); expect.eq(brad.runs, 11); expect.eq(brad.against, 13)
	expect.eq(brad.kings, 1); expect.eq(brad.base, 10); expect.eq(brad.biggestInning, 4); expect.eq(brad.behind, 4)
	expect.eq(andy.result, "won"); expect.eq(andy.biggestInning, 4); expect.eq(andy.behind, 3)
	expect.eq(andy.base, 12); expect.eq(andy.mostField, 4); expect.eq(andy.mostBase, 1); expect.eq(andy.innings, 9)
	expect.eq(andy.scoreless, 2); expect.eq(brad.scoreless, 3); expect.eq(andy.walkoff, false); expect.eq(andy.shutout, false)
	expect.eq(andy.strikeouts, 3); expect.eq(brad.throwoff, false); expect.eq(brad.earlyKings, 0)
	expect.eq(def.over({ m = { game = g } }).how, "after nine innings"); expect.eq(andy.length, 9)
end) end)

-- ---------- batons ----------

test("baseball: three strikes end a half with batons unused, and hits do not erase them", function()
	local g = newGame()
	play(g, "M M B M")
	expect.eq(events(g), "strike half")
	expect.eq(g.variant.events[2].why, "strikes")
	expect.eq(g.attacker, "B"); expect.eq(g.variant.half, "bottom"); expect.eq(g.variant.strikes, 0)
	expect.eq(g.batonsLeft, 6); expect.eq(g.variant.box.A.strikeouts, 1); expect.eq(g.variant.box.A.batons, 4)
end)

test("baseball: a baseline kubb is a run each, and comes in with the next batter", function()
	local g = newGame()
	play(g, "B2")
	expect.eq(g.variant.box.A.runs, 2); expect.eq(events(g), "run"); expect.eq(g.variant.events[1].count, 2)
	play(g, "M M M")
	expect.eq(#g.firstQueue, 2); expect.eq(g:need().kind, "toss")
end)

test("baseball: a base down with a field kubb standing goes back: a strike alone, none with a field hit", function()
	local g = newGame()
	play(g, "B2 M M M")
	inkast(g)
	throw(g, "P")
	expect.eq(events(g), "returned strike"); expect.eq(g.variant.events[2].why, "base")
	expect.eq(g.variant.events[1].why, "field")
	expect.eq(#g:baseKubbs("A"), 5); expect.eq(g.variant.strikes, 1)
	local f = g:fieldKubbs("A")
	g:throwBaton { toppled = { f[1].id, "a3" } }
	expect.eq(events(g), "returned field"); expect.eq(g.variant.strikes, 1)
	expect.eq(g.variant.box.B.runs, 0); expect.eq(#g:baseKubbs("A"), 5); expect.eq(#g:fieldKubbs("A"), 1)
end)

test("baseball: a helicopter puts everything back and is a strike", function()
	local g = newGame()
	inkast(g)
	g:throwBaton { illegal = true, toppled = { "b1" }, moved = { b2 = { x = 0.5, y = 7.5 } } }
	expect.eq(g.variant.events[1].why, "illegal"); expect.eq(g.variant.strikes, 1)
	expect.eq(#g:baseKubbs("B"), 5); expect.eq(g.kubbs.b2.pose.x, -1)
end)

test("baseball: an early king in the top gives home a run and a king in its own cell, and ends the half", function()
	local g = newGame()
	play(g, "B2 M")
	g:throwBaton { toppled = { "b3" }, kingToppled = true }
	expect.eq(events(g), "early half"); expect.eq(g.variant.events[2].why, "early")
	expect.eq(g.variant.events[1].side, "A"); expect.eq(g.variant.events[1].to, "B")
	local v = g.variant
	expect.eq(v.box.A.runs, 2, "the throw counts for nothing"); expect.eq(v.box.A.early, 1); expect.eq(v.box.A.batons, 3)
	expect.eq(v.box.A.strikeouts, 0); expect.eq(v.innings.A[1], 2)
	expect.eq(v.box.B.runs, 1); expect.eq(v.box.B.kings, 1); expect.eq(v.halfRuns, 1)
	expect.eq(g.attacker, "B"); expect.eq(v.half, "bottom"); expect.eq(v.strikes, 0)
	expect.eq(#g:baseKubbs("A"), 5); expect.eq(#g:baseKubbs("B"), 5, "the pitch set up fresh"); expect.eq(#g.hand.B, 0)
	expect.eq(g:need().kind, "baton", "nothing to throw in")
	expect.eq(view(g).line.B.innings[1], 1); expect.eq(shape(g), nil)
	play(g, "B M M M")
	expect.eq(v.innings.B[1], 2, "the gift and the run in one cell"); expect.eq(v.box.B.runs, 2)
	expect.eq(shape(g), nil)
end)

test("baseball: an early king in the bottom puts the run in away's cell for that inning", function()
	local g = newGame()
	play(g, "B M M M")
	play(g, "M")
	throw(g, "E")
	expect.eq(events(g), "early half")
	expect.eq(g.variant.innings.A[1], 2); expect.eq(g.variant.innings.B[1], 0)
	expect.eq(g.variant.box.A.runs, 2); expect.eq(g.variant.box.A.kings, 1); expect.eq(g.variant.box.B.early, 1)
	expect.eq(g.variant.inning, 2); expect.eq(g.attacker, "A"); expect.eq(shape(g), nil)
end)

test("baseball: everything left and then the king, on the rebound, counts", function()
	local g = newGame()
	play(g, "B3")
	throw(g, "R")
	expect.eq(events(g), "run king"); expect.eq(g.variant.events[2].rebound, true)
	expect.eq(g.variant.box.A.runs, 6); expect.eq(g.variant.box.A.kings, 1); expect.eq(g.variant.box.A.hits, 2)
	expect.eq(g.variant.strikes, 0); expect.eq(#g:baseKubbs("B"), 5, "set up again"); expect.eq(g.batonsLeft, 4)
	-- with field kubbs out too: the baton struck a field kubb first
	local h = newGame()
	play(h, "B2 M M M")
	inkast(h)
	throw(h, "R")
	expect.eq(events(h), "field run king"); expect.eq(h.variant.box.B.runs, 6)
end)

test("baseball: a king struck before the last kubb, or with a kubb standing, is early", function()
	local g = newGame()
	play(g, "B3")
	g:throwBaton { toppled = { "b4", "b5" }, kingToppled = true, touchT = { b4 = 0.1, b5 = 0.4, king = 0.3 } }
	expect.eq(events(g), "early half"); expect.eq(g.variant.box.A.runs, 3); expect.eq(g.variant.box.B.kings, 1)
	local h = newGame()
	play(h, "B3")
	h:throwBaton { toppled = { "b4" }, kingToppled = true, touchT = { b4 = 0.1, king = 0.3 } }
	expect.eq(events(h), "early half")
	local k = newGame()
	play(k, "B3")
	k:throwBaton { toppled = { "b4", "b5" }, kingToppled = true }
	expect.eq(events(k), "early half", "no times: not proved")
	-- struck at the very moment the last kubb was: not after it
	local e = newGame()
	play(e, "B3")
	e:throwBaton { toppled = { "b4", "b5" }, kingToppled = true, touchT = { b4 = 0.1, b5 = 0.4, king = 0.4 } }
	expect.eq(events(e), "early half", "the same moment is not after")
end)

test("baseball: the last field kubb and a base count only when the baton struck the field kubb first", function()
	local g = newGame()
	play(g, "B2 M M M")
	inkast(g)
	local f = g:fieldKubbs("A")
	throw(g, "F" .. (#f - 1))
	throw(g, "BF")
	expect.eq(events(g), "returned field"); expect.eq(g.variant.strikes, 0); expect.eq(g.variant.events[1].why, "order")
	expect.eq(#g:fieldKubbs("A"), 0); expect.eq(#g:baseKubbs("A"), 5); expect.eq(g.variant.box.B.runs, 0)
	expect.eq(shape(g), nil)
	local h = newGame()
	play(h, "B2 M M M")
	inkast(h)
	throw(h, "F" .. (#h:fieldKubbs("A") - 1))
	throw(h, "FB")
	expect.eq(events(h), "field run"); expect.eq(h.variant.box.B.runs, 1)
	-- the baton struck only the field kubb; that kubb took the base: it counts
	local k = newGame()
	play(k, "B M M M")
	inkast(k)
	local fk = k:fieldKubbs("A")[1].id
	k:throwBaton { toppled = { fk, "a2" }, batonT = { [fk] = 0.2 } }
	expect.eq(events(k), "field run")
	-- the field kubb and the base struck at the same moment: the base counts
	local e = newGame()
	play(e, "B M M M")
	inkast(e)
	local fe = e:fieldKubbs("A")[1].id
	e:throwBaton { toppled = { fe, "a2" }, batonT = { [fe] = 0.2, a2 = 0.2 } }
	expect.eq(events(e), "field run", "the same moment")
	-- and no times at all: not proved, stood up again
	local n = newGame()
	play(n, "B M M M")
	inkast(n)
	n:throwBaton { toppled = { n:fieldKubbs("A")[1].id, "a2" } }
	expect.eq(events(n), "returned field")
end)

test("baseball: a king scores one, sets the pitch up again and keeps the strikes and the batons", function()
	local g = newGame()
	play(g, "M B5 M")
	expect.truthy(g:need().kingShot)
	throw(g, "K")
	expect.eq(events(g), "king"); expect.eq(g.variant.box.A.runs, 6); expect.eq(g.variant.box.A.kings, 1)
	expect.eq(g.variant.strikes, 2); expect.eq(g.batonsLeft, 2)
	expect.eq(#g:baseKubbs("A"), 5); expect.eq(#g:baseKubbs("B"), 5); expect.eq(#g.hand.B, 0)
	throw(g, "B2")
	throw(g, "M")
	expect.eq(g.variant.events[2].why, "strikes")
	expect.eq(#g.firstQueue, 2, "only the kubbs down since the king")
end)

test("baseball: a king on the sixth baton ends the half with nothing to throw in", function()
	local g = newGame()
	play(g, "B B B B B K")
	expect.eq(events(g), "king half"); expect.eq(g.variant.innings.A[1], 6)
	expect.eq(g:need().kind, "baton"); expect.eq(#g:baseKubbs("A"), 5)
end)

test("baseball: no advantage line, and a base moved but not toppled stays moved", function()
	local g = newGame()
	inkast(g)
	g:throwBaton { moved = { b3 = { x = 0.1, y = 7.9, angle = 0.2 } } }
	expect.near(g.kubbs.b3.pose.x, 0.1); expect.eq(g:need().advantageY, nil); expect.eq(g:need().throwY, 0)
end)

-- ---------- the inkast ----------

test("baseball: a kubb that knocks the king over is out, thrown again, and then a penalty kubb", function()
	local g = newGame()
	play(g, "B M M M")
	local id = g.current
	local hit = { kingToppled = true, rest = { x = 0, y = 4, standing = false, angle = 0 }, moved = { king = { x = 1, y = 5 } } }
	g:toss(hit)
	expect.eq(g:need().rethrow, true); expect.eq(g:need().kubb, id); expect.eq(g.king.pose.x, 0)
	expect.truthy(g.king.pose.standing)
	g:toss(hit)
	expect.eq(g:need().kind, "punish"); expect.eq(g.variant.strikes, 0)
	g:autoPunishment()
	expect.eq(g:need().kind, "baton"); expect.eq(#g:fieldKubbs("A"), 1)
	ten(g)
end)

-- ---------- the crowded baseline ----------

test("baseball: the defender places a kubb left standing anywhere legal on its baseline, and it scores", function()
	local g = newGame()
	play(g, "B2 M M M")            -- b1, b2 come in to A's half
	inkast(g)
	g.kubbs.a2.pose.y = 1          -- a2 has been pushed off its place: that place is free
	for _, c in ipairs { "M", "M", "M" } do throw(g, c) end
	expect.eq(events(g), "strike half"); expect.eq(g.variant.box.B.left, 2)
	local n = g:need()
	expect.eq(n.kind, "variant"); expect.eq(n.side, "A", "whose half it was, and who throws next")
	expect.eq(g.attacker, "A"); expect.eq(g.variant.half, "top"); expect.eq(g.variant.inning, 2)
	expect.eq(shape(g), nil)
	local p = view(g).place
	expect.eq(p.kubb, "b1"); expect.eq(p.left, 2); expect.near(p.at.x, -1, 1e-9, "offered the free place nearest to it")
	expect.eq(p.at.y, 0); expect.truthy(#p.free > 1)
	-- refused, the game is as it was
	expect.eq(g:placeKubb("B", 0.5), false, "not the other side's")
	expect.eq(g:placeKubb("A", 0), false, "on a3")
	expect.eq(g:placeKubb("A", 0.08), false, "touching a3")
	expect.eq(g:placeKubb("A", 2.4), false, "by the stake")
	expect.eq(g:placeKubb("A", 0.5, "b2"), false, "not that kubb yet")
	expect.eq(#g.variant.place, 2)
	-- beside a3 with room to spare, though a place is free
	expect.truthy(g:placeKubb("A", 0.1))
	expect.eq(events(g), "joined"); expect.eq(g.variant.events[1].kubbs[1], "b1")
	expect.eq(g:placeKubb("A", 0.1), false, "b1 stands there now")
	expect.eq(g:need().kind, "variant"); expect.eq(shape(g), nil)
	expect.truthy(g:placeKubb("A", g:autoPlace()))
	expect.eq(g.variant.phase, "play"); expect.eq(g.variant.wait, nil); expect.eq(g.variant.place, nil)
	expect.eq(g.kubbs.b1.kind, "base"); expect.eq(g.kubbs.b1.half, "A"); expect.near(g.kubbs.b1.pose.x, 0.1)
	expect.near(g.kubbs.b1.pose.y, 0); expect.near(g.kubbs.b2.pose.x, -1)
	expect.eq(#g:baseKubbs("A"), 7)
	expect.eq(g.phase, "batons", "nothing to throw in")
	throw(g, "M"); throw(g, "M"); throw(g, "M")
	g:throwBaton { toppled = { "b1" } }
	expect.eq(g.variant.box.B.runs, 1, "a converted base is a run")
	expect.eq(#g.hand.A, 1)
end)

test("baseball: a side may resign while it places, and nothing is left to place", function()
	local g = newGame()
	play(g, "B2 M M M"); play(g, "M M M")
	expect.eq(g.variant.phase, "place")
	g:resign()
	expect.eq(g.phase, "over"); expect.eq(g.winner, "B"); expect.eq(g.variant.place, nil); expect.eq(shape(g), nil)
end)

test("baseball: all ten kubbs fit on one baseline and never touch", function()
	for _, spots in ipairs { { 0, 0, 0, 0, 0 }, { -2.4, -2.3, -2.2, -2.1, -2 }, { -2, -1, 0, 1, 2 }, { 2.4, 2.4, 2.4, 2.4, 2.4 } } do
		local g = newGame()
		for i, x in ipairs(spots) do
			local k = g.kubbs["a" .. i]
			k.kind, k.half, k.pose = "field", "B", { x = x, y = 5 + i * 0.4, standing = true, angle = 0 }
		end
		throw(g, "M"); throw(g, "M"); throw(g, "M")
		place(g)
		local b = g:baseKubbs("B")
		expect.eq(#b, 10)
		for i = 1, 10 do for j = i + 1, 10 do
			expect.truthy(math.abs(b[i].pose.x - b[j].pose.x) > 0.24, "clear of each other")
		end end
		for _, k in ipairs(b) do expect.truthy(math.abs(k.pose.x) < pitch.halfWidth - 0.2, "clear of the stakes") end
		expect.eq(shape(g), nil)
	end
end)

test("baseball: a penalty kubb touches no other, and one on the baseline is named to be hit first", function()
	local g = newGame()
	play(g, "B M M M")             -- b1 comes in to A's half
	local out = { rest = { x = 4, y = 2, standing = false, angle = 0 }, moved = {} }
	g:toss(out); g:toss(out)
	expect.eq(g:need().kind, "punish"); expect.eq(g:need().side, "A")
	local function at(x) return { x = x, y = 0, standing = true, angle = 0 } end
	expect.eq((g:placePunishment(at(1.08))), false, "touching a4")
	expect.truthy(g:placePunishment(at(1.1)))
	local v = view(g)
	expect.eq(#v.first, 1); expect.eq(v.first[1].id, "b1")
	throw(g, "F1")
	expect.eq(g.variant.box.B.runs, 0, "no run for it"); expect.eq(#view(g).first, 0)
end)

-- ---------- the last inning and the finish ----------

-- To the top of the last inning with these runs: away's all in the first, home's too.
local function toLast(away, home)
	local g = newGame()
	local function half(n)
		inkast(g)
		while n > 0 do
			local d = g.defender
			local f, b = #g:fieldKubbs(d), #g:baseKubbs(d)
			if f > 0 then throw(g, "F" .. f)
			elseif b == 0 then throw(g, "K") n = n - 1
			else local k = math.min(b, n) throw(g, "B" .. k) n = n - k end
		end
		local turn = g.turn
		while g.turn == turn do throw(g, "M") end
	end
	half(away) half(home)
	while g.variant.inning < N do half(0) end
	expect.eq(g.variant.inning, N); expect.eq(view(g).last, true); expect.eq(view(g).innings, N)
	expect.eq(g.variant.box.A.runs, away); expect.eq(g.variant.box.B.runs, home)
	inkast(g)
	return g
end

local function clearFields(g)
	local n = #g:fieldKubbs(g.defender)
	if n > 0 then throw(g, "F" .. n) end
end

lengths("baseball: the view says which is the last", function()
	local g = newGame()
	inkast(g)
	local v = view(g)
	expect.eq(v.innings, N); expect.eq(v.last, false); expect.eq(v.line.A.innings[1], 0, "the half being played")
	expect.eq(baseball.view(g, false).line.B.innings[N], false); expect.eq(baseball.view(g, false).line.B.innings[N + 1], nil)
end)

lengths("baseball: the last inning hands six batons back until three strikes", function()
	local g = toLast(0, 0)
	expect.truthy(view(g).unlimited)
	throw(g, "M"); throw(g, "M")
	clearFields(g)
	while g.batonsLeft > 1 do throw(g, #g:baseKubbs("B") > 0 and "B" or "K") end
	throw(g, #g:baseKubbs("B") > 0 and "B" or "K")
	expect.truthy(events(g):find("refill"), events(g)); expect.eq(g.batonsLeft, 6); expect.eq(g.variant.strikes, 2)
	expect.eq(g:need().n, 1); expect.eq(g.attacker, "A")
	throw(g, "M")
	expect.eq(g.attacker, "B"); expect.eq(g.variant.half, "bottom")
	-- a third strike on the sixth baton: no batons back
	local h = toLast(0, 0)
	throw(h, "M"); throw(h, "M"); clearFields(h)
	while h.batonsLeft > 1 do throw(h, #h:baseKubbs("B") > 0 and "B" or "K") end
	throw(h, "M")
	expect.eq(events(h):sub(1, 11), "strike half")
end)

lengths("baseball: two kings in one last inning keep both", function()
	local g = toLast(0, 0)
	clearFields(g)
	for _ = 1, 2 do throw(g, "B" .. #g:baseKubbs("B")) throw(g, "K") end
	expect.eq(g.variant.box.A.kings, 2); expect.truthy(g.variant.box.A.runs >= 7)
	expect.eq(#g.variant.innings.A, N - 1)
end)

lengths("baseball: home ahead after the top does not bat; its last inning stays blank", function()
	local g = toLast(1, 2)
	throw(g, "M"); throw(g, "M"); throw(g, "M")
	expect.eq(g.winner, "B"); expect.eq(g.how, "innings"); expect.eq(#g.variant.innings.B, N - 1)
	expect.eq(view(g).line.B.innings[N], nil)
	local over = def.over({ m = { game = g } })
	expect.eq(over.title, "Andy wins, 2 to 1"); expect.eq(over.how, "after " .. WORD[N] .. " innings")
end)

lengths("baseball: an early king that puts home ahead in the top of the last ends the game", function()
	local g = toLast(2, 2)
	throw(g, "M"); throw(g, "E")
	expect.eq(g.phase, "over"); expect.eq(g.winner, "B"); expect.eq(g.how, "innings")
	expect.eq(events(g), "early half final")
	expect.eq(g.variant.innings.B[N], 1, "home's cell has the run though it did not bat")
	expect.eq(g.variant.box.B.runs, 3); expect.eq(g.variant.box.B.kings, 1); expect.eq(shape(g), nil)
	expect.eq(view(g).line.B.innings[N], 1)
	-- tied by it instead: home bats
	local h = toLast(3, 2)
	throw(h, "E")
	expect.eq(h.phase, "batons"); expect.eq(h.variant.half, "bottom"); expect.eq(h.variant.halfRuns, 1)
	expect.eq(view(h).line.B.innings[N], 1); expect.eq(shape(h), nil)
end)

lengths("baseball: an early king in the bottom of the last gives away the run and the game", function()
	local g = toLast(2, 2)
	throw(g, "M"); throw(g, "M"); throw(g, "M")
	inkast(g)
	throw(g, "E")
	expect.eq(g.phase, "over"); expect.eq(g.winner, "A"); expect.eq(g.how, "innings")
	expect.eq(g.variant.innings.A[N], 1); expect.eq(g.variant.box.A.runs, 3); expect.eq(shape(g), nil)
end)

lengths("baseball: tied after the last inning, more kings wins", function()
	local g = toLast(5, 6)            -- away five bases, home five and a king
	expect.eq(g.variant.box.A.kings, 0); expect.eq(g.variant.box.B.kings, 1)
	clearFields(g)
	throw(g, "B"); throw(g, "M"); throw(g, "M"); throw(g, "M")
	expect.eq(g.variant.half, "bottom")
	inkast(g)
	for _ = 1, 3 do throw(g, "M") end
	expect.eq(g.phase, "over"); expect.eq(g.winner, "B"); expect.eq(g.how, "kings")
	expect.eq(g.variant.box.A.runs, 6); expect.eq(g.variant.box.B.runs, 6)
	local over = def.over({ m = { game = g } })
	expect.eq(over.title, "Andy wins on kings, 1 to 0"); expect.eq(over.how, "more kings")
	expect.eq(def.facts({ m = { game = g } }, "B").onKings, true); expect.eq(shape(g), nil)
end)

lengths("baseball: a walk-off counts the whole throw and stops there", function()
	local g = toLast(2, 2)
	throw(g, "M"); throw(g, "M"); throw(g, "M")
	expect.eq(g.variant.half, "bottom", "tied: home bats")
	inkast(g); clearFields(g)
	throw(g, "B2")
	expect.eq(g.phase, "over"); expect.eq(g.how, "walkoff"); expect.eq(g.winner, "B")
	expect.eq(def.facts({ m = { game = g } }, "B").walkoff, true); expect.eq(def.facts({ m = { game = g } }, "A").walkoff, false)
	expect.eq(g.variant.box.B.runs, 4); expect.eq(events(g), "run half final"); expect.eq(g.variant.innings.B[N], 2)
	expect.eq(shape(g), nil)
end)

lengths("baseball: away ahead after the last inning wins when home strikes out", function()
	local g = toLast(3, 2)
	for _ = 1, 2 do inkast(g) throw(g, "M") throw(g, "M") throw(g, "M") end
	expect.eq(g.winner, "A"); expect.eq(g.how, "innings")
end)

-- ---------- the throw-off ----------

local function toThrowoff()
	local g = toLast(6, 6)        -- a king each: level on kings too
	for _ = 1, 2 do inkast(g) throw(g, "M") throw(g, "M") throw(g, "M") end
	expect.eq(g.variant.phase, "throwoff"); expect.eq(g.phase, "batons")
	return g
end

lengths("baseball: a tie goes to one baton each, away first, home always replying, round after round", function()
	local g = toThrowoff()
	expect.eq(g.attacker, "A"); expect.eq(g:need().of, 1); expect.eq(#g:baseKubbs("B"), 5)
	throw(g, "B")
	expect.eq(g.phase, "batons", "the first throw never ends it"); expect.eq(g.attacker, "B")
	expect.eq(#g:baseKubbs("A"), 5); expect.eq(view(g).throwoff.A, "hit")
	throw(g, "B2")
	expect.eq(g.variant.throwoff.round, 2); expect.eq(g.variant.throwoff.A, nil); expect.eq(g.attacker, "A")
	throw(g, "M"); throw(g, "E")
	expect.eq(g.variant.throwoff.round, 3, "a king down is a miss")
	throw(g, "H"); throw(g, "B")
	expect.eq(g.winner, "B"); expect.eq(g.how, "throwoff"); expect.eq(events(g), "throwoff final")
	expect.eq(def.over({ m = { game = g } }).lines[1], "Tied 6 to 6, kings level, after " .. WORD[N] .. " innings; round 3")
	expect.eq(g.variant.box.A.runs, 6); expect.eq(g.variant.box.B.runs, 6)
	expect.eq(shape(g), nil)
	local h = toThrowoff()
	throw(h, "B"); throw(h, "M")
	expect.eq(h.winner, "A")
end)

-- ---------- choosing a bat, resigning ----------

test("baseball: the throw to go's winner chooses first or last", function()
	for _, side in ipairs { "A", "B" } do
		for bat, away in pairs { first = side, last = pitch.other(side) } do
			local g = newGame(side)
			local s = { m = { game = g } }
			def.firstDecided(s, side)
			expect.eq(g:need().kind, "variant"); expect.eq(g:need().side, side); expect.eq(view(g).chooser, side)
			expect.eq(shape(g), nil)
			expect.truthy(not pcall(g.throwBaton, g, {}), "no baton before the choice")
			expect.eq((def.act(s, { act = "choose", side = pitch.other(side), bat = bat })), false)
			expect.eq((def.act(s, { act = "choose", bat = "middle" })), false)
			expect.eq((def.act(s, { act = "choose", bat = bat })), true)
			expect.eq(g.attacker, away); expect.eq(g.variant.away, away); expect.eq(g.turn, 1)
			expect.eq((def.act(s, { act = "choose", bat = bat })), false, "once")
			expect.eq(shape(g), nil)
		end
	end
	local g = newGame()
	g:lagWon("B")
	expect.eq(def.cpu({ m = { game = g } }).bat, "last")
	g:resign("B")
	expect.eq(g.winner, "A"); expect.eq(g.how, "resigned"); expect.eq(shape(g), nil)
end)

test("baseball: resigning mid-half keeps the runs so far on the board", function()
	local g = newGame()
	play(g, "B2")
	expect.eq(view(g).line.A.innings[1], 2)
	g:resign("A")
	expect.eq(view(g).line.A.innings[1], 2); expect.eq(g.winner, "B"); expect.eq(events(g), "final")
	expect.eq(shape(g), nil)
end)

-- ---------- saved and restored ----------

test("baseball: saved and restored after every action, any game plays on to the same end", function()
	local codes = {}
	local function game(seed, through)
		local r = seed
		local function rnd(n) r = (r * 16807) % 2147483647 return r % n end
		local g = newGame()
		g:lagWon("A")
		local seen, n = {}, 0
		if through then g = through(g, seen) end
		g:chooseBat("A", "last")
		while g.phase ~= "over" do
			if through then g = through(g, seen) end
			n = n + 1
			assert(n < 3000, "runaway")
			if g.variant.phase == "place" then
				local free = g:placeFree()
				local span = free[1 + rnd(#free)]
				expect.truthy(g:placeKubb(g.attacker, rnd(3) == 0 and g:autoPlace() or span[1 + rnd(2)]))
			elseif g.phase == "toss" or g.phase == "rethrow" then
				local d = g.defender
				local y = d == "B" and 4.6 + rnd(30) / 10 or 0.4 + rnd(30) / 10
				g:toss { kingToppled = rnd(25) == 0, rest = { x = rnd(56) / 10 - 2.8, y = y, standing = false, angle = rnd(31) / 10 }, moved = {} }
			elseif g.phase == "raise" then g:raise()
			elseif g.phase == "punish" then g:autoPunishment()
			else
				local d, roll = g.defender, rnd(10)
				local f, b = g:fieldKubbs(d), g:baseKubbs(d)
				if roll == 0 then throw(g, "H") elseif roll == 1 then throw(g, "E") elseif roll < 5 then throw(g, "M")
				elseif #f > 0 then throw(g, "F" .. math.min(#f, 1 + rnd(4)))
				elseif #b > 0 then throw(g, "B" .. math.min(#b, 1 + rnd(2)))
				else throw(g, "K") end
			end
		end
		return g, seen
	end
	local function through(g, seen)
		local m = { game = g, start = {}, mode = "x", turn = g.turn, tossed = 0 }
		expect.eq(shape(g), nil)
		local back, why = save.unpack(save.plain(save.plain(save.pack(m))))
		expect.truthy(back, why)
		seen[g.variant.phase .. "/" .. g.phase] = true
		return back.game
	end
	local all, hows = {}, {}
	-- (90 seeds: since kings break a tie, seed 70's is the one throw-off in the first 150)
	for seed = 1, 90 do
		local a = game(seed)
		local b, seen = game(seed, through)
		expect.eq(a.winner, b.winner); expect.eq(a.how, b.how)
		for _, side in ipairs { "A", "B" } do
			expect.eq(table.concat(a.variant.innings[side], " "), table.concat(b.variant.innings[side], " "))
		end
		hows[a.how] = true
		for k in pairs(seen) do all[k] = true end
	end
	for _, k in ipairs { "choose/batons", "play/toss", "play/rethrow", "play/raise", "play/punish", "play/batons", "throwoff/batons" } do
		expect.truthy(all[k], "saved in " .. k)
	end
	for _, k in ipairs { "innings", "walkoff", "throwoff" } do expect.truthy(hows[k], "a game ended by " .. k) end
end)

test("baseball: a game that does not add up is not one of ours", function()
	local function bad(what, fn)
		local g = newGame()
		play(g, "B M M M")
		expect.eq(shape(g), nil)
		fn(g.variant, g)
		expect.truthy(shape(g), what)
	end
	bad("phase", function(v) v.phase = "lag" end)
	bad("away", function(v) v.away = "B" end)
	bad("runs", function(v) v.box.A.runs = 9 end)
	bad("line", function(v) v.innings.A[2] = 0 end)
	bad("strikes", function(v) v.strikes = 3 end)
	bad("inning", function(v) v.inning = 4 end)
	bad("chooser", function(v) v.wait = "A" end)
	bad("throwoff", function(v) v.throwoff = { round = 0 } end)
end)
