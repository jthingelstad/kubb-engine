-- Kubb 99's three additions (modes/speed/many.lua MANY.EXTRAS; docs/notes/races.md "Ramp,
-- showdown and spill"), each off unless a game asks for it: what each does alone, and a whole
-- game of eight computers with all three, in other orders, restored and replayed.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local MANY = tw.speedMany
local X = MANY.EXTRAS.showdown
local bots = manyBots -- helpers.lua

local function race(n, extras, seed, level)
	local p = bots(n, level)
	local vo = { players = p }
	for k, v in pairs(extras or {}) do vo[k] = v end
	return session.new { mode = "match", variant = "speed", scene = "speedway", seed = seed or 3, game = "many",
		start = { year = 2026, month = 12, day = 21, hour = 12, min = 0 },
		teams = { A = { name = p[1].name, players = { { name = p[1].name } } },
			B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = vo }
end
local ALL = { ramp = true, showdown = true, spill = true }

-- Lane L's next throw at t or as soon as it may. `short`: it reaches nothing.
local function throwIn(r, L, t, short)
	local a = json.decode(json.encode(r:cpuNext(L)))
	a.t = math.max(t or 0, r.race.rec[L].known, a.t)
	if short then a.launch.swivel, a.launch.speed = 0.6, 3 end
	a.duel = nil
	r.game.stamp(r, L, a)
	local res = r:apply(a)
	expect.truthy(res.ok, res.why)
	local by = {}
	for _, e in ipairs(r.events) do by[e.kind] = by[e.kind] or e end
	return by, a
end
-- `n` kubbs from lane A to lane B, due at 1 s.
local function sentTo(r, n)
	local rec = r.race.rec.A
	rec.hits, rec.sent = { "B", 1000, n }, n
	return session.restore(r:snapshot())
end

test("each is true or absent, and a game without them is the game it was", function()
	local plain = race(3)
	for k in pairs(MANY.EXTRAS) do
		expect.eq(plain.opts.variantOptions[k], nil)
		expect.eq(race(3, { [k] = false }):hash(), plain:hash(), k .. " off")
		local r = race(3, { [k] = true })
		expect.eq(r.opts.variantOptions[k], true)
		expect.eq(session.restore(r:snapshot()):hash(), r:hash())
		expect.eq(pcall(race, 3, { [k] = 2 }), false, k .. " = 2")
		expect.eq(r.lanes.A.opts.variantOptions[k], nil, "a lane's own options do not name it")
	end
	local kr = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 3, cpu = "both",
		variantOptions = ALL }
	expect.eq(kr.race.game, "kingrace")
	for k in pairs(ALL) do expect.eq(kr.opts.variantOptions[k], nil, "King Race has no " .. k) end
end)

test("ramp: a kubb knocked down stops one kubb whatever the pressure, and the rest go out times it", function()
	local held, through = 0, 0
	for seed = 1, 14 do
		for _, n in ipairs { 1, 12 } do
			for _, ramp in ipairs { true, false } do
				local r = sentTo(race(3, { ramp = ramp }, seed, "pro"), n)
				local before = r.race.rec.B.sent
				local ev, a = throwIn(r, "B", 80000)
				local rec, took = r.race.rec.B, r:need().variant.lanes.B.last.took
				local p = MANY.pressure(a.t)
				expect.truthy(p >= 3)
				if took and took > 0 and not ev.clear then
					local stops = math.min(n, ramp and took or took * p)
					expect.eq(rec.cancelled, stops, "stopped")
					expect.eq(rec.sent - before, ramp and (took - stops) * p or took * p - stops, "sent")
					if stops > 0 then held = held + 1 end
					if rec.sent > before then through = through + 1 end
				end
			end
		end
	end
	expect.truthy(held > 3 and through > 3, held .. " " .. through)
end)

test("spill: a lane that cracks out sends its full field to the rival its last throw named", function()
	for _, spill in ipairs { true, false } do
		local r = sentTo(race(3, { spill = spill }), 40)
		local ev, a
		for _ = 1, 40 do
			ev, a = throwIn(r, "B", MANY.RULES.grace, true)
			if ev.cracked then break end
			expect.eq(ev.attack, nil, "nothing sent while it is in")
		end
		local rec = r.race.rec.B
		expect.eq(rec.out, "cracked")
		if spill then
			expect.eq(ev.attack.spill, true)
			expect.eq(ev.attack.n, MANY.RULES.fieldMax)
			expect.eq(ev.attack.to, a.to)
			expect.eq(ev.attack.at, a.t + MANY.RULES.delay)
			expect.eq(rec.sent, MANY.RULES.fieldMax)
			expect.eq(MANY.dueTo(r, a.to, a.t + MANY.RULES.delay) - MANY.dueTo(r, a.to, a.t), MANY.RULES.fieldMax)
		else
			expect.eq(ev.attack, nil)
			expect.eq(rec.sent, 0)
		end
		expect.eq(session.restore(r:snapshot()):hash(), r:hash())
		local k = r:need().variant.many.knockouts
		expect.eq(#k, 1)
		expect.eq(k[1].lane .. k[1].by .. k[1].how .. k[1].left, "BAcracked2")
		expect.eq(k[1].to, spill and a.to or nil, "whose way its field went")
		expect.eq(k[1].n, spill and MANY.RULES.fieldMax or nil)
		expect.eq(k[1].lands, spill and a.t + MANY.RULES.delay or nil)
	end
end)

-- A race of three where lane C has left at 30 s, with lane B two cracks down and kubbs waiting.
local function lastTwo(extras, waiting)
	local r = race(3, extras or { showdown = true })
	r = sentTo(r, waiting or 30)
	for _ = 1, 40 do
		if r.race.rec.B.cracks == 2 then break end
		throwIn(r, "B", MANY.RULES.grace, true)
	end
	expect.eq(r.race.rec.B.cracks, 2)
	local rec = r.race.rec.C
	local t = math.max(r.race.rec.B.clock, r.race.rec.B.known) + 100
	rec.clock, rec.out, rec.outAt = t, "left", t
	r:_decide()
	return session.restore(r:snapshot()), t
end

test("ramp: a pace of its own moves the pressure, and an unknown one is refused", function()
	for _, x in ipairs { { true, 1, 2, 45000 }, { "quick", 2, 3, 30000 }, { "slow", 1, 1, 60000 } } do
		local r = race(3, { ramp = x[1] })
		r.clock = 35000
		local m = r:need().variant.many
		expect.eq(m.pressure, x[2], tostring(x[1]))
		expect.eq(m.ramp, true)
		r.clock = 50000
		expect.eq(r:need().variant.many.pressure, x[3], tostring(x[1]))
		r.clock = 0
		expect.eq(r:need().variant.many.pressureNext, x[4])
	end
	expect.eq(pcall(race, 3, { ramp = "wild" }), false)
end)

test("a clear does not cost a lane its place, with an addition on", function()
	for _, ramp in ipairs { true, false } do
		local r = race(3, { ramp = ramp })
		local B, C = r.race.rec.B, r.race.rec.C
		B.clears, C.down = 1, 3
		local v = r:need().variant.lanes
		expect.eq(v.B.place, ramp and 1 or 2)
		expect.eq(v.C.place, ramp and 2 or 1)
		C.clears = 1
		expect.eq(r:need().variant.lanes.C.place, 1, "level on clears, the fewer standing")
	end
end)

test("showdown: both start afresh, a crack each at most, and its own pressure", function()
	local r, t = lastTwo()
	local duel = t + MANY.RULES.delay
	expect.eq(MANY.showdownAt(r), duel)
	r:setClock(t)
	local v = r:need().variant
	expect.eq(v.many.showdown.on, false, "about to be")
	expect.eq(v.many.showdown.from, duel)
	expect.eq(v.many.showdown.pressure, 3)
	expect.eq(v.many.showdown.step, 10000)
	expect.eq(table.concat(v.many.showdown.lanes), "AB")
	expect.eq(MANY.nextAt(v.lanes.B.next, duel).lands, 0, "what waits is cleared away")
	local ev, a = throwIn(r, "B", duel, true)
	local rec = r.race.rec.B
	expect.eq(a.duel, duel)
	expect.eq(rec.duel, duel)
	expect.eq(ev.showdown.lane, "B")
	expect.eq(ev.clear, nil)
	expect.eq(rec.cracks, X.cracks)
	expect.eq(MANY.fieldCount(rec), 0)
	expect.eq(rec.got - rec.cancelled - rec.landed, 0, "nothing waits")
	expect.eq(rec.down, 0, "the five stand")
	expect.eq(rec.clears, 0)
	expect.eq(r.lanes.B.throws, 0)
	-- a lane with no crack keeps that
	throwIn(r, "A", duel, true)
	expect.eq(r.race.rec.A.cracks, 0)
	r:setClock(duel + X.step + 1)
	v = r:need().variant
	expect.eq(v.many.showdown.on, true)
	expect.eq(v.lanes.B.showdown.pressure, X.from + 1)
	expect.eq(v.lanes.B.showdown.pressureNext, duel + 2 * X.step)
	expect.eq(session.restore(r:snapshot()):hash(), r:hash())
	-- a kubb is worth the showdown's pressure
	for _ = 1, 60 do
		local sent = r.race.rec.A.sent
		local e, b = throwIn(r, "A")
		if e.attack then
			local took = e.clear and MANY.RULES.clearSend or r:need().variant.lanes.A.last.took
			expect.eq(r.race.rec.A.sent - sent, took * (X.from + (b.t - duel) // X.step))
			break
		end
	end
end)

test("showdown: not before its time, not with three in, and never in a race of two", function()
	local r, t = lastTwo()
	-- a throw before the last of the others' kubbs could have come is an ordinary one
	local x = session.restore(r:snapshot())
	local b = json.decode(json.encode(x:cpuNext("B")))
	b.t, b.duel = math.max(x.race.rec.B.known, t), nil
	if b.t < t + MANY.RULES.delay then
		x.game.stamp(x, "B", b)
		expect.eq(b.duel, nil)
	end
	expect.eq(MANY.showdownAt(race(3, { showdown = true })), nil)
	expect.eq(MANY.showdownAt(race(2, { showdown = true })), nil)
	expect.eq(MANY.showdownAt((lastTwo {})), nil, "not asked for")
end)

test("showdown: a throw cannot claim one that is not, leave one, nor (at the end) not have heard", function()
	local r, t = lastTwo()
	local duel = t + MANY.RULES.delay
	local h = r:hash()
	local a = json.decode(json.encode(r:cpuNext("B")))
	a.t = math.max(a.t, duel)
	r.game.stamp(r, "B", a)
	expect.eq(a.duel, duel)
	expect.truthy(r:raceCheck { type = "throw", lane = "Q" }.ok)
	expect.eq(MANY.checkProblem(r, "B", a), nil)
	a.duel = duel - 1
	expect.truthy(MANY.checkProblem(r, "B", a):find("^duel: not when"))
	for _, bad in ipairs { a.t + 1, 1.5, "x", 0 } do
		a.duel = bad
		expect.eq(r:apply(a).ok, false, tostring(bad))
	end
	expect.eq(r:hash(), h)
	-- the news may be 20 s behind, no more; a live peer never asks
	a.duel, a.t = nil, duel + MANY.RULES.lag - 1
	a.got = MANY.dueTo(r, "B", a.t)
	expect.eq(MANY.checkProblem(r, "B", a, true), nil)
	a.t = duel + MANY.RULES.lag
	expect.truthy(MANY.checkProblem(r, "B", a, true):find("^duel: a showdown that began 20 s"))
	expect.eq(MANY.checkProblem(r, "B", a), nil)
	-- the rival went out between: the claim was true when it was made
	a.duel, a.t = duel, duel + 500
	r.race.rec.A.out, r.race.rec.A.outAt = "early", duel + 100
	expect.eq(MANY.checkProblem(r, "B", a), nil)
	r = lastTwo()
	throwIn(r, "B", duel, true)
	local b = json.decode(json.encode(r:cpuNext("B")))
	b.duel = nil
	expect.eq(r:apply(b).ok, false, "a lane in it stays in it")
	-- no such thing in a game without
	local p = lastTwo {}
	b = json.decode(json.encode(p:cpuNext("B")))
	expect.eq(b.duel, nil)
	b.duel, b.t = duel, math.max(b.t, duel)
	expect.eq(p:apply(b).ok, false)
	local d = json.decode(r:snapshot())
	d.opts.variantOptions.showdown = nil
	expect.eq(pcall(session.restore, json.encode(d)), false, "a record in a showdown the game has not")
end)

-- One whole game with all three, and what the view said each baton would bring.
local GAME
local function game()
	if GAME then return GAME end
	local r = race(8, ALL, 5)
	local start, seen, record = r:snapshot(), {}, MANY.record
	MANY.record = function(x, L, t, before, a)
		local list = x:raceView().lanes[L].next -- (none when an early king just put it out)
		local said = list and MANY.nextAt(list, t)
		local ev = record(x, L, t, before, a)
		seen[#seen + 1] = { said = said, ev = ev, last = json.decode(json.encode(x.last[L])), out = x.race.rec[L].out }
		return ev
	end
	local ok, steps = pcall(function() return r:cpuPlay {}.steps end)
	MANY.record = record
	assert(ok, steps)
	local log = {}
	for _, st in ipairs(steps) do log[#log + 1] = st.a end
	GAME = { r = r, start = start, log = log, seen = seen }
	return GAME
end

test("eight computers play a whole game with all three: one showdown of two, and a winner", function()
	local g = game()
	local rs = g.r.race
	expect.eq(rs.phase, "over")
	expect.eq(rs.how, "last")
	local duels, spills, none = 0, 0, 0
	for _, L in ipairs(rs.lanes) do if rs.rec[L].duel then duels = duels + 1 end end
	expect.eq(duels, 2)
	expect.truthy(rs.rec[rs.winner].duel, "the winner won it there")
	for _, x in ipairs(g.seen) do
		local by = {}
		for _, e in ipairs(x.ev) do
			by[e.kind] = e
			if e.spill then spills = spills + 1 end
		end
		if x.said and x.last.took == 0 and not by.clear then
			none = none + 1
			expect.eq(x.said.lands, x.last.landed)
			expect.eq(x.said.cracks, x.last.cracked)
			expect.eq(x.said.out == true, x.out == "cracked")
		end
	end
	expect.truthy(spills > 3 and none > 20, spills .. " " .. none)
	local k = g.r:need().variant.many.knockouts
	expect.eq(#k, 7)
	for i, x in ipairs(k) do
		expect.eq(x.left, 8 - i)
		expect.truthy(i == 1 or x.at >= k[i - 1].at)
	end
end)

test("its log in another order gives one hash; every state restores; the snapshot stays small", function()
	local g = game()
	local by = {}
	for _, a in ipairs(g.log) do
		local L = a.lane or "z"
		by[L] = by[L] or {}
		by[L][#by[L] + 1] = a
	end
	local x = session.restore(g.start)
	for i = 8, 1, -1 do
		for _, a in ipairs(by[tw.speedRace.LETTERS[i]] or {}) do
			local res = x:apply(json.decode(json.encode(a)))
			expect.truthy(res.ok, res.why)
		end
	end
	for _, a in ipairs(by.z or {}) do x:apply(a) end
	expect.eq(x:hash(), g.r:hash(), "one lane after another")
	local y, most = session.restore(g.start), 0
	for i, a in ipairs(g.log) do
		expect.truthy(y:apply(a).ok)
		local snap = y:snapshot()
		most = math.max(most, #snap)
		if i % 7 == 0 or i > #g.log - 12 then y = session.restore(snap, nil, { strict = true }) end
	end
	expect.eq(y:hash(), g.r:hash(), "saved and restored on the way")
	expect.truthy(most < 50000, "the snapshot at most " .. most .. " bytes")
end)

test("its replay passes every check, a pitch's and one device's", function()
	local g, log = game(), {}
	for i, a in ipairs(g.log) do log[i] = { a = a, from = "host" } end
	local ok = tw.web.replay.new { start = g.start, log = log, checkCpu = true }:finish()
	expect.truthy(not ok.forged and not ok.outOfBounds, tostring(ok.forgedWhy))
	local own = tw.web.badgefacts.ofMode { start = g.start, log = log, checkCpu = true, checkThrows = true, oneDevice = true }
	expect.truthy(own.ok, tostring(own.why))
end)

-- Written out, not read: a changed number is another game (as "the numbers of rules 3").
test("the numbers of the additions", function()
	expect.eq(MANY.EXTRAS.ramp, true)
	expect.eq(MANY.EXTRAS.spill, true)
	expect.eq(X.cracks, 1); expect.eq(X.from, 3); expect.eq(X.step, 10000)
	local n = 0
	for _ in pairs(MANY.EXTRAS) do n = n + 1 end
	expect.eq(n, 3)
end)
