-- The value table (core/value, core/valuedata) and the turn planner and inkast.deep in
-- core/cpu (cpu.tune.plan, cpu.tune.deep), built switched off (docs/notes/computer-player.md
-- "Value" and "The turn planner"). These tests switch them on one level at a time, with the
-- level's error and share of uses set aside (err 0, use 1) so a position has one answer, and
-- put the switches back.
import "core/tw"
import "core/world"
import "core/cpu"

local cpu, autothrow, value = tw.cpu, tw.autothrow, tw.value
local LEVELS = { "kid", "beginner", "club", "pro" }

local function k(id, x, y, role, half, toppled)
	return { id = id, kind = "kubb", role = role or "field", half = half or "B", x = x, y = y, toppled = toppled or false }
end

-- A baton at the far half: the field kubbs given, nb base kubbs on the far baseline, the
-- king in the middle, `left` batons left (this one among them) of six.
local function baton(field, nb, left, extra)
	local pieces, targets = {}, {}
	for _, f in ipairs(field) do pieces[#pieces + 1] = f; targets[#targets + 1] = f.id end
	for i = 1, nb do pieces[#pieces + 1] = k("b" .. i, -2 + (i - 1), 8, "base") end
	pieces[#pieces + 1] = { id = "king", kind = "king", role = "king", x = 0, y = 4, toppled = false }
	if #targets == 0 then for i = 1, nb do targets[i] = "b" .. i end end
	local s = { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", pieces = pieces,
		targets = targets, surface = "grass", n = 7 - left, of = 6 }
	for key, v in pairs(extra or {}) do s[key] = v end
	return s
end

-- Run fn with play `name` (cpu.tune.plan or .deep) on at level lname, judged without error.
local function with(name, lname, fn)
	local p = cpu.tune[name]
	local sv, su, se = p[lname], p.use[lname], p.err[lname]
	p[lname], p.use[lname], p.err[lname] = 1, 1, 0
	local ok, err = pcall(fn)
	p[lname], p.use[lname], p.err[lname] = sv, su, se
	if not ok then error(err, 0) end
end

local function decide(s, lname) return cpu.decide(s, autothrow.rng(1), lname) end

-- ---------- switched off ----------

test("planner and inkast.deep: built switched off at every level", function()
	for _, l in ipairs(LEVELS) do
		expect.eq(cpu.knows("plan", l), false, "plan " .. l)
		expect.eq(cpu.knows("deep", l), false, "deep " .. l)
	end
	for _, id in ipairs { "field.sure", "king.spare", "inkast.deep" } do
		expect.truthy(tw.plays[id] and tw.plays[id].off, id .. " is a play, built switched off")
	end
end)

test("switched off, a decision draws nothing from Choose's stream and names no plan", function()
	local s = baton({ k("A", -1, 4.4), k("B1", 1.2, 6.8), k("B2", 1.2, 6.97) }, 5, 1)
	for _, l in ipairs(LEVELS) do
		local d = decide(s, l)
		expect.eq(d.why.facts.planned, nil, l)
	end
end)

-- ---------- the value table ----------

test("value: a table for beginner, club and pro, from the Gym", function()
	for _, l in ipairs { "beginner", "club", "pro" } do
		local c = value.level(l)
		expect.truthy(c, l)
		expect.truthy(tw.valuedata.levels[l].matches >= 100, l .. " counted from at least 100 matches")
	end
	expect.eq(value.level("nobody"), nil)
end)

test("value: the tables are what a position is worth", function()
	for _, l in ipairs { "beginner", "club", "pro" } do
		local c = value.level(l)
		for adv = 0, 1 do
			expect.eq(value.E(c, adv, 0, 0), 0)
			for n = 1, value.NMAX do
				-- every chance is a chance; more batons never hurt; more kubbs never help
				for k = 0, value.KMAX do
					local w = value.W(c, adv, n, 2, 0, k)
					expect.truthy(w >= -1e-9 and w <= 1 + 1e-9, "W in [0, 1]")
					expect.truthy(value.L(c, adv, n, 2, k) <= n + 1e-9, "L at most n")
					if k > 0 then
						expect.truthy(value.W(c, adv, n, 2, 0, k) >= value.W(c, adv, n, 2, 0, k - 1) - 1e-9, l .. " W grows with batons")
						expect.truthy(value.C(c, adv, n, 2, k) >= value.C(c, adv, n, 2, k - 1) - 1e-9, l .. " C grows with batons")
					end
				end
				if n > 1 then
					expect.truthy(value.E(c, adv, n, 2) > value.E(c, adv, n - 1, 2) - 0.05, l .. " E grows with kubbs " .. n)
					expect.truthy(value.W(c, adv, n, 2, 0, 6) <= value.W(c, adv, n - 1, 2, 0, 6) + 0.02, l .. " W falls with kubbs " .. n)
				end
			end
			-- a base kubb and the king: the field clear, b base kubbs and k batons
			expect.truthy(value.W(c, adv, 0, 0, 0, 1) > 0.2, l .. " the king with one baton (illegal shots are batons spent)")
			expect.truthy(value.W(c, adv, 0, 0, 1, 1) == 0, l .. " a base kubb and the king need two")
			expect.truthy(value.P(c, adv, 0, 0, 0, 1) == 1, l .. " nothing left: the baton is the king's")
		end
		-- the level's own order: pro clears faster than club, club than beginner
	end
	local b, cl, p = value.level("beginner"), value.level("club"), value.level("pro")
	for n = 2, 6 do
		expect.truthy(value.E(p, 0, n, 2) < value.E(cl, 0, n, 2), "pro clears " .. n .. " faster than club")
		expect.truthy(value.E(cl, 0, n, 2) < value.E(b, 0, n, 2), "club clears " .. n .. " faster than beginner")
	end
end)

test("value: features of a setup", function()
	local s = baton({ k("A", -1, 4.4), k("B1", 1.2, 6.8), k("B2", 1.2, 6.97), k("L", 0, 5, "field", "B", true) }, 3, 4)
	local adv, n, g, b, kk = value.features(s)
	expect.eq(adv, 0); expect.eq(n, 3); expect.eq(g, 2, "two of three grouped"); expect.eq(b, 3); expect.eq(kk, 4)
	s.forwardY = 1.2
	expect.eq((value.features(s)), 1, "from an advantage line")
	local _, n2, g2 = value.features(baton({ k("A", -1, 4.4), k("B", 1, 5), k("C", 0, 6) }, 0, 6))
	expect.eq(n2, 3); expect.eq(g2, 0, "none grouped")
end)

test("value: a lookup makes no table", function()
	local c = value.level("pro")
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	local acc = 0
	for i = 1, 20000 do acc = acc + value.W(c, i % 2, i % 11, i % 3, i % 6, i % 7) + value.L(c, 0, i % 11, 1, i % 7) end
	local grew = collectgarbage("count") - before
	collectgarbage("restart")
	expect.truthy(grew < 1, string.format("grew %.2f KB", grew))
	expect.truthy(acc > 0)
end)

-- ---------- the turn planner: positions where it chooses differently ----------

-- A lone kubb near the centre line and a pair one behind the other near the far baseline.
-- Today's choice (field.roles) is the lane with the most kubbs: the pair.
local function nearAndPair(nb, left)
	return baton({ k("A", -1.0, 4.4), k("B1", 1.2, 7.3), k("B2", 1.2, 7.45) }, nb, left)
end

test("king.spare: four batons, no base kubb, club takes the near kubb and keeps the king's baton", function()
	local s = nearAndPair(0, 4)
	local off = decide(s, "club")
	expect.eq(off.intent.on, "B1", "today: the pair's lane")
	with("plan", "club", function()
		local d = decide(s, "club")
		local f = d.why.facts
		expect.eq(d.intent.on, "A", "the planner: the near kubb first")
		expect.eq(d.why.play, "king.spare")
		expect.truthy(f.planned and not f.kept)
		expect.truthy(f.win > f.overWin, string.format("the game this turn: %.3f against %.3f", f.win, f.overWin))
		expect.truthy(f.kingBaton > f.overKing, "a baton left for the king more often")
		expect.truthy(f.hit > f.overHit, "and the surer kubb")
		expect.eq(f.batons, 4); expect.eq(f.fieldN, 3); expect.eq(f.baseN, 0)
		expect.truthy(cpu.text(d.why):match("keeps a baton for the king"), cpu.text(d.why))
		-- the stance and aim are the kubb's own: straight behind it
		expect.near(d.intent.stance.x, -1.0, 0.01)
	end)
end)

test("the group when there are batons for it: five base kubbs to come, club keeps the pair", function()
	-- with five base kubbs behind the field no turn ends the game; what counts is the field
	-- kubbs left standing, and the pair (6 m) takes more of them a baton than the lone kubb
	local s = baton({ k("A", -1.0, 4.4), k("B1", 1.2, 6.0), k("B2", 1.2, 6.15) }, 5, 6)
	with("plan", "club", function()
		local d = decide(s, "club")
		expect.eq(d.intent.on, "B1")
		expect.truthy(d.why.facts.planned and d.why.facts.kept, "weighed, and today's choice kept")
		expect.truthy(d.why.facts.overTake > d.why.facts.take, "the pair takes more than the lone kubb would")
	end)
end)

test("field.sure: the sure kubb before the hoped-for pair, with batons short", function()
	-- two batons and five base kubbs to come: no turn ends the game, so the planner weighs
	-- the field kubbs it leaves standing. The pair by the far baseline is today's lane; club
	-- hits it about one time in two, the lone kubb by the centre line nine in ten
	local s = nearAndPair(5, 2)
	s.pieces[2].y, s.pieces[3].y = 7.5, 7.65
	local off = decide(s, "club")
	expect.eq(off.intent.on, "B1", "today: the pair")
	with("plan", "club", function()
		local d = decide(s, "club")
		local f = d.why.facts
		expect.eq(d.intent.on, "A")
		expect.eq(d.why.play, "field.sure")
		expect.truthy(f.hit > f.overHit + 0.2, "surer")
		expect.truthy(f.planLane < f.overLane, "a lane of fewer kubbs")
		expect.truthy(f.worth > f.overWorth, "and what it leaves is worth more")
		expect.truthy(cpu.text(d.why):match("Took the sure kubb: 2 batons left"), cpu.text(d.why))
	end)
end)

test("the planner leaves alone what it does not reach: the king shot, the base kubbs, kid and beginner", function()
	-- the king shot (8 m, from the baseline)
	local ks = baton({}, 0, 3, { kingShot = true, targets = { "king" } })
	-- the 8 m opening: base kubbs only
	local open = baton({}, 5, 2)
	local field = nearAndPair(0, 4)
	local before = {}
	for _, l in ipairs { "club", "pro" } do
		before[l] = { decide(ks, l), decide(open, l) }
	end
	for _, l in ipairs { "club", "pro" } do
		with("plan", l, function()
			local a, b = decide(ks, l), decide(open, l)
			for i, d in ipairs { a, b } do
				local o = before[l][i]
				expect.eq(d.intent.on, o.intent.on, l)
				expect.near(d.intent.stance.x, o.intent.stance.x, 1e-12, l)
				expect.near(d.intent.tx, o.intent.tx, 1e-12, l)
				expect.eq(d.why.play, o.why.play, l)
				expect.eq(d.why.facts.planned, nil, l .. ": not weighed")
			end
		end)
	end
	-- kid and beginner have no use for it (cpu.tune.plan.use names neither) and no table
	-- error: switched on by hand, beginner plans from its own table
	expect.eq(cpu.tune.plan.use.beginner, nil)
	expect.eq(cpu.tune.plan.use.kid, nil)
	expect.eq(value.level("kid"), nil, "no Kid table: the Kid computer could not plan")
	local p = cpu.tune.plan
	p.kid = 1
	local d = decide(field, "kid")
	p.kid = 0
	expect.eq(d.why.facts.planned, nil, "no table, no plan")
end)

test("judgment: club uses the planner on a share of its batons and reads with error, from Choose's own stream", function()
	local s = nearAndPair(0, 4)
	local p = cpu.tune.plan
	p.club = 1
	local planned, moved = 0, 0
	local r = autothrow.rng(7)
	local before = r.next()
	r = autothrow.rng(7)
	for seed = 1, 400 do
		local d = cpu.decide(s, autothrow.rng(seed), "club")
		if d.why.facts.planned then planned = planned + 1 end
		if d.intent.on == "A" then moved = moved + 1 end
	end
	p.club = 0
	-- use 0.6: about 240 of 400 weighed; the error moves some of those either way
	expect.truthy(planned > 200 and planned < 280, "weighed " .. planned)
	expect.truthy(moved > 40 and moved < planned, "moved " .. moved)
	-- the throw's stream is not drawn from (r.fork)
	local r2 = autothrow.rng(7)
	cpu.decide(s, r2, "club")
	expect.eq(r2.next(), before)
end)

test("planner: worst case at ten field kubbs, bounded", function()
	local ten = {}
	for i = 1, 10 do ten[i] = k("t" .. i, 1.2 + ((i - 1) % 3) * 0.12, 4.5 + math.floor((i - 1) / 3) * 0.16) end
	local s = baton(ten, 5, 6)
	with("plan", "pro", function()
		local d = decide(s, "pro")
		expect.truthy(d.why.facts.planned)
		local t0 = os.clock()
		for _ = 1, 50 do decide(s, "pro") end
		local ms = (os.clock() - t0) / 50 * 1000
		if os.getenv("PLAN_PROBE") then print(string.format("pro, ten huddled, planner on: %.3f ms", ms)) end
		expect.truthy(ms < 20, string.format("%.3f ms a decision", ms))
	end)
end)

-- ---------- inkast.deep ----------

local function toss(pieces, of, n)
	return { kind = "toss", side = "A", lineY = 0, forwardY = 0, kubb = "a1", pieces = pieces or {},
		of = of or 3, n = n or 1, surface = "grass" }
end

test("inkast.deep: past club's clear count the kubbs go deep; short of it, to the basket as today", function()
	local c = value.level("club")
	local clear = 0
	for m = 1, value.NMAX do if value.C(c, 0, m, 2, 6) >= cpu.tune.deep.sure then clear = m end end
	expect.truthy(clear >= 3 and clear < 10, "club's clear count " .. clear)
	-- eight kubbs to throw in, as many short already as club can clear
	local lying = {}
	for i = 1, clear do lying[i] = k("l" .. i, 1.9 - (i - 1) * 0.075, 4.45, "field", "B", true) end
	local s = toss(lying, 8, clear + 1)
	local off = decide(s, "club")
	expect.truthy(off.intent.ty < 5, "today: to the basket")
	with("deep", "club", function()
		local d = decide(s, "club")
		expect.eq(d.why.play, "inkast.deep")
		expect.near(d.intent.ty, cpu.tune.deep.y, 1e-9)
		expect.eq(d.why.facts.face, 8); expect.eq(d.why.facts.clear, clear)
		expect.truthy(cpu.text(d.why):match("Thrown deep"), cpu.text(d.why))
		-- the next goes beside it
		local s2 = toss({ k("d1", d.intent.tx, d.intent.ty, "field", "B", true), table.unpack(lying) }, 8, clear + 2)
		local d2 = decide(s2, "club")
		expect.eq(d2.why.play, "inkast.deep")
		expect.near(d2.intent.tx, d.intent.tx - autothrow.tune.rowStep, 1e-9)
		-- fewer to face than it can clear: short, as today
		local s3 = toss({}, clear, 1)
		local d3 = decide(s3, "club")
		expect.truthy(d3.why.play ~= "inkast.deep")
		expect.eq(d3.why.facts.clear, clear)
	end)
	-- pro clears ten (or near it): the play hardly arises
	local cp = value.level("pro")
	expect.truthy(value.C(cp, 0, 9, 2, 6) >= cpu.tune.deep.sure, "pro clears nine with six batons")
end)
