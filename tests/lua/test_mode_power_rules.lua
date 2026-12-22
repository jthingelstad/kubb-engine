-- Power Kubb's rules (modes/power): what is earned, and each move, on the rules engine alone.
-- The physics of the moves is tests/lua/test_special.lua's; whole games through the session
-- are tests/lua/session/test_mode_power.lua's.
import "core/match"
import "modes/power/mode"

local power, pitch = tw.power, tw.pitch

local function game(o)
	local def = tw.modes.get("power")
	return tw.rules.new { first = "A", opening = o and o.opening or "2-4-6", def = def }
end
local function give(g, side, n)
	local v = g.variant
	local t = v.totals[side]
	t.earned, t.peak = t.earned + n - v.power[side], math.max(t.peak, n)
	v.power[side] = n
end
local function buy(g, move, more)
	local a = more or {}
	a.act, a.move = "buy", move
	return power.buy(g, a)
end
local function miss(g, n) for _ = 1, n or 1 do g:throwBaton({}) end end
local function kinds(g, kind)
	local out = {}
	for _, e in ipairs(g.variant.events) do if e.kind == kind then out[#out + 1] = e end end
	return out
end
-- Throw every kubb in, standing in a row 1 m past the centre line of the other half.
local function inkast(g)
	local i = 0
	while g.phase == "toss" or g.phase == "rethrow" do
		local y = g.defender == "B" and 6 or 2
		g:toss { rest = { x = -1.5 + 0.4 * i, y = y, standing = true, angle = 0 } }
		i = i + 1
	end
	while g.phase == "raise" do g:raise() end
end

test("power: both sides start with none, and a baton pays its thrower", function()
	local g = game()
	expect.eq(g.variant.power.A, 0)
	expect.eq(g.variant.power.B, 0)
	miss(g)
	expect.eq(g.variant.power.A, 10)
	expect.eq(g.variant.earned, 10)
	expect.eq(#g.variant.events, 1)
	expect.eq(g.variant.events[1].why, "baton")
	expect.eq(tw.modes.get("power").shape(g), nil)
end)

test("power: baseline kubbs pay 50 and 20 for the second, and 20 each to who lost them", function()
	local g = game()
	g:throwBaton { toppled = { "b2", "b3" } }
	local v = g.variant
	expect.eq(v.power.A, 10 + 50 + 50 + 20)
	expect.eq(v.power.B, 40)
	local e = kinds(g, "earn")
	expect.eq(e[1].why, "baton")
	expect.eq(e[2].why, "base")
	expect.eq(e[2].kubb, "b2")
	expect.eq(e[5].why, "extra")
	expect.eq(e[5].kubb, "b3")
	expect.eq(v.earned, 130)
end)

test("power: field kubbs pay 20, and a baseline kubb that fell early nothing", function()
	local g = game()
	g:throwBaton { toppled = { "b1", "b2" } }
	miss(g)
	expect.eq(g.attacker, "B")
	expect.eq(g.variant.last.side, "A")
	expect.eq(g.variant.last.earned, 140)
	expect.eq(g.variant.earned, 0)
	inkast(g)
	expect.eq(g.phase, "batons")
	local before = g.variant.power.B
	local field = g:fieldKubbs("A")
	expect.eq(#field, 2)
	g:throwBaton { toppled = { field[1].id, "a1" } }
	expect.eq(g.variant.power.B - before, 30)
	expect.eq(g.kubbs.a1.where, "pitch")
end)

test("power: a turn's last baton counts to the turn that threw it", function()
	local g = game()
	miss(g)
	g:throwBaton { toppled = { "b4" } }
	expect.eq(g.turn, 2)
	expect.eq(g.variant.last.earned, 70)
	expect.eq(g.variant.earned, 0)
	expect.eq(g.variant.totals.A.earned, 70)
end)

test("power: a side holds at most the cap", function()
	local g = game()
	give(g, "A", 590)
	g:throwBaton { toppled = { "b1" } }
	expect.eq(g.variant.power.A, 600)
	expect.eq(tw.modes.get("power").shape(g), nil)
end)

test("power: one move a throw, and only what can be paid for", function()
	local g = game()
	local ok, why = buy(g, "bonus")
	expect.eq(ok, false)
	expect.eq(why, "power")
	give(g, "A", 600)
	expect.eq(buy(g, "bonus"), true)
	expect.eq(g.variant.power.A, 480)
	ok, why = buy(g, "lowg")
	expect.eq(ok, false)
	expect.eq(why, "armed")
	miss(g)
	expect.eq(buy(g, "lowg"), true)
	expect.eq(g.variant.armed, "lowg")
	miss(g)
	expect.eq(g.variant.armed, nil)
	expect.eq(select(2, buy(g, "nothing")), "none")
end)

test("power: Bonus Baton is one more baton this turn", function()
	local g = game()
	give(g, "A", 200)
	buy(g, "bonus")
	expect.eq(g:need().of, 3)
	miss(g, 2)
	expect.eq(g.attacker, "A")
	miss(g)
	expect.eq(g.attacker, "B")
	expect.eq(g.batonsTotal, 4)
end)

test("power: one Bonus Baton a turn", function()
	local g = game()
	give(g, "A", 600)
	expect.eq(buy(g, "bonus"), true)
	miss(g)
	expect.eq(select(2, buy(g, "bonus")), "used")
	miss(g, 2)
	give(g, "B", 600)
	expect.eq(buy(g, "bonus"), true)
	expect.eq(g:need().of, 5)
end)

test("power: Baton Bandit takes one from their next turn and adds one to yours", function()
	local g = game()
	give(g, "A", 400)
	expect.eq(buy(g, "bandit"), true)
	miss(g)
	give(g, "A", 400)
	expect.eq(select(2, buy(g, "bandit")), "out")
	miss(g)
	expect.eq(g.batonsTotal, 3)
	miss(g, 3)
	expect.eq(g.attacker, "A")
	expect.eq(g.batonsTotal, 7)
	miss(g, 7)
	expect.eq(g.batonsTotal, 6)
	expect.eq(#g.variant.effects, 0)
end)

test("power: a boulder stands for their next turn, clear of the king and in your half", function()
	local g = game()
	give(g, "A", 400)
	expect.eq(select(2, buy(g, "boulder")), "target")
	expect.eq(select(2, buy(g, "boulder", { x = 0, y = 3.2 })), "king")
	expect.eq(select(2, buy(g, "boulder", { x = 0, y = 6 })), "own")
	expect.eq(select(2, buy(g, "boulder", { x = 0, y = 0.3 })), "blocked")
	expect.eq(select(2, buy(g, "boulder", { x = 0 / 0, y = 1 })), "target")
	expect.eq(g.variant.power.A, 400)
	expect.eq(buy(g, "boulder", { x = 0, y = 1 }), true)
	expect.eq(power.boulderBox(g), nil)
	miss(g, 2)
	local box = power.boulderBox(g)
	expect.eq(box.y, 1.0)
	expect.eq(g:context("A").obstacles[1].id, "boulder")
	miss(g, 4)
	expect.eq(power.boulderBox(g), nil)
	expect.eq(#g.variant.effects, 0)
	expect.eq(kinds(g, "ended")[1].move, "boulder")
end)

test("power: a kubb on the boulder stays there as the pieces settle between throws", function()
	local match, b = tw.match, power.byId.boulder
	-- (a pose with a trace of tilt, as a landing leaves it: a dead plumb one is a kubb set down)
	local function settled(ends)
		local m = match.new { variant = "power", names = { A = "One", B = "Two" }, seed = 3 }
		local g = m.game
		match.setup(m)
		g.variant.effects = { { id = 1, move = "boulder", side = "B", x = 1.2, y = 6, starts = g.turn, ends = ends or g.turn } }
		local k = g.kubbs.b3
		local z = 2 * b.hz + tw.body.kinds.kubb.hz
		k.kind, k.half = "field", "B"
		k.pose = { x = 1.2, y = 6, standing = true, angle = 0 }
		m.debris.exact.b3 = { x = 1.2, y = 6, z = z, ex = 1.2, ey = 6, qw = 1, qx = 1e-5, qy = 0, qz = 0, standing = true, seatAnchor = false }
		m.debris.settle = true
		match.setup(m)
		local e = m.debris.exact.b3
		return e and e.z or 0, z
	end
	local z, on = settled()
	expect.near(z, on, 0.005, "the boulder holds it up")
	expect.truthy(settled(-1) < 0.2, "with the boulder gone it comes down")
end)

test("power: a boulder gives way to a kubb that came to its place", function()
	local g = game()
	give(g, "A", 400)
	buy(g, "boulder", { x = 0.5, y = 1 })
	g.kubbs.a3.pose.x, g.kubbs.a3.pose.y = 0.5, 1
	miss(g, 2)
	local box = power.boulderBox(g)
	expect.truthy(math.sqrt((box.x - 0.5) ^ 2 + (box.y - 1) ^ 2) > 0.35, "it moved off the kubb")
end)

test("power: the shield covers one standing kubb of your half, on their turn", function()
	local g = game()
	give(g, "A", 400)
	expect.eq(select(2, buy(g, "shield")), "target")
	expect.eq(select(2, buy(g, "shield", { kubb = "b2" })), "target")
	expect.eq(select(2, buy(g, "shield", { kubb = "king" })), "target")
	expect.eq(buy(g, "shield", { kubb = "a2" }), true)
	expect.eq(power.shielded(g), nil)
	miss(g, 2)
	expect.eq(power.shielded(g), "a2")
	miss(g, 4)
	expect.eq(#g.variant.effects, 0)
end)

test("power: Heal a Kubb stands one of the kubbs to throw in back on your baseline, twice", function()
	local g = game()
	g:throwBaton { toppled = { "b2", "b4" } }
	miss(g)
	expect.eq(g.attacker, "B")
	give(g, "B", 600)
	expect.eq(buy(g, "heal", { kubb = "b4" }), true)
	local k = g.kubbs.b4
	expect.eq(k.where, "pitch")
	expect.eq(k.kind, "base")
	expect.eq(k.half, "B")
	expect.near(k.pose.x, pitch.baseX[4], 1e-9)
	expect.eq(#g.firstQueue, 1)
	expect.eq(g:need().kubb, "b2")
	expect.eq(#g:baseKubbs("B"), 4)
	inkast(g)
	expect.eq(#g:fieldKubbs("A"), 1)
	-- after the kubbs are thrown there is none to heal
	give(g, "B", 600)
	expect.eq(select(2, buy(g, "heal", { kubb = "b2" })), "turn")
	g.variant.totals.B.by.heal = 2
	expect.eq(select(2, buy(g, "heal", { kubb = "b2" })), "used")
end)

test("power: healing the last kubb of a round judges the kubbs already thrown", function()
	local g = game()
	g:throwBaton { toppled = { "b1", "b2" } }
	miss(g)
	expect.eq(g.phase, "toss")
	-- the first lands out of bounds, the second is healed: the first is thrown again
	local out = g.current
	g:toss { rest = { x = -4, y = 2, standing = false, angle = 0 } }
	expect.eq(g.phase, "toss")
	give(g, "B", 600)
	expect.eq(buy(g, "heal", { kubb = g.current }), true)
	expect.eq(g.phase, "rethrow")
	expect.eq(g.current, out)
	expect.eq(g.kubbs[out].where, "out")
	-- out again, and it is a punishment kubb, as in Kubb
	g:toss { rest = { x = -4, y = 2, standing = false, angle = 0 } }
	expect.eq(g.phase, "punish")
	expect.eq(tw.modes.get("power").shape(g), nil)
end)

test("power: a round judged by a heal leaves no kubb in the air", function()
	local match = tw.match
	local m = match.new { variant = "power", names = { A = "One", B = "Two" }, seed = 3 }
	local g = m.game
	g:throwBaton { toppled = { "b1", "b2", "b3" } }
	miss(g)
	match.setup(m)
	-- the first lies out of bounds, the second on it and in; the third is healed
	local under = g.current
	g:toss { rest = { x = 2.8, y = 2, standing = false, angle = 0 } }
	local upper = g.current
	g:toss { rest = { x = 2.4, y = 2, standing = false, angle = 0, onTop = under } }
	m.debris.exact[upper] = { x = 2.4, y = 2, z = 0.105, ex = 2.4, ey = 2, qw = math.sqrt(0.5), qx = math.sqrt(0.5), qy = 0, qz = 0,
		standing = false, seatAnchor = false }
	m.debris.settle = nil
	give(g, "B", 600)
	expect.eq(tw.modes.get("power").act({ m = m }, { act = "buy", move = "heal", kubb = g.current }), true)
	expect.eq(g.kubbs[under].where, "out")
	expect.eq(g.kubbs[upper].where, "pitch")
	expect.eq(g.kubbs[upper].pose.onTop, nil)
	expect.eq(m.debris.exact[upper], nil, "its height is forgotten")
	expect.eq(m.debris.settle, true)
	for _, p in ipairs(match.setup(m).pieces) do
		if p.id == upper then expect.truthy((p.z or 0) < 0.05, "on the ground: " .. tostring(p.z)) end
	end
end)

test("power: healing the last kubb to throw in goes straight on to the batons", function()
	local g = game()
	g:throwBaton { toppled = { "b2" } }
	miss(g)
	give(g, "B", 600)
	expect.eq(buy(g, "heal", { kubb = "b2" }), true)
	expect.eq(g.phase, "batons")
	expect.eq(g:need().kind, "baton")
	expect.eq(g:census().total, 10)
end)

test("power: a king toppled early still loses", function()
	local g = game()
	give(g, "A", 400)
	buy(g, "bomb")
	g:throwBaton { toppled = { "b1", "b2", "king" }, kingToppled = true }
	expect.eq(g.phase, "over")
	expect.eq(g.winner, "B")
	local view = power.view(g)
	expect.eq(view.moves[1].ok, false)
	expect.eq(g.variant.kingBombed, true)
	local over = tw.modes.get("power").over({ m = { game = g } })
	expect.eq(over.title, g.teams.B.name .. " wins")
	expect.eq(over.lines[1], g.teams.A.name .. "'s bomb took the king too soon")
	expect.eq(over.lines[2], "Best move: " .. g.teams.A.name .. "'s Bomb Baton, 2 kubbs")
	expect.eq(view.totals.best.move, "bomb")
	expect.eq(view.totals.best.felled, 2)
	expect.eq(g.variant.totals.A.bomb, 2)
end)

test("power: the view says what may be bought and why not", function()
	local g = game()
	give(g, "A", 130)
	local by = {}
	for _, m in ipairs(power.view(g).moves) do by[m.id] = m end
	expect.eq(by.bonus.ok, true)
	expect.eq(by.bomb.ok, false)
	expect.eq(by.bomb.why, "power")
	expect.eq(by.heal.why, "turn")
	expect.eq(#by.shield.targets, 5)
	expect.eq(by.boulder.aim, "point")
end)

test("power: the view's places are in the frame it names", function()
	local g = game()
	give(g, "A", 600)
	buy(g, "boulder", { x = 0.5, y = 1.5 })
	local a, b = power.view(g, "A"), power.view(g, "B")
	expect.eq(a.frame, "A"); expect.eq(b.frame, "B")
	expect.near(a.effects[1].x, 0.5, 1e-12); expect.near(a.effects[1].y, 1.5, 1e-12)
	expect.near(b.effects[1].x, -0.5, 1e-12); expect.near(b.effects[1].y, 6.5, 1e-12)
	expect.eq(g.variant.effects[1].y, 1.5, "the game is not turned")
	-- where the next boulder may stand, as the rules have it, from either end
	miss(g, 2)
	give(g, "B", 600)
	for _, side in ipairs { "A", "B" } do
		local t
		for _, m in ipairs(power.view(g, side).moves) do if m.id == "boulder" then t = m.targets end end
		expect.truthy(t.x0 < t.x1 and t.y0 < t.y1)
		for i = 0, 20 do
			for j = 0, 40 do
				local x, y = -2.4 + 0.24 * i + 0.003, 0.2 * j + 0.007
				local ok = x >= t.x0 and x <= t.x1 and y >= t.y0 and y <= t.y1
				for _, k in ipairs(t.keep) do if math.sqrt((x - k.x) ^ 2 + (y - k.y) ^ 2) < k.r + t.r then ok = false end end
				local wx, wy = tw.frame.point(side, x, y)
				expect.eq(ok, power.boulderWhy(g, "B", wx, wy) == nil, string.format("%s %.2f %.2f", side, x, y))
			end
		end
	end
end)

test("power: numbers that do not add up are not a game of the mode", function()
	local shape = tw.modes.get("power").shape
	local function broken(fn)
		local g = game()
		give(g, "A", 300)
		buy(g, "boulder", { x = 0, y = 1 })
		expect.eq(shape(g), nil)
		fn(g.variant)
		expect.truthy(shape(g), "refused")
	end
	broken(function(v) v.power.A = 300 end)
	broken(function(v) v.power.B = 700 end)
	broken(function(v) v.effects[1].x = 9 end)
	broken(function(v) v.effects[1].move = "haze" end)
	broken(function(v) v.effects[2] = v.effects[1] end)
	broken(function(v) v.armed = "bomb"; v.bought = false end)
	broken(function(v) v.totals.A.by.heal = 3 end)
	broken(function(v) v.totals.A.by.boulder = 0 end)
	broken(function(v) v.turnBy.bonus = 2 end)
	broken(function(v) v.totals.A.peak = 10 end)
	broken(function(v) v.best = { side = "A", move = "bomb", felled = 0 } end)
end)

test("power: every text it writes is one of its words", function()
	local def = tw.modes.get("power")
	for _, m in ipairs(power.moves) do expect.truthy(def.words[m.id], m.id) end
end)

test("power: the computer buys what the rules allow, at every level", function()
	for _, level in ipairs { "beginner", "club", "pro" } do
		local n, r = 0, tw.autothrow.rng(4)
		local g = game { opening = "six" }
		for _ = 1, 60 do
			if g.phase == "over" then break end
			give(g, g.attacker, 600)
			local a = power.buyer.choose(g, level, r)
			if a then
				n = n + 1
				local ok, why = power.buy(g, a)
				expect.truthy(ok, level .. " " .. tostring(a.move) .. " " .. tostring(why))
			end
			if g.phase == "batons" then
				local f = g:fieldKubbs(g.defender)
				if #f == 0 then f = g:baseKubbs(g.defender) end
				g:throwBaton { toppled = (r.next() < 0.3 and f[1]) and { f[1].id } or {} }
			else inkast(g) end
		end
		expect.truthy(n > 5, level .. " bought " .. n)
	end
end)
