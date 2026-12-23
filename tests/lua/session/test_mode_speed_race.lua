-- King Race (Speed Kubb's first game; docs/notes/races.md): two lanes at once through the
-- session API. Lanes commute (every order of the same lane actions gives one hash), a
-- refused action is applied again unchanged, near ties go to the earlier king, a player
-- who leaves or goes quiet, save and restore, rebuild from the log, and seeded races at
-- every level that always finish.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust, autothrow = tw.web.session, tw.web.json, tw.web.trust, tw.autothrow
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function race(o)
	o = o or {}
	local A = o.A or { name = "Alex", key = "m1" }
	local B = o.B or { name = "Sam", level = "beginner" }
	local cpu = {}
	if o.cpuA then cpu[#cpu + 1] = "A" end
	if o.cpuB ~= false then cpu[#cpu + 1] = "B" end
	return session.new { mode = "match", seed = o.seed or 5, start = START, variant = "speed", scene = "speedway",
		teams = { A = { name = A.name, players = { A } }, B = { name = B.name, players = { B } } }, cpu = cpu }
end

-- A person's throw in lane L at time t: the computer's choice for the set-up thrown as a
-- person's action (helpers' scriptedAction), with the race's fields.
local function personThrow(r, L, t, seed)
	local s = r.lanes[L]
	local a = scriptedAction(s, autothrow.rng(seed * 31 + s.throws), 1)
	a.lane, a.t = L, t
	return json.decode(json.encode(a))
end

-- Play a person in lane A against the computer in B: the person throws `gap` ms after each
-- result is known, the computer at its own pace; the person marks when the race needs it.
-- Returns the log [{ a, from }].
local function playPerson(r, gap, seed, leaveAt)
	local log = {}
	local function take(a, from)
		local x = r:apply(a)
		expect.truthy(x.ok, "taken: " .. tostring(x.why))
		log[#log + 1] = { a = a, from = from, h = r:hash() }
	end
	for _ = 1, 400 do
		if r.race.phase == "over" then break end
		local rec = r.race.rec.A
		local t
		local laneOpen = rec.finish == nil and rec.out == nil
		if laneOpen then t = rec.known + gap end
		if laneOpen and leaveAt and t >= leaveAt then
			for _, st in ipairs(r:cpuPlay { now = leaveAt }.steps) do log[#log + 1] = { a = st.a, from = "host", h = st.h } end
			take({ type = "variant", act = "leave", lane = "A", t = math.max(leaveAt, rec.clock) }, "m1")
			laneOpen = false
		end
		local until_ = laneOpen and math.min(t, r.race.limit) or (r.race.limit + 10000)
		for _, st in ipairs(r:cpuPlay { now = until_ }.steps) do log[#log + 1] = { a = st.a, from = "host", h = st.h } end
		if r.race.phase == "over" then break end
		if laneOpen and t <= r.race.limit then
			if r.race.decided and t > r.race.decided and rec.clock < r.race.decided then
				take({ type = "variant", act = "mark", lane = "A", t = t }, "m1")
			else
				take(personThrow(r, "A", t, seed), "m1")
			end
		elseif laneOpen then
			take({ type = "variant", act = "mark", lane = "A", t = r.race.limit }, "m1")
		end
	end
	return log
end

local function sameLanes(log)
	local by = { A = {}, B = {} }
	for _, e in ipairs(log) do
		local L = e.a.lane or "x"
		if by[L] then by[L][#by[L] + 1] = e end
	end
	return by
end

test("King Race is a game of Speed Kubb, and a race is two lanes of its own", function()
	local r = race()
	expect.eq(r.kind, "match")
	expect.eq(#r.race.lanes, 2)
	local n = r:need()
	expect.eq(n.variant.id, "speed")
	expect.eq(n.variant.game, "kingrace")
	expect.eq(n.variant.limit, 300000)
	expect.eq(n.variant.phase, "ready")
	expect.eq(n.variant.lanes.A.left, 5)
	expect.eq(n.kind, "throw")
	expect.eq(n.lane, "A")
	-- each lane has its own pieces: a throw in one leaves the other as it was
	local bBefore = r.lanes.B:snapshot()
	local x = r:apply(personThrow(r, "A", 0, 1))
	expect.truthy(x.ok, x.why)
	expect.eq(r.lanes.B:snapshot(), bBefore)
	expect.eq(r.race.rec.A.batons, 1)
	expect.truthy(r.race.rec.A.known > 0, "its result is known after it lands")
	-- a Kubb scene is refused, and a race scene for Kubb
	local ok = pcall(session.new, { mode = "match", variant = "speed", scene = "day", seed = 1, start = START })
	expect.truthy(not ok, "Park is Kubb's")
	ok = pcall(session.new, { mode = "match", scene = "speedway", seed = 1, start = START })
	expect.truthy(not ok, "the Speedway is Speed Kubb's")
end)

test("a lane's own order: late, too soon, out of step and past the limit are refused", function()
	local r = race()
	local a1 = personThrow(r, "A", 1000, 2)
	expect.truthy(r:apply(a1).ok)
	local known = r.race.rec.A.known
	local h = r:hash()
	local again = r:apply(a1)
	expect.eq(again.ok, false) -- the same action twice: out of order or out of step, never thrown twice
	local soon = personThrow(r, "A", known - 1, 2)
	expect.eq(r:apply(soon).why, "too soon")
	local late = personThrow(r, "A", 999, 2)
	late.t = 999
	expect.eq(r:apply(late).why, "out of order")
	local past = personThrow(r, "A", 300001, 2)
	expect.eq(r:apply(past).why, "past the time limit")
	expect.eq(r:apply({ type = "variant", act = "mark", lane = "Z", t = 5 }).why, "no such lane")
	expect.eq(r:hash(), h)
end)

test("seeded races at every level always finish", function()
	for _, lv in ipairs { "beginner", "club", "pro" } do
		for seed = 1, 2 do
			local r = race { seed = seed, A = { name = "Alex", level = lv }, B = { name = "Sam", level = lv }, cpuA = true }
			r:cpuPlay {}
			expect.eq(r.race.phase, "over")
			expect.eq(r:need().kind, "over")
			expect.truthy(r.race.winner == "A" or r.race.winner == "B", lv .. " has a winner")
			local w = r.race.rec[r.race.winner]
			expect.truthy(w.finish or r.race.how == "last" or r.race.how == "time", "won by a king, the last left or the time")
			expect.truthy(#r:snapshot() < 64 * 1024, "a snapshot the pitch takes")
		end
	end
end)

test("a whole race, a person against the computer", function()
	local r = race { seed = 11 }
	local log = playPerson(r, 3000, 11)
	expect.eq(r.race.phase, "over")
	local n = r:need()
	expect.eq(n.kind, "over")
	expect.truthy(n.title == "King Race" and #n.lines == 2, "the end card")
	local f = r:facts("A")
	expect.eq(f.lanes, 2)
	expect.truthy(f.batons > 0)
	expect.eq(f.won, r.race.winner == "A")
	expect.truthy(#log > 10, "a real race")
end)

test("two lanes' actions in every order give one hash", function()
	local r0 = race { seed = 21 }
	local start = r0:snapshot()
	local log = playPerson(r0, 2500, 21)
	local want = r0:hash()
	local by = sameLanes(log)
	-- random interleavings of the whole race, each lane in its own order
	local rng = autothrow.rng(99)
	for _ = 1, 6 do
		local r = session.restore(start)
		local i, j = 1, 1
		while i <= #by.A or j <= #by.B do
			local takeA = j > #by.B or (i <= #by.A and rng.next() < 0.5)
			local e = takeA and by.A[i] or by.B[j]
			if takeA then i = i + 1 else j = j + 1 end
			local x = r:apply(e.a)
			expect.truthy(x.ok, "taken in any order: " .. tostring(x.why))
		end
		expect.eq(r:hash(), want)
	end
	-- every interleaving of each lane's first three
	local pre = { A = { by.A[1].a, by.A[2].a, by.A[3].a }, B = { by.B[1].a, by.B[2].a, by.B[3].a } }
	local hashes = {}
	local function walk(r, i, j)
		if i > 3 and j > 3 then hashes[r:hash()] = true return end
		if i <= 3 then local c = session.restore(r:snapshot()); expect.truthy(c:apply(pre.A[i]).ok); walk(c, i + 1, j) end
		if j <= 3 then local c = session.restore(r:snapshot()); expect.truthy(c:apply(pre.B[j]).ok); walk(c, i, j + 1) end
	end
	walk(session.restore(start), 1, 1)
	local n = 0
	for _ in pairs(hashes) do n = n + 1 end
	expect.eq(n, 1)
end)

test("an action refused for its seq is applied again unchanged, never thrown again", function()
	local r = race { seed = 31 }
	-- both lanes throw at once; the pitch logs B's first
	local head = r:snapshot()
	local mine = personThrow(r, "A", 2800, 31)
	local client = session.restore(head)
	expect.truthy(client:apply(mine).ok)             -- applied at once: its result shows
	local laneAfter = client.lanes.A:snapshot()
	local theirs = r:cpuNext("B")
	theirs.t = 2700
	theirs = json.decode(json.encode(theirs))
	-- refused: back to the head, the other action, then its own again, the same action
	client = session.restore(head)
	expect.truthy(client:apply(theirs).ok)
	expect.truthy(client:apply(mine).ok)
	expect.eq(client.lanes.A:snapshot(), laneAfter)
	-- every other client applied the log in that order
	local other = session.restore(head)
	other:apply(theirs)
	other:apply(mine)
	expect.eq(client:hash(), other:hash())
end)

-- Drive lane L alone as fast as it may, with the computer's throws, to its end; returns
-- its actions (a person's lane: the scripted throw).
local function alone(seed, L)
	local r = race { seed = seed, cpuB = false }
	local acts = {}
	for _ = 1, 200 do
		local rec = r.race.rec[L]
		if rec.finish or rec.out then break end
		local a = personThrow(r, L, rec.known, 7)
		expect.truthy(r:apply(a).ok)
		acts[#acts + 1] = a
	end
	return acts, r.race.rec[L]
end

test("both kings within a few ms: the earlier wins, either way round", function()
	-- find a seed whose two lanes both clear the king
	local seed, A, B, fa, fb
	for s = 1, 40 do
		local ra, ea = alone(s, "A")
		local rb, eb = alone(s, "B")
		if ea.finish and eb.finish then seed, A, B, fa, fb = s, ra, rb, ea.finish, eb.finish break end
	end
	expect.truthy(seed, "a seed where both lanes finish")
	for _, gapUs in ipairs { 3000, -2000 } do
		-- shift B's whole lane so its king falls gapUs after A's
		local shift = (fa + gapUs - fb) // 1000
		local sa, sb = 0, shift
		if shift < 0 then sa, sb = -shift, 0 end
		local log = {}
		for _, a in ipairs(A) do local c = json.decode(json.encode(a)); c.t = c.t + sa; log[#log + 1] = c end
		for _, a in ipairs(B) do local c = json.decode(json.encode(a)); c.t = c.t + sb; log[#log + 1] = c end
		table.sort(log, function(x, y) if x.t ~= y.t then return x.t < y.t end return x.lane < y.lane end)
		local r = race { seed = seed, cpuB = false }
		for _, a in ipairs(log) do
			if r.race.phase ~= "over" then expect.truthy(r:apply(a).ok) end
		end
		expect.eq(r.race.phase, "over")
		local dt = r.race.rec.B.finish - r.race.rec.A.finish
		expect.truthy(math.abs(dt) < 5000, "a photo finish: " .. dt .. " us apart")
		expect.eq(r.race.winner, dt > 0 and "A" or "B")
		expect.eq(r.race.how, "king")
	end
end)

test("a player who leaves loses; one who goes quiet is closed out after the wait", function()
	local r = race { seed = 41 }
	playPerson(r, 3000, 41, 20000)
	expect.eq(r.race.phase, "over")
	expect.eq(r.race.winner, "B")
	expect.eq(r.race.rec.A.out, "left")
	expect.eq(r:facts("A").left, true)

	-- quiet: the person never throws; the computer finishes, the race waits, the host closes
	local q = race { seed = 42, B = { name = "Sam", level = "pro" } }
	local now = 0
	while not q.race.rec.B.finish and now < 300000 do now = now + 1000; q:cpuPlay { now = now } end
	expect.truthy(q.race.rec.B.finish, "the computer finished")
	expect.eq(q.race.phase, "photo")
	expect.eq(q:need().variant.phase, "photo")
	expect.eq(q:need().variant.leader, "B")
	local T = q.race.decided
	expect.eq(q:apply({ type = "variant", act = "close", t = T + 1000 }).why, "too soon")
	-- the wait is 5 s, written out: another wait is another version of the game
	expect.eq(q:closeDue(T + 4999), nil)
	expect.eq(q:apply({ type = "variant", act = "close", t = T + 4999 }).why, "too soon")
	local c = q:closeDue(T + 5000)
	expect.truthy(q:apply(c).ok)
	expect.eq(q.race.phase, "over")
	expect.eq(q.race.winner, "B")
	expect.eq(session.restore(q:snapshot(), nil, { strict = true }):hash(), q:hash(), "a closed race restores")
end)

-- A baton thrown straight at the king, as a person's (the plan solved for the king, a clean
-- hand): with the five standing, the king down early.
local function kingThrow(r, L, t, arc)
	local throw = tw.web.throw
	local s = r.lanes[L]
	local ts, k = s.ts, s.m.game.king.pose
	local q = { level = autothrow.cpuLevel("pro"), surface = s.setup.surface, law = s.setup.law, projectile = "baton",
		px = k.x, py = s.setup.lineY, tx = k.x, ty = k.y, release = arc }
	local sol = autothrow.solve(q)
	local sw = autothrow.swing(sol, autothrow.rng(1), 0, {})
	local L0 = autothrow.release(q, sol, sw, { projectile = "baton", tilt = 0, setup = s.setup })
	local c = { x = q.px, y = q.py, swivel = L0.swivel, loftDeg = L0.loft, speed = L0.speed, tumbleRate = L0.tumble,
		tilt = L0.tilt, legal = L0.legal, plan = sol, swing = sw, launch = L0, on = "king", tip = L0.tip }
	throw.showAim(ts, c)
	local launch, how = throw.cpuLaunch(ts, c)
	ts.playerX, ts.playerY = c.x, c.y
	local a = json.decode(json.encode(s:throwAction(launch, how, { back = sw.back, stop = sw.releaseAngle, verdicts = launch })))
	a.lane, a.t = L, t
	return a
end

test("an early king loses at once", function()
	local r = race { seed = 3 }
	expect.truthy(r:apply(kingThrow(r, "A", 1200, 38)).ok)
	expect.eq(r.race.rec.A.out, "early")
	expect.eq(r.race.decided, 1200)
	expect.eq(r:need().variant.events[1].kind, "earlyKing")
	-- B has not shown it got to 1.2 s: a photo until it does
	expect.eq(r.race.phase, "photo")
	r:cpuPlay { now = 1300 }
	expect.eq(r.race.phase, "over")
	expect.eq(r.race.winner, "B")
	expect.eq(r.race.how, "last")
	expect.eq(r:facts("A").earlyKing, true)
	expect.eq(r:facts("A").result, "lost")
	expect.eq(r:facts("B").result, "won")
	expect.eq(r:facts("A").vsBot, "beginner")
	expect.eq(r:facts("B").vsBot, nil)
	-- in either order: B's first throw before A's early king, or after
	local q = race { seed = 3 }
	local b = q:cpuNext("B")
	expect.truthy(q:apply(b).ok)
	expect.truthy(q:apply(kingThrow(q, "A", 1200, 38)).ok)
	local z = race { seed = 3 }
	expect.truthy(z:apply(kingThrow(z, "A", 1200, 38)).ok)
	-- the computer's throw sent before the news is still its own, though it would mark now
	expect.truthy(b.t > 1200)
	expect.eq(z:cpuNext("B").act, "mark")
	expect.truthy(z:raceCheck(b).ok, "checked in its own lane alone")
	expect.truthy(z:apply(b).ok)
	local forged = json.decode(json.encode(b))
	forged.t = forged.t + 1
	expect.eq(race { seed = 3 }:raceCheck(forged).ok, false)
	expect.eq(race { seed = 3 }:raceCheck { type = "variant", act = "mark", lane = "B", t = b.t + 1 }.ok, false)
	expect.truthy(race { seed = 3 }:raceCheck { type = "variant", act = "mark", lane = "B", t = b.t - 1 }.ok)
	expect.eq(q:hash(), z:hash())
end)

test("save and restore mid-race, and rebuild from the log", function()
	local r = race { seed = 51 }
	local start = r:snapshot()
	local log = playPerson(r, 2800, 51)
	expect.eq(r.race.phase, "over")
	-- a restore of every tenth state carries on to the same end
	local mid = race { seed = 51 }
	for i, e in ipairs(log) do
		expect.truthy(mid:apply(e.a).ok)
		if i % 10 == 0 then
			local back = session.restore(mid:snapshot(), nil, { strict = true })
			expect.eq(back:hash(), mid:hash())
			mid = back
		end
	end
	expect.eq(mid:hash(), r:hash())
	-- rebuilt from its start and log under the pitch's checks
	local entries = {}
	for i, e in ipairs(log) do entries[i] = { a = e.a, from = e.from, h = e.h } end
	-- the scripted person throws are not ones a dial makes (helpers), so the dial check is off
	local s, out = trust.rebuild { start = start, log = entries, ctx = { host = "host" }, check = false }
	expect.truthy(out.ok, "rebuilt: " .. tostring(out.why) .. " at " .. tostring(out.refusedAt or out.differsAt))
	expect.eq(out.hash, r:hash())
	expect.eq(out.over, true)
	-- someone else's lane is not theirs to throw in
	local r2 = race { seed = 52 }
	local a = personThrow(r2, "A", 0, 1)
	local why = trust.sender(r2, a, "m9", { host = "host" })
	expect.truthy(why, "a stranger's throw is refused")
	expect.eq(trust.sender(r2, a, "m1", { host = "host" }), nil)
	local cpu = r2:cpuNext("B")
	expect.eq(trust.sender(r2, cpu, "host", { host = "host" }), nil)
	local forged = json.decode(json.encode(cpu))
	forged.t = forged.t - 500
	local fr = trust.apply(r2, forged, { from = "host", ctx = { host = "host" }, check = true })
	expect.eq(fr.ok, false)
end)

test("a frame throws in the person's lane and the computer's when they are ready", function()
	local r = race { seed = 61 }
	r:setControl { lanes = { "A", "B" }, cpu = true }
	local out = r:frame { dt = 1 / 60, now = -500 }
	expect.eq(#out.actions, 0)
	expect.eq(r:need().variant.phase, "countdown")
	local sent = {}
	for f = 0, 60 * 20 do
		local o = r:frame { dt = 1 / 60, now = f * 1000 / 60 }
		for _, a in ipairs(o.actions) do sent[#sent + 1] = a end
	end
	local lanes = {}
	for _, a in ipairs(sent) do lanes[a.lane] = true end
	expect.truthy(lanes.B, "the computer threw by itself")
	-- every action it sent, applied by another client in that order, gives its hash
	local other = race { seed = 61 }
	for _, a in ipairs(sent) do expect.truthy(other:apply(a).ok) end
	expect.eq(other:hash(), r:hash())
end)

-- Two people on a shared pitch, each throwing on the dial on their own client at the same time,
-- each applying the other's actions under the pitch's checks; then the replay and the facts.
test("two people race on a shared pitch, both throwing at once, and it replays", function()
	import "pitch/api"
	local lobby = tw.shared.lobby
	local function member(id, name)
		return { id = id, me = { name = name, level = "pro", engine = tw.engine.version, features = lobby.features() } }
	end
	local MEMBERS = { member("m1", "Alex"), member("m2", "Sam") }
	local d = lobby.setPitch(nil, { variant = "speed" })
	d = lobby.joinTeam(lobby.joinTeam(d, "m1", "A"), "m2", "B")
	local lu = lobby.lineup(d, MEMBERS)
	local setup = json.decode(json.encode(lobby.matchOptions(d, lu, 4242, START)))
	local a = session.newFromSetup(setup)
	local start = a:snapshot()
	local b = session.restore(start, nil, { strict = true, names = "check" })
	a:setControl { lanes = { "A" }, cpu = true }
	b:setControl { lanes = { "B" }, cpu = false }
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2" } }
	local clients = { { s = a, id = "m1", L = "A", arms = nil, n = 0 }, { s = b, id = "m2", L = "B", arms = nil, n = 0 } }
	-- the dial's arm for one throw at the plan's power, short now and then so some miss
	local function armsFor(s, short)
		local sol = s.ts.sol
		local back = (sol.powerLo + sol.powerHi) / 2 * (short and 0.7 or 1)
		local arms = { 0, -5 }
		local function sweep(from, to, dps)
			local step = (to > from and 1 or -1) * dps / 60
			local x = from
			while x ~= to do
				x = x + step
				if (step > 0 and x > to) or (step < 0 and x < to) then x = to end
				arms[#arms + 1] = x
			end
		end
		sweep(-5, -back, 400)
		sweep(-back, sol.release, 2400)
		for _ = 1, 8 do arms[#arms + 1] = sol.release end
		return arms
	end
	local log = {}
	local frame = 0
	while a.race.phase ~= "over" and frame < 60 * 320 do
		frame = frame + 1
		local now = math.floor(frame * 1000 / 60)
		for k, c in ipairs(clients) do
			local o = c.other or clients[3 - k]
			local need = c.s:need()
			local arm
			if need.kind == "throw" and now >= c.s.race.rec[c.L].known then
				-- not the third: that one is at the middle kubb, where short is the king
				if not c.arms then c.n = c.n + 1; c.arms, c.at = armsFor(c.s, c.n % 4 == 2), 1 end
				arm = c.arms[c.at]
				c.at = math.min(c.at + 1, #c.arms)
			end
			local out = c.s:frame { dt = 1 / 60, now = now, arm = arm }
			for _, act in ipairs(out.actions) do
				if act.type == "throw" and act.lane == c.L then c.arms = nil end
				act = json.decode(json.encode(act))
				local t = trust.apply(o.s, act, { from = c.id, ctx = ctx, check = true })
				expect.truthy(t.ok, "the other client takes it: " .. tostring(t.why))
				log[#log + 1] = { a = act, from = c.id }
			end
		end
		expect.eq(a:hash(), b:hash())
	end
	expect.eq(a.race.phase, "over")
	expect.eq(b.race.phase, "over")
	local over = a:need()
	expect.eq(over.kind, "over")
	expect.truthy(a.race.rec.A.batons > 3 and a.race.rec.B.batons > 3, "both threw")
	-- the pitch's log order replays to the same end, checked, and gives each seat its facts
	local snap = a:snapshot()
	local r = tw.web.replay.new { start = start, log = log, names = "check", checkCpu = true, checkThrows = true }
	local info = r:finish()
	expect.truthy(info.over and not info.differs and not info.forged and not info.outOfBounds, "the replay agrees")
	expect.eq(r.s:hash(), a:hash())
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = snap, verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.winner, a.race.winner)
	expect.eq(f.seats.A.won, a.race.winner == "A")
	expect.eq(f.seats.A.result, a.race.winner == "A" and "won" or (a.race.winner and "lost" or "tied"))
	expect.eq(f.seats.A.resigned, false)
	expect.eq(f.seats.A.vsBot, nil, "two people")
	expect.truthy(f.seats.B.batons > 0)
	expect.eq(f.stamped, nil, "no stamps, no word on them")
	-- stamped: each entry's ts a little after its t since GO, the start's stamp given
	local started = 1700000000000
	local go = started + 3000
	local stampedLog = {}
	for i, e in ipairs(log) do stampedLog[i] = { a = e.a, from = e.from, ts = go + (e.a.t or 0) + 150 } end
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.stamped, true)
	-- one stamp missing: no verdict on the stamps
	stampedLog[2] = { a = log[2].a, from = log[2].from }
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started }
	expect.eq(f.stamped, nil)
	-- a throw backdated past its trip
	stampedLog[2] = { a = log[2].a, from = log[2].from, ts = go + (log[2].a.t or 0) + 9000 }
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started }
	expect.eq(f.ok, false)
	expect.eq(f.step, "stamps")
	-- (4.0.8) with lateness: reported, not refused; the check holds its own limits
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started,
		lateness = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.stamped, nil, "not proven: a throw over the allowance")
	local L2 = log[2].a.lane
	expect.eq(f.late[L2].most, 9000)
	expect.eq(f.late[L2].over, 1)
	local other = L2 == "A" and "B" or "A"
	expect.eq(f.late[other].most, 150)
	expect.eq(f.late[other].over, 0)
	-- the scripted race is a dead heat: A's last throw a minute late, the heat no longer holds
	expect.eq(a.race.how, "dead heat")
	local lastA
	for i, e in ipairs(log) do if e.a.lane == "A" and e.a.type == "throw" then lastA = i end end
	for i, e in ipairs(log) do stampedLog[i] = { a = e.a, from = e.from, ts = go + (e.a.t or 0) + 150 } end
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started,
		lateness = true }
	expect.eq(f.sameWinner, true, "nothing late, the same result")
	expect.eq(f.stamped, true)
	stampedLog[lastA].ts = go + log[lastA].a.t + 60000
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started,
		lateness = true }
	expect.truthy(f.ok)
	expect.eq(f.late.A.last, 60000)
	expect.eq(f.sameWinner, false, "a minute late: the heat was not dead")
	-- a close stamped late is no proof either, though only reported
	for i, e in ipairs(log) do stampedLog[i] = { a = e.a, from = e.from, ts = go + (e.a.t or 0) + 150 } end
	local closeLog = { { a = { type = "variant", act = "close", t = 20000 }, ts = go + 20000 + 10000 } }
	local why, all = a:stampsProblem(closeLog, started, true)
	expect.eq(why, nil, "reported, not refused")
	expect.eq(all, false, "an overdue close: not proven")
	expect.eq(a:stampsProblem(closeLog, started), tw.speedRace.OLDER, "refused without report")
	stampedLog[lastA].ts = go + log[lastA].a.t + 60000
	-- without lateness the same log is refused, as before
	f = tw.web.badgefacts.ofMode { start = start, log = stampedLog, snap = snap, verify = true, started = started }
	expect.eq(f.step, "stamps")

	-- (4.0.15) the same race with B's throws 200 ms later: A wins it, unless A's line was that much slower
	local x = session.restore(start)
	local close = {}
	for i, e in ipairs(log) do
		local act = json.decode(json.encode(e.a))
		if act.lane == "B" and act.t then act.t = act.t + 200 end
		expect.truthy(x:apply(act).ok)
		close[i] = { a = act, from = e.from }
	end
	expect.eq(x.race.winner, "A")
	local function judged(lineA, lineB)
		for _, e in ipairs(close) do e.ts = go + (e.a.t or 0) + (e.a.lane == "A" and lineA or lineB) end
		return tw.web.badgefacts.ofMode { start = start, log = close, snap = x:snapshot(), verify = true, started = started,
			lateness = true }
	end
	for _, line in ipairs { { 0, 0 }, { 150, 0 }, { 850, 800 }, { 0, 850 } } do
		f = judged(line[1], line[2])
		expect.truthy(f.ok, tostring(f.why or f.step))
		expect.eq(f.tooClose, false)
		expect.eq(f.winner, "A")
		expect.eq(f.seats.A.result, "won")
	end
	f = judged(250, 0)
	expect.eq(f.tooClose, true)
	expect.eq(f.winner, nil)
	expect.eq(f.how, "too-close")
	for _, L in ipairs { "A", "B" } do
		expect.eq(f.seats[L].result, "tied")
		expect.eq(f.seats[L].won, false)
		expect.eq(f.seats[L].how, "too-close")
	end
end)

test("too close to call: the finishes, who went out last, and the limit", function()
	local r = tw.speedRace.new(tw.modes.get("speed").kingrace, { mode = "match", variant = "speed", scene = "speedway",
		seed = 9, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = "Sam", players = { { name = "Sam" } } } } })
	local A, B = r.race.rec.A, r.race.rec.B
	local function is(a, b) return r:tooCloseLate({ A = a and { last = a }, B = b and { last = b } }) end
	A.finish, A.clock, B.finish, B.clock = 20000000, 20000, 20100000, 20000
	r:_decide()
	expect.eq(r.race.how, "king")
	expect.eq(is(90, 0), false)
	expect.eq(is(100, 0), true, "they reached the pitch together")
	expect.eq(is(850, 800), false, "both as slow")
	expect.eq(is(0, 900), false, "the one behind was slow")
	expect.eq(is(900, nil), false, "the computer has no line")
	-- the other never finished: nothing of theirs came first
	B.finish, B.clock = nil, 20100
	r:_decide()
	expect.eq(r.race.winner, "A")
	expect.eq(is(3000, 0), false)
	-- both out: the later out wins
	A.finish, A.out, A.outAt, B.out, B.outAt = nil, "early", 5000, "early", 4900
	r:_decide()
	expect.eq(r.race.how, "out")
	expect.eq(r.race.winner, "A")
	expect.eq(is(0, 99), false)
	expect.eq(is(0, 100), true)
	-- the limit: a kubb that fell in time and was heard of after it
	local limit = r.race.limit
	A.out, A.outAt, B.out, B.outAt = nil, nil, nil, nil
	A.splits, A.down, A.clock = { 9000, limit - 100 }, 2, limit
	B.splits, B.down, B.clock = { 9500 }, 1, limit
	r:_decide()
	expect.eq(r.race.how, "time")
	expect.eq(r.race.winner, "A")
	expect.eq(is(100, 0), false)
	expect.eq(is(101, 0), false, "one each, and A's first")
	B.splits, B.down = { 9000, limit - 50 }, 2
	r:_decide()
	expect.eq(r.race.winner, "A")
	expect.eq(is(40, 0), false)
	expect.eq(is(60, 0), true)
	-- the one still in at the end wins with no kubb down: one who went out is behind them, however slow the lines
	A.splits, A.down = {}, 0
	B.splits, B.down, B.out, B.outAt = {}, 0, "early", 5000
	r.race.closed = true
	r:_decide()
	expect.eq(r.race.how, "time")
	expect.eq(r.race.winner, "A")
	expect.eq(is(0, 0), false)
	expect.eq(is(900, 0), false)
end)

test("the winner with each finish moved back by its last throw's lateness past 2 s", function()
	local r = tw.speedRace.new(tw.modes.get("speed").kingrace, { mode = "match", variant = "speed", scene = "speedway",
		seed = 9, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = "Sam", players = { { name = "Sam" } } } },
		variantOptions = { players = { { name = "Alex" }, { name = "Sam" }, { name = "Kim" } } } })
	local rs = r.race
	rs.rec.A.finish, rs.rec.A.clock = 100000 * 1000, 100000
	rs.rec.B.finish, rs.rec.B.clock = 104000 * 1000, 104000
	rs.rec.C.out, rs.rec.C.outAt, rs.rec.C.clock = "early", 20000, 20000
	r:_decide()
	expect.eq(rs.winner, "A")
	expect.eq(r:sameWinnerLate({}), true, "nothing late")
	expect.eq(r:sameWinnerLate({ A = { last = 5000 } }), true, "3 s added: 103 s still beats 104 s")
	expect.eq(r:sameWinnerLate({ A = { last = 6000 } }), false, "4 s added: 104 s against 104 s")
	expect.eq(r:sameWinnerLate({ A = { last = 9000 }, B = { last = 7000 } }), true, "both moved: 107 s against 109 s")
	expect.eq(r:sameWinnerLate({ C = { last = 60000 } }), true, "an out lane's lateness moves nothing")
	-- a photo finish inside one millisecond holds, in microseconds as it was ranked
	rs.rec.A.finish, rs.rec.B.finish = 100000100, 100000900
	r:_decide()
	expect.eq(rs.winner, "A")
	expect.eq(r:sameWinnerLate({}), true, "nothing late")
	expect.eq(r:sameWinnerLate({ A = { last = 2000 }, B = { last = 2000 } }), true, "late, but none past 2 s")
	-- a dead heat moved together stays one; an out lane's lateness moves no finish
	rs.rec.B.finish = rs.rec.A.finish
	r:_decide()
	expect.eq(rs.winner, nil, "a dead heat")
	expect.eq(r:sameWinnerLate({ A = { last = 5000 }, B = { last = 5000 } }), true, "both 3 s: still a dead heat")
	expect.eq(r:sameWinnerLate({ C = { last = 60000 } }), true, "only the out lane was late")
	expect.eq(r:sameWinnerLate({ A = { last = 5000 } }), false, "one of them 3 s: no longer a heat")
	rs.rec.B.finish, rs.rec.B.clock = 104000 * 1000, 104000
	r:_decide()
	-- a rival still racing when it was decided could have finished in the time added
	rs.rec.B.finish, rs.rec.B.clock = nil, 101000
	r:_decide()
	expect.eq(rs.winner, "A")
	expect.eq(r:sameWinnerLate({ A = { last = 2500 } }), true, "0.5 s added: B had played past 100.5 s")
	expect.eq(r:sameWinnerLate({ A = { last = 4000 } }), false, "2 s added: B was still racing at 101 s")
end)

test("a lane that finished is not out: one still racing beside it can still win", function()
	local r = tw.speedRace.new(tw.modes.get("speed").kingrace, { mode = "match", variant = "speed", scene = "speedway",
		seed = 9, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = "Sam", players = { { name = "Sam" } } } },
		variantOptions = { players = { { name = "Alex" }, { name = "Sam" }, { name = "Kim" } } } })
	local rs = r.race
	expect.eq(#rs.lanes, 3)
	rs.rec.A.finish, rs.rec.A.clock = 100000 * 1000, 100000
	rs.rec.B.out, rs.rec.B.outAt, rs.rec.B.clock = "early", 20000, 20000
	rs.rec.C.clock = 30000
	r:_decide()
	expect.eq(rs.decided, 100000, "A's finish decides, not B's going out")
	expect.eq(rs.phase, "photo")
	rs.rec.C.out, rs.rec.C.outAt = "early", 40000
	r:_decide()
	expect.eq(rs.phase, "over")
	expect.eq(rs.winner, "A")
end)

test("a host who may act for every lane throws in its own", function()
	local r = race { A = { name = "Alex", key = "m1" }, B = { name = "Sam", key = "m2" }, cpuB = false }
	r:setControl { sides = { "A", "B" }, cpu = true, me = "m2" }
	expect.eq(r.mine, "B")
	r:setControl { sides = { "A", "B" }, cpu = true, lane = "A" }
	expect.eq(r.mine, "A")
	r:setControl { sides = { "A", "B" }, cpu = true }
	expect.eq(r.mine, "A", "no word of its own: the first person's lane")
end)

test("a sliced throw is recorded when its job finishes", function()
	local function play(slice)
		local r = race { seed = 77 }
		r:setControl { lanes = { "A" }, cpu = true }
		-- (4.0.6) no close is even looked for while a sliced throw is in flight
		local closeDue = r.closeDue
		r.closeDue = function(self, now)
			expect.truthy(not self.slicing, "a close looked for during a sliced throw")
			return closeDue(self, now)
		end
		local other = race { seed = 77 }
		local arms, at, n, done = nil, 1, 0, 0
		for f = 1, 60 * 60 do
			local now = math.floor(f * 1000 / 60)
			local arm
			if not r.slicing and r:need().kind == "throw" and now >= r.race.rec.A.known then
				if not arms then
					local sol = r.lanes.A.ts.sol
					local back = (sol.powerLo + sol.powerHi) / 2
					arms, at = { 0, -5 }, 1
					for x = -5, -back, -400 / 60 do arms[#arms + 1] = x end
					for x = -back, sol.release, 2400 / 60 do arms[#arms + 1] = x end
					for _ = 1, 8 do arms[#arms + 1] = sol.release end
				end
				arm = arms[at]; at = math.min(at + 1, #arms)
			end
			local out = r:frame { dt = 1 / 60, now = now, arm = arm, slice = slice or nil }
			local slicedAt
			for i, a in ipairs(out.actions) do
				if a.lane == "A" and a.type == "throw" then arms = nil; n = n + 1 end
				expect.truthy(other:apply(json.decode(json.encode(a))).ok)
				-- (4.0.6) each action's own hash; a sliced throw's comes with its job's result
				if out.later and a.lane == "A" and a.type == "throw" then
					expect.eq(out.hashes[i], false, "a sliced throw has no hash yet")
					slicedAt = i
				else
					expect.eq(out.hashes[i], other:hash(), "action " .. i .. "'s hash")
				end
			end
			if out.later then
				expect.truthy(slicedAt, "the sliced throw is among the actions")
				expect.truthy(r.slicing, "no second throw while the first is in flight")
				local res = out.later()
				done = done + 1
				expect.truthy(res.need and res.recording)
				expect.eq(res.hash, other:hash(), "the job's result carries the throw's hash")
			end
			if n >= 3 and not r.slicing then break end
		end
		expect.truthy(n >= 3, "threw on the dial")
		expect.eq(r:hash(), other:hash())
		if slice then expect.eq(done, n) end
		return r:hash()
	end
	expect.eq(play(true), play(false), "sliced or not, one race")
end)

test("everyone races on the Standard throw, whatever their own level", function()
	local r = race { A = { name = "Alex", key = "m1", throw = "hard" }, B = { name = "Sam", key = "m2", throw = "easy" }, cpuB = false }
	for _, L in ipairs { "A", "B" } do
		expect.eq(r.lanes[L].opts.teams.A.players[1].throw, nil, L .. " throws on Standard")
	end
	expect.eq(r:hash(), race { A = { name = "Alex", key = "m1" }, B = { name = "Sam", key = "m2" }, cpuB = false }:hash())
	expect.eq(tw.modes.get("speed", "kingrace").throwLevels[1], "standard")
end)

-- A snapshot can come from anyone: the race's own table is held to exact keys, types and
-- words, its result to its records and its records to its lanes; a start must be one a
-- new race makes; and only a lane's own player, or the host for the computer and the close,
-- may act.
test("a forged race is refused: its snapshot, its start and its senders", function()
	local r = race { seed = 31, A = { name = "Alex", key = "m1" }, B = { name = "Sam", key = "m2" }, cpuB = false }
	local start = r:snapshot()
	expect.truthy(session.startCheck(start))
	r:setControl { lanes = { "A", "B" }, cpu = true }
	r:apply(personThrow(r, "A", 2000, 1))
	r:apply(personThrow(r, "B", 2100, 2))
	local mid = r:snapshot()
	expect.eq(session.restore(mid, nil, { strict = true, names = "check" }):hash(), r:hash())
	local function refused(fn, words)
		local d = json.decode(mid)
		fn(d)
		local ok, err = pcall(session.restore, json.encode(d), nil, { strict = true })
		expect.eq(ok, false, words)
		expect.truthy(tostring(err):find(words, 1, true), tostring(err))
	end
	refused(function(d) d.note = "hi" end, "unknown field")
	refused(function(d) d.race.note = "hi" end, "unknown field")
	refused(function(d) d.race.rec.A.coach = "Alex" end, "unknown field")
	refused(function(d) d.race.winner = "Alex" end, "winner")
	refused(function(d) d.race.how = "Alex" end, "how")
	refused(function(d) d.race.phase, d.race.winner, d.race.how = "over", "A", "king" end, "result is not its records'")
	refused(function(d) d.race.rec.A.finish, d.race.rec.A.time = 2000000, 2000 end, "finish is not its lane's")
	refused(function(d) d.race.rec.B.batons = 0 end, "not its lane's")
	refused(function(d) d.race.rec.B.down = 5 end, "not its lane's")
	refused(function(d) d.race.limit = 9000000 end, "time limit")
	refused(function(d) d.race.rec.A.clock = "soon" end, "is not a int")
	refused(function(d) d.throws = 9 end, "throws")
	refused(function(d) d.opts.game = "other" end, "")
	-- a forged start: a finished race given as a start
	local d = json.decode(start)
	d.race.rec.A.finish, d.race.rec.A.time = 1000, 1
	local ok = session.startCheck(json.encode(d))
	expect.eq(ok, false, "a start is what a new race makes")
	local okR, errR = pcall(trust.rebuild, { start = json.encode(d), log = {}, ctx = { host = "m1" }, check = true })
	expect.eq(okR, false, "rebuild refuses the forged start")
	expect.truthy(tostring(errR):find("not a start", 1, true))
	-- senders
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2", "w9" } }
	local b = session.restore(mid, nil, { strict = true })
	b:setControl { lanes = { "B" }, cpu = false }
	local function sends(a, from) return trust.apply(b, json.decode(json.encode(a)), { from = from, ctx = ctx, check = false }) end
	local aNext = personThrow(b, "A", 4000, 3)
	expect.eq(sends(aNext, "w9").ok, false, "a watcher")
	expect.eq(sends(aNext, "m2").ok, false, "another member's lane")
	expect.eq(sends({ type = "variant", act = "close", t = 6000 }, "m2").ok, false, "the close is the host's")
	expect.truthy(sends(aNext, "m1").ok, "its own player")
end)

test("the view a client draws from: counts, pace and each lane's last throw", function()
	local r = race { seed = 12 }
	local v = r:need().variant
	expect.eq(v.kubbs, 5)
	expect.eq(v.known, 500)
	expect.eq(v.countdown, 3000)
	local due = v.lanes.B.nextAt
	expect.truthy(due and due > 0, "the computer's next throw is due")
	expect.eq(r:cpuNext("B").t, due)
	local steps = r:cpuPlay { now = due }.steps
	expect.eq(#steps, 1)
	v = r:need().variant
	expect.eq(v.lanes.B.last.t, due)
	expect.truthy(type(v.lanes.B.last.down) == "table")
	expect.truthy(v.lanes.B.nextAt > due)
	local res = race { seed = 12 }:apply(steps[1].a)
	expect.eq(res.lane, "B", "another lane's result says whose it is")
end)

test("a resign names its lane, a mark moves the clock, and nothing comes after a close", function()
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2", "w9" } }
	local a = race { cpuB = false, B = { name = "Sam", key = "m2" } }
	a:setControl { lanes = { "A" } }
	local r = trust.apply(a, { type = "resign" }, { from = "m2", ctx = ctx, check = true })
	expect.eq(r.ok, false)
	expect.eq(a:apply { type = "resign" }.why, "a resign names its lane")
	expect.eq(a.race.rec.A.out, nil)
	expect.truthy(trust.apply(a, { type = "resign", side = "B" }, { from = "m2", ctx = ctx, check = true }).ok)
	expect.eq(a.race.rec.B.out, "left")
	expect.eq(a:facts("B").resigned, true)
	expect.eq(a:facts("A").resigned, false)
	-- marks
	local m = race { cpuB = false, B = { name = "Sam", key = "m2" } }
	expect.truthy(m:apply { type = "variant", act = "mark", lane = "A", t = 5 }.ok)
	expect.eq(m:apply { type = "variant", act = "mark", lane = "A", t = 5 }.why, "a mark moves the clock")
	-- after a close: B's earlier throws come late and are refused, the result stays
	local q = race { seed = 42, B = { name = "Sam", level = "pro" } }
	local now = 0
	while not q.race.rec.B.finish and now < 300000 do now = now + 1000; q:cpuPlay { now = now } end
	local c = q:closeDue(q.race.decided + q.game.closeWait)
	expect.truthy(q:apply(c).ok)
	expect.eq(q.race.winner, "B")
	expect.eq(q:apply(personThrow(q, "A", 1000, 1)).why, "the race is closed")
	expect.eq(q:apply { type = "variant", act = "mark", lane = "A", t = 2000 }.why, "the race is closed")
	expect.eq(q.race.winner, "B")
	-- frame throws nothing once it is over
	q:setControl { lanes = { "A" }, cpu = true }
	expect.eq(#q:frame { dt = 1 / 60, now = 400000, arm = 0 }.actions, 0)
	-- the host's close is held to its stamp
	local sp = tw.speedRace.stampProblem
	expect.eq(sp({ type = "variant", act = "close", t = 105000 }, 100100, 0), "a close later than its message")
	expect.eq(sp({ type = "variant", act = "close", t = 101000 }, 100100, 0), nil)
end)

test("a race's own options name only its lanes' players", function()
	local r = tw.speedRace.new(tw.modes.get("speed").kingrace, { mode = "match", variant = "speed", scene = "speedway",
		seed = 9, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = "Sam", players = { { name = "Sam" } } } },
		variantOptions = { players = { { name = "Alex" }, { name = "Sam" }, { name = "Kim" } } } })
	local d = json.decode(r:snapshot())
	d.opts.variantOptions.players[3].name = "Somebody Else"
	local rep = tw.web.namecheck.snapshot(json.encode(d))
	local found = false
	for _, x in ipairs(rep.refused or {}) do if x.why == "not a lane's name" then found = true end end
	expect.truthy(found, "a name in variantOptions.players no lane has")
end)

test("nobody puts the computer out, and the api reads the lane's last throw", function()
	local ctx = { host = "m1", teams = { A = { "m1" } }, connected = { "m1", "w9" } }
	local r = race { seed = 8 }
	r:setControl { lanes = { "A" }, cpu = true }
	for _, a in ipairs { { type = "variant", act = "leave", lane = "B", t = 0 }, { type = "resign", side = "B" } } do
		for _, from in ipairs { "w9", "m1" } do
			local x = trust.apply(r, json.decode(json.encode(a)), { from = from, ctx = ctx, check = true })
			expect.eq(x.ok, false, a.type .. " from " .. from)
		end
	end
	expect.eq(r.race.rec.B.out, nil)
	expect.eq(r.recording, nil)
	expect.truthy(r:apply(personThrow(r, "A", 500, 4)).ok)
	expect.truthy(r.recording and r.recording == r.lanes.A.recording, "the local lane's recording")
	expect.eq(r.m, nil, "a race still has no match of its own")
end)

test("a sliced job keeps the race's view; late computer actions keep their stamps; default sides", function()
	local r = race { seed = 51, cpuA = true, A = { level = "club" }, B = { level = "beginner" } }
	expect.eq(json.encode(r:copyView()), json.encode(r:view()))
	expect.truthy(r:copyView().lanes or (r:copyView().variant and r:copyView().variant.lanes), "the race's lanes, not one lane's")
	-- the computer in both lanes, lane B's actions all sent 10 s after their time
	local start = r:snapshot()
	local log = {}
	for _, st in ipairs(r:cpuPlay {}.steps) do log[#log + 1] = { a = st.a, from = "m1" } end
	expect.eq(r.race.phase, "over")
	local started = 1700000000000
	local go = started + 3000
	local stamped = {}
	for i, e in ipairs(log) do
		local late = e.a.lane == "B" and 10000 or 150
		stamped[i] = { a = e.a, from = e.from, ts = go + (e.a.t or 0) + late }
	end
	local f = tw.web.badgefacts.ofMode { start = start, log = stamped, snap = r:snapshot(), verify = true, started = started }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.stamped, true)
	-- a race that lists its players keeps newMatch's default sides, and the name check takes them
	local q = session.new { mode = "match", variant = "speed", seed = 3, start = START,
		variantOptions = { players = { { name = "Alex" }, { name = "Sam" }, { name = "Kim" } } } }
	local rep = tw.web.namecheck.snapshot(q:snapshot())
	for _, x in ipairs(rep.refused or {}) do expect.truthy(x.why ~= "not a lane's name", tostring(x.text)) end
end)

test("modeFacts answers for every lane, and projection reads the lane's frame", function()
	local q = session.new { mode = "match", variant = "speed", seed = 4, start = START,
		variantOptions = { players = { { name = "Alex", cpu = true, level = "pro" }, { name = "Sam", cpu = true },
			{ name = "Kim", cpu = true, level = "beginner" } } } }
	local start = q:snapshot()
	local log = {}
	for _, st in ipairs(q:cpuPlay {}.steps) do log[#log + 1] = { a = st.a, from = "m1" } end
	expect.eq(q.race.phase, "over")
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = q:snapshot() }
	expect.truthy(f.ok, tostring(f.why or f.step))
	for _, L in ipairs { "A", "B", "C" } do expect.truthy(f.seats[L] and f.seats[L].result, L .. " has its facts") end
	expect.eq(f.seats[f.winner].result, "won")
	local r = race { seed = 2 }
	expect.eq(r.frameSide, r.lanes.A.frameSide)
	expect.eq(r.recSide, r.lanes.A.recSide)
end)

test("the pitch lets a lane's own player throw, every lane turns with the view, and a checked restore checks the race's names", function()
	import "pitch/api"
	local seats, wide = tw.shared.seats, tw.web.wide
	-- the computer on side A, a member on B: B's own need is B's to throw
	local r = race { cpuA = true, A = { level = "club" }, cpuB = false, B = { name = "Sam", key = "m2" } }
	r:setControl { lanes = { "B" }, cpu = false }
	local need = json.decode(json.encode(r:need()))
	expect.eq(need.kind, "throw")
	expect.eq(need.lane, "B")
	local ctx = { host = "m1", cpu = "A", teams = { A = {}, B = { "m2" } }, connected = { "m1", "m2" } }
	expect.eq(table.concat(seats.actorsFor(need, ctx), ","), "m2")
	expect.truthy(seats.mayAct(need, ctx, "m2"))
	expect.eq(seats.shownActor(need, ctx), "m2", "shown as the member's, not the computer's")
	-- the other lanes' pieces turn with the local lane's
	local v = r:view()
	local other = v.lanes.A.items
	local turned = wide.toSide(json.decode(json.encode(v)), "B", "A", "A", nil)
	expect.eq(json.encode(turned.lanes.A.items), json.encode(wide.items("B", other)))
	expect.truthy(json.encode(turned.lanes.A.items) ~= json.encode(other))
	-- the view it was given is left as it was (the api hands one view to several calls)
	local kept = json.decode(json.encode(v))
	local before = json.encode(kept.lanes)
	for _ = 1, 3 do
		local top = {}
		for k, x in pairs(kept) do top[k] = x end
		local t2 = wide.toSide(top, "B", "A", "A", nil)
		expect.eq(json.encode(t2.lanes.A.items), json.encode(wide.items("B", other)))
	end
	expect.eq(json.encode(kept.lanes), before)
	-- a name the race's own options carry and no lane has is refused by a checked restore
	local q = session.new { mode = "match", variant = "speed", seed = 3, start = START,
		variantOptions = { players = { { name = "Alex", key = "m1" }, { name = "Sam", key = "m2" }, { name = "Kim", key = "m3" } } } }
	local fine, why = pcall(session.restore, q:snapshot(), nil, { names = "check" })
	expect.truthy(fine, tostring(why))
	local d = json.decode(q:snapshot())
	d.opts.teams.A.name = "Someone Else"
	local ok, err = pcall(session.restore, json.encode(d), nil, { names = "check" })
	expect.eq(ok, false)
	expect.truthy(tostring(err):find("opts.teams.A.name", 1, true), tostring(err))
end)

test("drawing another lane's throw from the far end fits the camera to that lane", function()
	local projection = tw.web.projection
	local r = race { seed = 6 }
	r:setControl { lanes = { "A" }, cpu = true }
	local due = r:need().variant.lanes.B.nextAt
	r:cpuPlay { now = due }
	expect.eq(r.lanes.A.recording, nil, "the local player has not thrown")
	expect.truthy(r.lanes.B.recording, "the computer has")
	projection.setView { side = "B" }
	local ok, out = pcall(function() return projection.out(r, nil, "showAt", r:showAt(400, "B")) end)
	projection.setView {}
	expect.truthy(ok, tostring(out))
	expect.eq(out.lane, "B")
	expect.truthy(out.camera, "a camera fitted to lane B's throw")
end)

test("the api checks a race's throw in its lane and renames a race's start", function()
	local api = tw.web.api
	local r = race { seed = 14, A = { name = "Alex", key = "m1" } }
	local a = personThrow(r, "A", 1000, 2)
	expect.truthy(r:checkThrow(a).why ~= "no throw set up")
	local late = json.decode(json.encode(a)); late.seq = 5
	expect.eq(r:checkThrow(late).why, "out of step")
	local start = r:snapshot()
	local renamed = session.renameStart(start, { A = "Robin" })
	local ids = session.renameIds(start, renamed)
	local n = 0
	for _ in pairs(ids) do n = n + 1 end
	expect.truthy(n >= 1, "the lanes' players are mapped")
	expect.eq(session.restore(renamed).lanes.A.opts.teams.A.name, "Robin")
end)

test("a finish is timed when the king is struck, not when the baton first hits debris", function()
	local r = race { seed = 3 }
	local s = r.lanes.A
	-- what resolved reads from a throw: the king's own first touch, apart from the baton's first hit
	local fake = { firstContact = { t = 0.40 }, firstHit = { t = 0.45 }, time = 3.0,
		bodies = { king = { touchT = 0.61 } } }
	tw.modes.hook(s.m.game, "resolved")(s.m, fake)
	expect.eq(s.m.raceLast.king, 0.61)
	expect.eq(s.m.raceLast.hit, 0.45)
	-- the race's finish uses the king's time
	local saved = r.game.result
	r.game.result = function() return "finish" end
	local before = r:_beforeThrow("A")
	r:_record("A", 10000, before)
	r.game.result = saved
	expect.eq(r.race.rec.A.finish, 10000 * 1000 + 610000)
	expect.eq(r.race.rec.A.time, 10610)
end)

test("a race that lists its racers renames them by lane", function()
	local q = session.new { mode = "match", variant = "speed", seed = 3, start = START,
		variantOptions = { players = { { name = "Alex", key = "m1" }, { name = "Sam", key = "m2" }, { name = "Kim", key = "m3" } } } }
	local start = q:snapshot()
	local renamed = session.renameStart(start, { C = "Robin" })
	local r = session.restore(renamed, nil, { strict = true, names = "check" })
	expect.eq(r.lanes.C.opts.teams.A.players[1].name, "Robin")
	expect.eq(r.lanes.A.opts.teams.A.players[1].name, "Alex", "the others keep theirs")
	local ids = session.renameIds(start, renamed)
	local n = 0
	for _ in pairs(ids) do n = n + 1 end
	expect.truthy(n >= 3)
	expect.eq(pcall(session.renameStart, start, { E = "Nobody" }), false, "no racer in lane E")
	-- a race from the two sides renames as a match does
	local two = race { seed = 4, A = { name = "Alex", key = "m1" } }
	expect.eq(session.restore(session.renameStart(two:snapshot(), { A = "Robin" })).lanes.A.opts.teams.A.name, "Robin")
end)

-- JSON as a browser writes it back: a whole float is an integer (22.0 becomes 22).
local function viaJs(v)
	if type(v) == "number" then return math.tointeger(v) or v end
	if type(v) ~= "table" or json.isNull(v) then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = viaJs(x) end
	return setmetatable(out, getmetatable(v))
end

test("a computer lane's actions pass after a trip through JavaScript (22.0 comes back as 22)", function()
	local r = race { seed = 4, cpuA = true, A = { level = "club" }, B = { level = "beginner" } }
	local start = r:snapshot()
	local log = {}
	local steps = r:cpuPlay {}.steps
	for _, st in ipairs(steps) do log[#log + 1] = { a = viaJs(json.decode(json.encode(st.a))), from = "m1" } end
	expect.eq(r.race.phase, "over")
	local whole = false
	for i, e in ipairs(log) do
		if json.encode(e.a) ~= json.encode(steps[i].a) then whole = true end
	end
	-- the live check, another browser taking the host's computer throws
	local other = session.restore(start)
	other:setControl { lanes = {}, cpu = false }
	local ctx = { host = "m1", teams = { A = {}, B = {} }, connected = { "m1", "m2" } }
	for i, e in ipairs(log) do
		local x = trust.apply(other, e.a, { from = "m1", ctx = ctx, check = true })
		expect.truthy(x.ok, "action " .. i .. ": " .. tostring(x.why))
	end
	expect.eq(other:hash(), r:hash())
	-- the replay's check and modeFacts with verify
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = r:snapshot(), verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.truthy(whole, "some action carried a whole float, or this test proves nothing")
end)

-- (4.0.4) A race against a bot: lane A's rival (its side B) carries the bot's name with nothing
-- in lane A saying it is a computer. The names check judges it as the bot's own lane does.
test("a race against a bot by name passes the names check, by side and by seat", function()
	local bots = {
		side = { cpu = { "B" }, B = { name = "Beginner Bot", players = { { name = "Beginner Bot", level = "beginner" } } } },
		seat = { cpu = {}, B = { name = "Club Bot", players = { { name = "Club Bot", level = "club", cpu = true, key = "cpu:1" } } } },
	}
	for how, b in pairs(bots) do
		local r = session.new { mode = "match", seed = 6, start = START, variant = "speed", scene = "speedway", cpu = b.cpu,
			teams = { A = { name = "Swift Oak", players = { { name = "Swift Oak", key = "m1" } } }, B = b.B } }
		local start = r:snapshot()
		expect.truthy(r:laneCpu("B"), how .. ": lane B is the computer's")
		local q = session.restore(start, nil, { strict = true, names = "check" })
		expect.eq(q:hash(), r:hash(), how)
		-- a whole race: the computer plays a while, then the person leaves
		local log = {}
		for _, st in ipairs(r:cpuPlay { now = 20000 }.steps) do log[#log + 1] = { a = st.a, from = "m1" } end
		local leave = { type = "variant", act = "leave", lane = "A", t = 20000 }
		expect.truthy(r:apply(leave).ok)
		log[#log + 1] = { a = leave, from = "m1" }
		for _, st in ipairs(r:cpuPlay { now = 20001 }.steps) do log[#log + 1] = { a = st.a, from = "m1" } end
		expect.eq(r.race.phase, "over", how)
		expect.eq(r.race.winner, "B", how)
		local snap = r:snapshot()
		expect.eq(session.restore(snap, nil, { strict = true, names = "check" }):hash(), r:hash(), how)
		local rp = tw.web.replay.new { start = start, log = log, names = "check", checkCpu = true, checkThrows = true }
		local info = rp:finish()
		expect.truthy(info.over and not info.differs and not info.forged, how .. ": the replay agrees")
		local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = snap, verify = true }
		expect.truthy(f.ok, how .. ": " .. tostring(f.step) .. " " .. tostring(f.why))
		expect.eq(f.seats.A.resigned, true)
	end
end)

test("a person named as a bot, or a lane whose rival is not the next racer, is refused", function()
	local r = session.new { mode = "match", seed = 6, start = START, variant = "speed", scene = "speedway", cpu = { "B" },
		teams = { A = { name = "Club Bot", players = { { name = "Club Bot", key = "m1" } } },
			B = { name = "Beginner Bot", players = { { name = "Beginner Bot", level = "beginner" } } } } }
	local ok, why = pcall(session.restore, r:snapshot(), nil, { strict = true, names = "check" })
	expect.eq(ok, false, "a person may not take a bot's name")
	expect.truthy(tostring(why):find("?.A.opts.teams.A.name", 1, true), tostring(why))
	-- lane A's rival renamed to a bot's name while lane B's racer is a person
	local p = race { seed = 7, A = { name = "Swift Oak", key = "m1" }, B = { name = "Calm Elm", key = "m2" }, cpuB = false }
	local d = json.decode(p:snapshot())
	d.lanes.A.opts.teams.B.name = "Beginner Bot"
	ok, why = pcall(session.restore, json.encode(d), nil, { strict = true, names = "check" })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("?.A.opts.teams.B.name", 1, true), tostring(why))
	d = json.decode(p:snapshot())
	d.lanes.B.save.game.teams.B.players[1].name = "Calm Elm"
	ok, why = pcall(session.restore, json.encode(d), nil, { strict = true, names = "check" })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("?.B.save.game.teams.B.players[0].name", 1, true), tostring(why))
end)

-- (4.0.6) A frame that makes several actions gives each its own hash, as the race stood just
-- after it: a host whose tab was away catches the computer up in one frame.
test("a frame's actions each carry the hash just after them", function()
	local r = race { seed = 12, A = { name = "Alex", key = "m1" } }
	local start = r:snapshot()
	r:setControl { lanes = { "A" }, cpu = true, me = "m1" }
	local f = r:frame { dt = 1 / 60, now = 30000 }
	expect.truthy(#f.actions >= 2, "the computer catches up: " .. #f.actions)
	expect.eq(#f.hashes, #f.actions)
	local q = session.restore(start)
	q:setControl { lanes = {}, cpu = false }
	for i, a in ipairs(f.actions) do
		expect.truthy(q:apply(json.decode(json.encode(a))).ok)
		expect.eq(f.hashes[i], q:hash(), "action " .. i)
	end
	expect.eq(f.hashes[#f.hashes], r:hash())
	-- a frame with nothing to send has no hashes
	local g = r:frame { dt = 1 / 60, now = 30000 }
	expect.eq(#g.actions, 0)
	expect.eq(#g.hashes, 0)
end)

test("a member who owns no seat throws for nobody, though it may play the computer", function()
	local r = race { seed = 13, A = { name = "Alex", key = "m1" }, B = { name = "Sam", key = "m2" }, cpuB = false }
	r:setControl { sides = { "A", "B" }, cpu = true, me = "watcher" }
	expect.eq(r.mine, nil)
	expect.eq(r:need().kind, "wait")
	local f = r:frame { dt = 1 / 60, now = 5000, arm = -40 }
	for _, a in ipairs(f.actions) do expect.truthy(a.type ~= "throw", "no throw for another racer") end
	-- its own seat, by `me`, and without `me` the first person's lane as before
	r:setControl { sides = { "A", "B" }, cpu = true, me = "m2" }
	expect.eq(r.mine, "B")
	r:setControl { sides = { "A", "B" }, cpu = true }
	expect.eq(r.mine, "A")
end)

test("a forged race lane with no options is refused in the names check's words", function()
	local r = race { seed = 14, A = { name = "Swift Oak", key = "m1" } }
	local d = json.decode(r:snapshot())
	d.lanes.A.opts = nil
	local ok, why = pcall(session.restore, json.encode(d), nil, { strict = true, names = "check" })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("names not allowed", 1, true), tostring(why))
end)
