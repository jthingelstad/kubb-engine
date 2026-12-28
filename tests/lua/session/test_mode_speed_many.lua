-- Speed Kubb's second game, `many` (modes/speed/many.lua; docs/notes/races.md "Kubb 99"): up
-- to eight lanes, and the kubbs a lane knocks down land on its rivals. A whole game of
-- eight computers; every order of its log gives one hash; the snapshot stays well inside
-- the pitch's 64 KB; a throw's `to` and `got` are held to their bounds; a forged record is refused; King Race is as it was.
-- Two people on a shared pitch, and the names, are in test_mode_speed_many_pitch.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local MANY = tw.speedMany

local bots, many = manyBots, manyRace -- helpers.lua

-- One whole game of eight computers, kept for the tests below (a few seconds of physics).
local GAME
local function game()
	if GAME then return GAME end
	local r = many(bots(8), 3)
	local start = r:snapshot()
	-- every landing: what the view said was next, and what landed ("a landing: ..."); and every
	-- baton's events and what the view says of it
	local detached = 0
	local seen, batons, land, record = {}, {}, MANY.land, MANY.record
	MANY.land = function(x, L, a)
		local said = x:raceView().lanes[L].next[1]
		local ev = land(x, L, a)
		seen[#seen + 1] = { said = said, a = a, ev = ev, last = json.decode(json.encode(x.landings[L])), out = x.race.rec[L].out }
		return ev
	end
	MANY.record = function(x, L, t, before, a)
		local old = x.lanes[L]
		local ev = record(x, L, t, before, a)
		local lane = x.lanes[L]
		if old ~= lane and old.m.game.phase ~= "over" then
			assert(lane.opts ~= old.opts and lane.opts.teams ~= old.opts.teams)
			assert(lane.m.game ~= old.m.game)
			if old.m.debris then assert(lane.m.debris ~= old.m.debris) end
			detached = detached + 1
		end
		batons[#batons + 1] = { ev = ev, last = json.decode(json.encode(x.last[L])) }
		return ev
	end
	local ok, steps = pcall(function() return r:cpuPlay {}.steps end)
	MANY.land, MANY.record = land, record
	assert(ok, steps)
	assert(detached > 0, "no lane settled")
	local log, maxSnap = {}, 0
	for _, st in ipairs(steps) do log[#log + 1] = st.a end
	GAME = { r = r, seen = seen, batons = batons, start = start, steps = steps, log = log }
	return GAME
end

test("many is Speed Kubb's second game: two to twelve lanes, its name in one place", function()
	local r = many(bots(8))
	expect.eq(r.race.game, "many")
	expect.eq(#r.race.lanes, 8)
	local v = r:need().variant
	expect.eq(v.game, "many")
	expect.eq(v.many.name, MANY.name)
	expect.eq(v.many.pressure, 1)
	expect.eq(v.many.pressureNext, MANY.RULES.pressureFrom)
	expect.eq(v.lanes.C.cracks, 0)
	expect.eq(v.lanes.C.incoming, 0)
	local def = tw.modes.get("speed", "many")
	expect.eq(def.gameName, MANY.name)
	-- two lanes is a race too; thirteen is not
	expect.eq(#many(bots(2)).race.lanes, 2)
	local ok = pcall(many, bots(13))
	expect.eq(ok, false, "thirteen lanes refused")
	-- King Race is as it was: its records carry nothing of this game
	local kr = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 3, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex", level = "pro", cpu = true } } },
			B = { name = "Sam", players = { { name = "Sam", level = "pro", cpu = true } } } } }
	expect.eq(kr.race.game, "kingrace")
	expect.eq(kr.race.rec.A.cracks, nil)
	expect.eq(kr.race.rec.A.hits, nil)
	expect.eq(kr:need().variant.many, nil)
end)

test("the pressure: x1, then x2 from 45 s and one more every 30 s; kubbs land closer together with it", function()
	expect.eq(MANY.pressure(0), 1)
	expect.eq(MANY.pressure(44999), 1)
	expect.eq(MANY.pressure(45000), 2)
	expect.eq(MANY.pressure(74999), 2)
	expect.eq(MANY.pressure(75000), 3)
	expect.eq(MANY.pressure(135000), 5)
	local r = many(bots(2))
	r:setClock(0)
	expect.eq(r:need().variant.many.landGap, 5000)
	r:setClock(75000)
	expect.eq(r:need().variant.many.landGap, 2500)
end)

-- A race of three pros in which lane A has sent `n` kubbs to lane B, due at 1 s.
local function sentTo(n, seed)
	local r = many(bots(3, "pro"), seed or 2)
	local rec = r.race.rec.A
	rec.hits, rec.sent = { "B", 1000, n }, n
	return session.restore(r:snapshot())
end
-- Lane B's next throw at t or as soon as it may, short and wide of everything unless it is
-- to throw as the action `as` does, from where it does.
local function throwB(r, t, as)
	local a = r:cpuNext("B")
	a.t = math.max(t or 0, r.race.rec.B.known, a.t)
	if as then a.launch, a.stance = as.launch, as.stance else a.launch.swivel, a.launch.speed = 0.6, 3 end
	r.game.stamp(r, "B", a)
	local res = r:apply(a)
	expect.truthy(res.ok, res.why)
	local by = {}
	for _, e in ipairs(r.events) do by[e.kind] = e end
	return by, r:need().variant.lanes.B, a
end

-- The next kubb to reach lane B lands.
local function landB(r)
	local a = r:landNext("B")
	expect.truthy(a, "a kubb is due")
	expect.truthy(r:raceCheck(a).ok)
	local res = r:apply(a)
	expect.truthy(res.ok, res.why)
	local by = {}
	for _, e in ipairs(r.events) do by[e.kind] = e end
	return by, r:need().variant.lanes.B, a
end

test("kubbs sent land one at a time, standing, clear of all that is there, and say whose they are", function()
	local sp = MANY.RULES.spot
	for seed = 1, 6 do
		local r = sentTo(5, seed)
		for i = 1, 5 do
			local ev, v, a = landB(r)
			expect.eq(a.t, 1000 + (i - 1) * 5000, "the gap between them")
			expect.eq(ev.land.n, 1)
			expect.eq(#ev.land.kubbs, 1)
			expect.eq(#v.field, i)
			expect.eq(v.standing, 5 + i)
			expect.eq(v.incoming, 5 - i)
			expect.eq(v.waiting[1] and v.waiting[1].n, i < 5 and 5 - i or nil)
			expect.eq(v.left, 5, "the five stand as they did")
			expect.eq(ev.land.at, r.race.rec.B.clock)
		end
		expect.eq(r:landNext("B"), nil, "no more")
		local g = r.lanes.B.m.game
		for _, f in ipairs(r:need().variant.lanes.B.field) do
			expect.eq(f.from, "A")
			local k = g.kubbs[f.id]
			expect.eq(k.kind, "field")
			expect.truthy(k.pose.standing and math.abs(f.x) <= sp.x and f.y >= sp.near and f.y <= sp.far)
			for _, o in ipairs(g:onPitch()) do
				if o.id ~= f.id then
					expect.truthy((o.pose.x - f.x) ^ 2 + (o.pose.y - f.y) ^ 2 >= sp.kubb ^ 2, f.id .. " clear of " .. o.id)
				end
			end
			expect.truthy((g.king.pose.x - f.x) ^ 2 + (g.king.pose.y - f.y) ^ 2 >= sp.king ^ 2, "clear of the king")
		end
		-- the computer goes for the field first
		expect.truthy(r:cpuNext("B").target.on:match("^a%d+$"), "a field kubb is the target")
		expect.eq(session.restore(r:snapshot()):hash(), r:hash())
	end
end)

test("a base kubb struck while a field kubb stands is stood up again and sends nothing", function()
	-- a throw that takes a base kubb from the fresh pitch ...
	local tried, seen = 0, false
	for seed = 1, 12 do
		local r = sentTo(1, seed)
		-- (a copy: the race hands out the one table it keeps)
		local a = json.decode(json.encode(r:cpuNext("B")))
		local x = session.restore(r:snapshot())
		a.got = 0
		expect.truthy(x:apply(json.decode(json.encode(a))).ok)
		if x.race.rec.B.down == 1 then
			-- ... thrown again after a kubb has landed
			tried = tried + 1
			landB(r)
			local sent = r.race.rec.B.sent
			local ev, v = throwB(r, nil, a)
			if ev.early and not ev.field then
				seen = true
				expect.eq(v.left, 5, "stood up again")
				expect.eq(r.race.rec.B.sent, sent, "worth nothing")
				expect.eq(ev.attack, nil)
				expect.eq(#ev.early.ids, 1)
				expect.eq(v.last.early[1], ev.early.ids[1])
				expect.eq(v.kingOpen, false)
			end
			if seen then break end
		end
	end
	expect.truthy(tried > 0 and seen, "a base kubb was struck early")
end)

test("two kubbs that land in line and fall to one baton are a multi, each worth one", function()
	local lines = 0
	for seed = 1, 60 do
		local r = sentTo(4, seed)
		for _ = 1, 4 do landB(r) end
		local rec = r.race.rec.B
		local held, sent, before = MANY.fieldCount(rec), rec.sent, rec.batons
		expect.eq(held, 4)
		local a = json.decode(json.encode(r:cpuNext("B")))
		r.game.stamp(r, "B", a)
		expect.truthy(r:apply(a).ok)
		rec = r.race.rec.B
		local multi, took = nil, 0
		for _, e in ipairs(r.events) do
			if e.kind == "multi" then multi = e end
			if e.kind == "field" or e.kind == "base" then took = took + #e.ids end
		end
		expect.eq(rec.batons, before + 1)
		expect.eq(multi and multi.n or nil, took > 1 and took or nil, "seed " .. seed)
		expect.eq(r:need().variant.lanes.B.last.took, took)
		if multi then
			lines = lines + 1
			expect.eq(multi.field + multi.base, multi.n)
			expect.eq(rec.sent - sent, multi.n * MANY.pressure(a.t), "every kubb counts")
		end
	end
	expect.truthy(lines >= 3, "lines come by chance: " .. lines .. " in 60")
end)

test("a full field cracks and is swept; the last crack leaves it standing", function()
	local r = sentTo(40)
	for _ = 1, 5 do landB(r) end
	local rec = r.race.rec.B
	-- (the fifth lands at 21 s, so no field is full before the grace)
	expect.truthy(rec.clock >= MANY.RULES.grace)
	expect.eq(MANY.fieldCount(rec), 5)
	expect.eq(rec.cracks, 0)
	local ev, v = landB(r)
	expect.eq(ev.crack.by, "A")
	expect.eq(ev.crack.cracks, 1)
	expect.eq(ev.crack.swept, 5)
	expect.eq(v.cracks, 1)
	expect.eq(#v.field, 0, "swept")
	for _ = 1, 40 do
		if rec.out then break end
		ev, v = landB(r)
		rec = r.race.rec.B
		expect.eq(session.restore(r:snapshot()):hash(), r:hash())
	end
	expect.eq(rec.out, "cracked")
	expect.eq(rec.batons, 0, "a lane that never throws goes out")
	expect.eq(ev.cracked.by, "A")
	expect.eq(ev.crack.swept, 0)
	expect.eq(#v.field, 5)
	expect.eq(v.by, "A")
	expect.eq(v.place, 3)
	expect.eq(r:need().variant.lanes.A.ko, 1)
end)

test("a landing that is too soon, of no kubb or under the lane's baton is refused, changing nothing", function()
	local r = sentTo(3)
	local _, _, first = landB(r)
	local h = r:hash()
	local function bad(f, why)
		local a = r:landNext("B")
		f(a)
		expect.eq(r:apply(a).ok, false, why)
		expect.eq(r:hash(), h, why .. ": nothing changed")
	end
	bad(function(a) a.t = first.t + 4999 end, "inside the gap")
	bad(function(a) a.got = 1 end, "a kubb it has not got")
	bad(function(a) a.got = nil end, "no got")
	bad(function(a) a.lane = "Q" end, "no such lane")
	bad(function(a) a.t = -1 end, "before the start")
	throwB(r, 5900)
	h = r:hash()
	expect.truthy(r.race.rec.B.known > 6000 and r:landNext("B").t >= r.race.rec.B.known, "after the baton's result")
	bad(function(a) a.t = r.race.rec.B.known - 1 end, "its baton is in flight")
	-- a kubb nobody sent: taken live, and caught by the check at the end
	local x = sentTo(1)
	landB(x)
	expect.eq(x:raceCheck({ type = "variant", act = "land", lane = "B", t = 9000, got = 2 }, true).ok, false)
end)

test("a field that lists a kubb twice is refused on restore", function()
	local r = sentTo(2)
	landB(r)
	landB(r)
	local d = json.decode(r:snapshot())
	local rec = d.race.rec.B
	expect.eq(#rec.field, 6)
	expect.truthy(session.restore(json.encode(d)))
	-- one kubb stands, twice in the list, with the arrival numbers still in order
	d.lanes.B.save.game.kubbs[rec.field[4]].where = "hand"
	d.lanes.B.save.game.kubbs[rec.field[4]].pose = nil
	rec.field[4] = rec.field[1]
	local ok, why = pcall(session.restore, json.encode(d))
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("lane B: field", 1, true), tostring(why))
end)

test("a lane still in has a place: fewest cracks, then fewest standing, level lanes level", function()
	local r = many(bots(4))
	local rec = r.race.rec
	local function places()
		local v = r:need().variant.lanes
		return table.concat({ v.A.place, v.B.place, v.C.place, v.D.place }, " ")
	end
	expect.eq(places(), "1 1 1 1")
	rec.A.down, rec.B.down, rec.C.cracks = 2, 2, 1
	expect.eq(places(), "1 1 4 3")
	rec.D.out, rec.D.outAt = "early", 5000
	expect.eq(places(), "1 1 3 4")
end)

-- Lane `to` is sent n kubbs by `from`, landing at `at` (the record a throw would leave).
local function sendTo(r, from, to, at, n)
	local rec = r.race.rec[from]
	local h = rec.hits
	h[#h + 1], h[#h + 2], h[#h + 3] = to, at, n
	rec.sent = rec.sent + n
end

test("a kubb waiting for a lane counts as landed in its place, once it is due", function()
	local r = many(bots(3))
	local rec = r.race.rec
	local function places(now)
		r:setClock(now)
		local v = r:need().variant.lanes
		return table.concat({ v.A.place, v.B.place, v.C.place }, " ")
	end
	sendTo(r, "B", "A", 30000, 1)
	expect.eq(places(29999), "1 1 1", "in the air")
	expect.eq(places(30000), "3 1 1", "one more standing")
	rec.B.cracks = 1
	expect.eq(places(30000), "2 3 1")
	sendTo(r, "B", "A", 31000, 5)
	expect.eq(places(31000), "2 2 1", "six on an empty field: a crack, and the field swept")
	sendTo(r, "B", "A", 32000, 6)
	expect.eq(places(32000), "3 2 1", "two cracks")
	-- those cancelled or landed are not counted again
	rec.A.got, rec.A.cancelled = 12, 12
	expect.eq(places(32000), "1 3 1")
end)

test("a lane that never throws is put out by the kubbs that land in it", function()
	local r = many({ { name = "Mighty Maple" }, bots(2)[1], bots(2)[2] }, 5)
	local rs = r.race
	-- A only watches; B and C throw as the computer does
	for _ = 1, 4000 do
		if rs.rec.A.out or rs.phase == "over" then break end
		local best = r:landNext("A")
		for _, L in ipairs { "B", "C" } do
			local a = r:laneNext(L)
			if a and (not best or a.t < best.t) then best = a end
		end
		expect.truthy(best and r:apply(best).ok)
	end
	expect.eq(rs.rec.A.batons, 0)
	expect.eq(rs.rec.A.out, "cracked")
	expect.truthy(rs.rec.A.outAt < rs.limit / 2, "out at " .. tostring(rs.rec.A.outAt))
	expect.eq(session.restore(r:snapshot()):hash(), r:hash())
end)

-- tests/fixtures/speed-4.0.8: the first six throws of a two-computer game of each race game,
-- played on v4.0.8: { start, h0, log, snap, hash }
test("both races reject another engine minor before checking old rules", function()
	local f = assert(io.open("tests/fixtures/speed-4.0.8/games.json"))
	local old = json.decode(f:read("a"))
	f:close()
	-- First check the untouched releases. Then isolate the preview revision
	-- check in memory by giving the outer game and each lane today's minor.
	for _, game in ipairs {old.many, old.kingrace} do
		for _, key in ipairs {"snap", "start"} do
			local ok, why = pcall(session.restore, game[key])
			expect.eq(ok, false)
			expect.truthy(tostring(why):find("match of engine 4.0", 1, true), tostring(why))
			local d = json.decode(game[key])
			d.engine.match = session.matchEngine
			for _, lane in pairs(d.lanes) do lane.engine.match = session.matchEngine end
			game[key] = json.encode(d)
		end
	end
	local function refusedAs(ok, e, what)
		expect.eq(ok, false, what)
		expect.eq(tw.modes.codeOf(e), "rules", what)
		expect.truthy(tostring(e):find("another version of Speed Kubb", 1, true), tostring(e))
	end
	refusedAs(pcall(session.restore, old.many.snap))
	refusedAs(pcall(session.restore, old.many.start))
	-- through the api, as a client meets it
	local r = json.decode(kubbCall("restore", json.encode { snap = old.many.snap }))
	expect.eq(r.code, "rules")
	expect.truthy(r.error:find("start a new one", 1, true))
	-- its replay
	local facts = tw.web.badgefacts.ofMode { start = old.many.start, h0 = old.many.h0, log = old.many.log }
	expect.eq(facts.ok, false)
	expect.eq(facts.code, "rules")
	-- a lane of it, and the lane's save
	local lane = json.decode(old.many.snap).lanes.A
	local ok, why = pcall(session.restore, json.encode(lane))
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("another version of Speed Kubb", 1, true), tostring(why))
	local m, no = tw.save.unpack(lane.save)
	expect.eq(m, nil)
	expect.truthy(no:find("another version of Speed Kubb", 1, true), no)
	refusedAs(pcall(session.restore, old.kingrace.snap))
	refusedAs(pcall(session.restore, old.kingrace.start))
	local fresh = session.new { mode = "match", seed = 3, start = START, variant = "speed", scene = "speedway", cpu = "both" }
	fresh:cpuPlay { now = 18000 }
	local kr = session.restore(fresh:snapshot())
	expect.eq(kr:hash(), fresh:hash())
	expect.eq(kr.opts.variantOptions.rules, nil)
	expect.eq(#kr.lanes.A.m.game.ids, 10, "King Race's lanes have a pitch's ten kubbs")
	local kf = kr:facts("A")
	for _, k in ipairs { "cracksTaken", "ko", "mostDown", "clears" } do expect.eq(kf[k], nil, "King Race has no " .. k) end
end)

test("the rules have one number: in modes, the race and its lanes; another is refused", function()
	for _, m in ipairs(tw.modes.offered()) do
		for _, g in ipairs(m.games or {}) do
			expect.eq(g.rules, (m.id == "speed" and g.id == "many") and MANY.rules or nil, g.id)
		end
	end
	local r = many(bots(2))
	expect.eq(r.opts.variantOptions.rules, MANY.rules)
	expect.eq(r.lanes.A.opts.variantOptions.rules, MANY.rules)
	expect.eq(r.lanes.A.m.game.variant.rules, MANY.rules)
	for _, n in ipairs { false, MANY.rules - 1, MANY.rules + 1 } do
		local d = json.decode(r:snapshot())
		d.opts.variantOptions.rules = n or nil
		local ok, e = pcall(session.restore, json.encode(d))
		expect.eq(ok, false)
		expect.eq(tw.modes.codeOf(e), "rules")
	end
	local o = { mode = "match", variant = "speed", game = "many", scene = "speedway", seed = 3, start = START, teams = r.opts.teams,
		variantOptions = { players = bots(2), rules = 1 } }
	local ok, e = pcall(session.new, o)
	expect.eq(ok, false)
	expect.eq(tw.modes.codeOf(e), "rules")
	o.variantOptions.rules = MANY.rules
	expect.eq(session.new(o).opts.variantOptions.rules, MANY.rules)
end)

test("eight computers play a whole game: the last one in wins, by the rules", function()
	local g = game()
	local r = g.r
	expect.eq(r.race.phase, "over")
	expect.eq(r.race.how, "last")
	local winner = r.race.winner
	expect.truthy(winner, "a winner")
	local seen, outs = {}, 0
	for _, st in ipairs(g.steps) do
		-- (events of each action, by replaying them in order)
	end
	local x = session.restore(g.start)
	local shown, throws, downs = 0, 0, {}
	local tally = {}
	for _, L in ipairs(r.race.lanes) do tally[L] = { cracksTaken = 0, ko = 0, mostDown = 0, clears = 0 } end
	for _, a in ipairs(g.log) do
		local res = x:apply(json.decode(json.encode(a)))
		expect.truthy(res.ok, "taken: " .. tostring(res.why))
		for _, e in ipairs(x.events or {}) do
			seen[e.kind] = (seen[e.kind] or 0) + 1
			if e.kind == "crack" then tally[e.lane].cracksTaken = tally[e.lane].cracksTaken + 1 end
			if e.kind == "cracked" then tally[e.by].ko = tally[e.by].ko + 1 end
			if e.kind == "clear" then tally[e.lane].clears = tally[e.lane].clears + 1 end
			if e.kind == "field" or e.kind == "base" then
				tally[e.lane].mostDown = math.max(tally[e.lane].mostDown, #e.ids)
			elseif e.kind == "multi" then
				tally[e.lane].mostDown = math.max(tally[e.lane].mostDown, e.n)
			end
		end
		if a.type == "throw" then
			throws = throws + 1
			-- the throw just made still plays back, whatever the race did to its lane after
			if x:showAt(0.2, a.lane) then shown = shown + 1 end
			-- a kubb standing is never also lying in the debris
			local s = x.lanes[a.lane]
			local lying = {}
			for _, e in ipairs(s.m.debris.list) do lying[e.id] = true end
			for _, k in ipairs(s.m.game:onPitch()) do
				expect.truthy(not lying[k.id], a.lane .. ": " .. k.id .. " stands and lies")
			end
			expect.eq(#s.m.game:fieldKubbs("B"), MANY.fieldCount(x.race.rec[a.lane]))
			-- a base kubb knocked down stays down until a clear
			local down = {}
			for _, id in ipairs(MANY.downList(s)) do down[id] = true end
			local was = downs[a.lane]
			if was and was.round == x.race.rec[a.lane].clears then
				for id in pairs(was.down) do expect.truthy(down[id], a.lane .. ": " .. id .. " stood back up") end
			end
			downs[a.lane] = { round = x.race.rec[a.lane].clears, down = down }
			-- the king is open only with all of them down
			expect.eq(x:need().variant.lanes[a.lane].kingOpen, s.m.game:allDown("B"))
		end
	end
	expect.eq(shown, throws, "every throw plays back")
	for _, k in ipairs { "attack", "land", "cancel", "field", "crack", "cracked" } do
		expect.truthy((seen[k] or 0) > 0, "a " .. k .. " event")
	end
	for _, L in ipairs(r.race.lanes) do
		local rec = r.race.rec[L]
		if L == winner then
			expect.eq(rec.out, nil, "the winner is in")
		else
			expect.truthy(rec.out == "cracked" or rec.out == "early", L .. " is out")
			if rec.out == "cracked" then expect.eq(rec.cracks, MANY.RULES.cracksOut) end
			outs = outs + 1
		end
		expect.truthy(rec.got >= rec.cancelled + rec.landed, "never more taken than got")
		expect.truthy(rec.got <= MANY.dueTo(r, L, rec.clock), "never got more than was sent to it by then")
	end
	expect.eq(outs, 7)
	expect.eq(MANY.gotProblem(r), nil)
	-- every kubb sent went to another lane
	for _, L in ipairs(r.race.lanes) do
		for to, at, n in MANY.eachHit(r.race.rec[L]) do
			expect.truthy(to ~= L and r.race.rec[to] and n >= 1 and at > 0)
		end
	end
	local lines = r:need().lines
	expect.eq(#lines, 8)
	expect.truthy(lines[1]:find("last one in"), lines[1])
	-- the view says who put whom out
	local v = r:need().variant
	local ko = 0
	for _, L in ipairs(r.race.lanes) do ko = ko + v.lanes[L].ko end
	expect.truthy(ko > 0, "some lane put another out")
	-- when each went out, and every place from 1 to 8 (lanes out together share one)
	local places = {}
	for _, L in ipairs(r.race.lanes) do
		local lv, rec = v.lanes[L], r.race.rec[L]
		expect.eq(lv.outAt, rec.outAt)
		expect.truthy(lv.place, L .. " has a place")
		places[#places + 1] = { L = L, p = lv.place, at = rec.outAt or math.huge }
	end
	expect.eq(v.lanes[r.race.winner].place, 1)
	table.sort(places, function(x, y) return x.p < y.p end)
	for i = 2, #places do
		expect.truthy(places[i].at <= places[i - 1].at, "a later place went out no later")
		expect.truthy(places[i].p > places[i - 1].p or places[i].at == places[i - 1].at, "a shared place is a shared moment")
	end
	expect.truthy(places[#places].p <= 8)
	-- a finished race's facts are what its events said
	for _, L in ipairs(r.race.lanes) do
		local f = r:facts(L)
		for k, n in pairs(tally[L]) do expect.eq(f[k], n, L .. "'s " .. k) end
		expect.eq(f.ko, v.lanes[L].ko)
	end
end)

test("every order of the log gives one hash, and the snapshot stays well inside 64 KB", function()
	local g = game()
	local want = g.r:hash()
	local by, order = {}, {}
	for _, a in ipairs(g.log) do
		local L = a.lane or "z"
		if not by[L] then by[L] = {}; order[#order + 1] = L end
		by[L][#by[L] + 1] = a
	end
	local function play(list)
		local x = session.restore(g.start)
		local most = 0
		for _, a in ipairs(list) do
			local res = x:apply(json.decode(json.encode(a)))
			expect.truthy(res.ok, "taken: " .. tostring(res.why))
			local n = #x:snapshot()
			if n > most then most = n end
		end
		return x, most
	end
	-- the lanes one after another, last lane first
	local rev = {}
	for i = #order, 1, -1 do
		if order[i] ~= "z" then for _, a in ipairs(by[order[i]]) do rev[#rev + 1] = a end end
	end
	for _, a in ipairs(by.z or {}) do rev[#rev + 1] = a end
	local x, most = play(rev)
	expect.eq(x:hash(), want, "lanes one after another")
	-- interleaved at random, each lane in its own order
	local rng = tw.autothrow.rng(77)
	local at, mixed = {}, {}
	for _, L in ipairs(order) do at[L] = 1 end
	while true do
		local live = {}
		for _, L in ipairs(order) do if at[L] <= #by[L] and L ~= "z" then live[#live + 1] = L end end
		if #live == 0 then break end
		local L = live[math.floor(rng.next() * #live) + 1]
		mixed[#mixed + 1] = by[L][at[L]]
		at[L] = at[L] + 1
	end
	for _, a in ipairs(by.z or {}) do mixed[#mixed + 1] = a end
	local y, most2 = play(mixed)
	expect.eq(y:hash(), want, "interleaved")
	-- in log order, the biggest snapshot of the game
	local _, most3 = play(g.log)
	local biggest = math.max(most, most2, most3)
	expect.truthy(biggest < 50000, "the snapshot at most " .. biggest .. " bytes")
	-- saved and restored halfway, the same end
	local half = session.restore(g.start)
	for i = 1, #g.log // 2 do expect.truthy(half:apply(g.log[i]).ok) end
	local back = session.restore(half:snapshot())
	expect.eq(back:hash(), half:hash())
	for i = #g.log // 2 + 1, #g.log do expect.truthy(back:apply(g.log[i]).ok) end
	expect.eq(back:hash(), want, "restored halfway")
end)

test("a throw's to and got are held to their bounds; a refused one changes nothing", function()
	local g = game()
	local x = session.restore(g.start)
	-- play to the first throw that carries some kubbs taken
	local i = 1
	while i <= #g.log and not (g.log[i].type == "throw" and (g.log[i].got or 0) > 0) do
		expect.truthy(x:apply(g.log[i]).ok)
		i = i + 1
	end
	local a = g.log[i]
	expect.truthy(a and a.got > 0, "a throw that took kubbs")
	local h = x:hash()
	local function bad(f, why)
		local b = json.decode(json.encode(a))
		f(b)
		local res = x:apply(b)
		expect.eq(res.ok, false, why)
		expect.eq(x:hash(), h, why .. ": nothing changed")
	end
	bad(function(b) b.got = x.race.rec[a.lane].got - 1 end, "fewer taken than before")
	bad(function(b) b.got = nil end, "no got")
	bad(function(b) b.got = 1.5 end, "half a kubb")
	bad(function(b) b.to = a.lane end, "to its own lane")
	bad(function(b) b.to = "Q" end, "to no lane")
	bad(function(b) b.to = nil end, "no rival named while rivals are in")
	expect.truthy(x:apply(a).ok, "the real one is taken")
end)

test("a forged record is refused on restore", function()
	local g = game()
	local d = json.decode(g.r:snapshot())
	local function refused(f, why)
		local e = json.decode(json.encode(d))
		f(e)
		local ok = pcall(session.restore, json.encode(e))
		expect.eq(ok, false, why)
	end
	local L
	for _, K in ipairs(d.race.lanes) do if d.race.rec[K].out == "cracked" then L = K end end
	expect.truthy(L, "a cracked lane")
	refused(function(e) e.race.rec[L].cracks = 2 end, "cracked with two cracks")
	refused(function(e) e.race.rec[L].cracks = 9 end, "nine cracks")
	refused(function(e) e.race.rec[L].landed = e.race.rec[L].got + 1 end, "more landed than got")
	refused(function(e) e.race.rec[L].hits[1] = L end, "a kubb sent to itself")
	refused(function(e) e.race.rec[L].sent = e.race.rec[L].sent + 1 end, "sent is not its hits")
	refused(function(e) e.race.rec[L].hits[#e.race.rec[L].hits + 1] = "A" end, "a hit cut short")
	refused(function(e) e.race.rec[L].clears = nil end, "a field missing")
	refused(function(e) e.race.rec[L].taken = 2 end, "fewer cracks taken than it has")
	refused(function(e) e.race.rec[L].taken = 3 + e.race.rec[L].clears + 1 end, "more cracks healed than clears")
	refused(function(e) e.race.rec[L].most = 11 end, "more than a baton could take")
	refused(function(e) e.race.rec[L].most = -1 end, "fewer than none")
	refused(function(e) for _, x in pairs(e.race.rec) do if x.down > 0 then x.most = 0 end end end, "kubbs down and none taken")
	refused(function(e) e.race.rec[L].field = {} end, "a field its pitch does not show")
	refused(function(e) e.race.rec[L].field[1] = "a99" end, "a kubb no lane has")
	refused(function(e) e.race.rec[L].field[2] = e.race.rec[L].got + 1 end, "a kubb that never landed")
	refused(function(e) e.lanes[L].save.game.kubbs.a6 = nil end, "a lane short of a kubb")
	refused(function(e) e.lanes[L].save.game.kubbs.b1.kind = "field" end, "a base kubb made a field kubb")
	expect.truthy(pcall(session.restore, json.encode(d)), "the real one restores")
end)

test("a got more than was sent by then passes live bounds but fails the replay's check", function()
	local g = game()
	-- the first computer throw after some kubbs were sent to its lane: claim five more
	local x = session.restore(g.start)
	local forgedLog, at = {}, nil
	for i, a in ipairs(g.log) do
		local b = json.decode(json.encode(a))
		if not at and b.type == "throw" and MANY.dueTo(x, b.lane, b.t) > 0 then
			b.got = MANY.dueTo(x, b.lane, b.t) + 5
			at = i
			expect.eq(x:raceCheck(b).ok, false, "the check catches it")
		end
		forgedLog[#forgedLog + 1] = { a = b, from = "host" }
		if not x:apply(b).ok then break end
	end
	expect.truthy(at, "a throw to forge")
	local r = tw.web.replay.new { start = g.start, log = forgedLog, checkCpu = true }
	local info = r:finish()
	expect.truthy(info.forged, "the replay marks it")
	expect.eq(info.forgedAt, at - 1)
	-- the real log passes
	local real = {}
	for i, a in ipairs(g.log) do real[i] = { a = a, from = "host" } end
	local ok = tw.web.replay.new { start = g.start, log = real, checkCpu = true }:finish()
	expect.truthy(not ok.forged and not ok.outOfBounds, "the real one passes")
end)

test("at the limit lanes still in rank and tie on cracks, then kubbs down", function()
	local r = many(bots(3))
	local rs = r.race
	rs.rec.A.cracks, rs.rec.B.cracks, rs.rec.C.cracks = 0, 1, 2
	rs.rec.A.down, rs.rec.B.down, rs.rec.C.down = 0, 0, 0
	local o = r:_order()
	expect.eq(o[1], "A")
	expect.eq(r:_tie(o), false, "fewer cracks wins")
	rs.rec.B.cracks, rs.rec.B.down, rs.rec.B.splits = 0, 0, { 5000 }
	rs.rec.A.splits = { 9000 }
	expect.eq(r:_tie(r:_order()), true, "the same cracks and kubbs down: a dead heat, whatever the splits")
	rs.rec.B.down = 2
	expect.eq(r:_order()[1], "B", "more kubbs down: fewer standing")
	expect.eq(r:_tie(r:_order()), false)
end)

test("at the end a got is no less than the kubbs due 20 s before; a live peer never asks", function()
	-- a host that plays its computers, but has lane C claim never to hear of a kubb
	local x = many(bots(8), 3)
	local start = x:snapshot()
	local log, at = {}, nil
	for _ = 1, 2000 do
		local best
		for _, L in ipairs(x.race.lanes) do
			local a = x:cpuNext(L)
			if a and (not best or a.t < best.t) then best = a end
		end
		if not best then break end
		if best.type == "throw" and best.lane == "C" then
			best.got = x.race.rec.C.got
			if MANY.dueTo(x, "C", best.t - MANY.RULES.lag) > best.got then
				at = #log + 1
				expect.truthy(x:raceCheck(best).ok, "a live peer takes it")
				local r = x:raceCheck(best, true)
				expect.eq(r.ok, false, "the end check does not")
				expect.truthy(r.why:find("20 s"), r.why)
			end
		end
		log[#log + 1] = { a = best, from = "host" }
		expect.truthy(x:apply(best).ok, "a live peer applies it")
		if at then break end
	end
	expect.truthy(at, "lane C fell 20 s behind its kubbs")
	local info = tw.web.replay.new { start = start, log = log, checkCpu = true }:finish()
	expect.truthy(info.forged, "the replay marks it")
	expect.eq(info.forgedAt, at - 1) -- counted from 0
	expect.truthy(info.forgedWhy:find("20 s"), info.forgedWhy)
end)

-- One person and three computers; the person leaves at 1 s, so only computers are left.
local function aloneWithComputers(game)
	local p = { { name = "Alex" } }
	for i = 2, 4 do p[i] = { name = "Bot " .. i, level = "beginner", cpu = true } end
	local r = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 21, start = START,
		game = game,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
	r:setControl { lanes = { "A" }, cpu = true }
	return r
end

test("once every person is out the rest plays at once, in slices or not, to one log and hash", function()
	for _, game in ipairs { "many", "kingrace" } do
		local r = aloneWithComputers(game ~= "kingrace" and game or nil)
		expect.eq(r:need().variant.computersOnly, nil, game .. ": a person is racing")
		r:cpuPlay { now = 1000 }
		expect.truthy(r:apply { type = "variant", act = "leave", lane = "A", t = 1000 }.ok)
		expect.eq(r:need().variant.computersOnly, true, game .. ": only computers are left")
		local mid = r:snapshot()
		local final = r.race.limit + r.game.closeWait
		local function run(slice)
			local x = session.restore(mid)
			x:setControl { lanes = { "A" }, cpu = true }
			local acts, now = {}, 1000
			repeat
				now = math.min(final, now + slice)
				x:setClock(now)
				for _, st in ipairs(x:cpuPlay { now = now }.steps) do acts[#acts + 1] = json.encode(st.a) end
			until x.race.phase == "over" or now >= final
			return acts, x
		end
		local once, a = run(final)
		local tens = run(10000)
		local live, c = run(250)
		expect.eq(a.race.phase, "over", game .. ": over")
		expect.eq(c.race.phase, "over")
		-- every computer action the same, in the same order; the close's t is the slice's
		-- clock, as a live host's is its frame's
		local function noClose(list)
			local out = {}
			for _, s in ipairs(list) do if not s:find('"close"') then out[#out + 1] = s end end
			return out
		end
		expect.eq(table.concat(noClose(once), "\n"), table.concat(noClose(live), "\n"), game .. ": at once = live")
		expect.eq(table.concat(noClose(tens), "\n"), table.concat(noClose(live), "\n"), game .. ": slices = live")
		expect.eq(a.race.winner, c.race.winner)
		expect.eq(a.race.how, c.race.how)
		-- the same final state when the close comes at the same moment
		local x1, x2 = session.restore(mid), session.restore(mid)
		for _, s in ipairs(once) do x1:apply(json.decode(s)) end
		for _, s in ipairs(live) do
			local b = json.decode(s)
			if b.act == "close" then b = json.decode(once[#once]) end
			x2:apply(b)
		end
		expect.eq(x1:hash(), x2:hash(), game .. ": one final hash")
	end
end)

-- Written out, not read from RULES: a changed number is another version of the game. Raise
-- MANY.rules with it, then change this (docs/MODES.md "Preview revisions"). The golden game
-- holds most of these too; the grace and the limits it never meets.
test("the numbers of rules 5", function()
	expect.eq(MANY.rules, 5)
	local want = { limit = 600000, landEvery = 10000, landMax = 2, landRise = 1, fieldMax = 5, crackSweeps = true, fieldWorth = 1,
		baseWorth = 1, delay = 1500, grace = 20000, cracksOut = 3, clearSend = 2, healOnClear = 1,
		pressureFrom = 45000, pressureStep = 30000, preferPeople = 0, sheetKeep = 0, lag = 20000, settle = 5000,
		TARGET_PURPOSE = 9, SPOT_PURPOSE = 10 }
	local spot = { x = 0.6, near = 5.0, far = 6.2, king = 0.6, kubb = 0.11, lying = 0.22, tries = 64 }
	for k, v in pairs(MANY.RULES) do if k ~= "spot" then expect.eq(v, want[k], k) end end
	for k in pairs(want) do expect.truthy(MANY.RULES[k] ~= nil, k) end
	for k, v in pairs(MANY.RULES.spot) do expect.eq(v, spot[k], k) end
	for k in pairs(spot) do expect.truthy(MANY.RULES.spot[k] ~= nil, k) end
	expect.eq(many(bots(2)).game.closeWait, 5000)
end)

test("a landing: the view says when the next one comes and what it brings; a baton says what it blocked", function()
	local g, stood, cracked, blocked = game(), 0, 0, 0
	for _, x in ipairs(g.seen) do
		local last, by = x.last, {}
		for _, e in ipairs(x.ev) do by[e.kind] = e end
		expect.eq(x.said.at, x.a.t)
		expect.eq(last.t, x.a.t)
		expect.eq(x.said.from, last.from)
		expect.eq(x.said.cracks == true, by.crack ~= nil)
		expect.eq(x.said.out == true, x.out == "cracked")
		expect.eq(last.full ~= nil, by.crack ~= nil)
		if by.crack then
			cracked = cracked + 1
			expect.eq(last.from, by.crack.by)
			expect.eq(last.swept > 0, x.out ~= "cracked")
			expect.eq(#last.full, MANY.RULES.fieldMax)
			for _, k in ipairs(last.full) do expect.truthy(k.id and k.from and k.x and k.y) end
		else
			stood = stood + 1
			expect.eq(last.id, by.land.kubbs[1].id)
		end
	end
	for _, x in ipairs(g.batons) do
		local by = {}
		for _, e in ipairs(x.ev) do by[e.kind] = e end
		if x.last.took then
			expect.eq(x.last.blocked, by.cancel and by.cancel.n or 0)
			if x.last.blocked > 0 then blocked = blocked + 1 end
		end
	end
	expect.truthy(stood > 20 and cracked > 5 and blocked > 5, stood .. " " .. cracked .. " " .. blocked)
end)

test("when the next kubbs land, if the lane knocks nothing down", function()
	local function of(attacks, clock, landed)
		local r = many(bots(3, "pro"), 2)
		r.race.rec.A.hits, r.race.rec.A.sent = attacks, 0
		for i = 3, #attacks, 3 do r.race.rec.A.sent = r.race.rec.A.sent + attacks[i] end
		r = session.restore(r:snapshot())
		for _ = 1, landed or 0 do landB(r) end
		r:setClock(clock)
		local out = {}
		for i, x in ipairs(r:need().variant.lanes.B.next) do
			expect.eq(x.from, "A")
			out[i] = x.at .. (x.cracks and " cracks" or "") .. (x.out and " out" or "")
		end
		return table.concat(out, ", ")
	end
	expect.eq(of({}, 0), "")
	expect.eq(of({ "B", 1000, 3, "B", 12000, 2 }, 500), "1000, 6000, 11000, 16000, 21000")
	expect.eq(of({ "B", 1000, 1, "B", 12000, 1 }, 500), "1000, 12000", "none before it is due")
	-- from 45 s they come closer together
	expect.eq(of({ "B", 44000, 4 }, 44000), "44000, 49000, 52333, 55666")
	-- a full field: the next cracks it, and the rest stand on the swept one
	expect.eq(of({ "B", 1000, 8 }, 25000, 5), "26000 cracks, 31000, 36000")
end)
