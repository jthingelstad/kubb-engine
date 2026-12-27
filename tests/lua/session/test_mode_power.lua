-- Power Kubb through the session: whole computer matches, a person's purchases, and every
-- move played once with a snapshot taken and restored at each step (modes/power).
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local power = tw.power
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function opts(o)
	local out = { mode = "match", seed = 21, start = START, variant = "power", cpu = "both" }
	for k, v in pairs(o or {}) do out[k] = v end
	return out
end
local function people(o)
	o = o or {}
	o.cpu = {}
	o.teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
		B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } }
	return opts(o)
end
-- What a snapshot of s restores to is s: the same hash, and the same after the same action.
local function twin(s)
	local r = session.restore(s:snapshot(), { A = true, B = true, cpu = true })
	expect.eq(r:hash(), s:hash())
	return r
end
local function give(s, side, n)
	local v = s.m.game.variant
	local t = v.totals[side]
	t.earned, t.peak = t.earned + n - v.power[side], math.max(t.peak, n)
	v.power[side] = n
end
local function apply(s, a)
	local t = twin(s)
	a = json.decode(json.encode(a))
	local r = s:apply(a)
	expect.truthy(r.ok ~= false, tostring(r.why))
	t:apply(a)
	expect.eq(t:hash(), s:hash(), "the restored match goes on the same")
	return r
end
local function buy(s, move, more)
	local a = more or {}
	a.type, a.act, a.move = "variant", "buy", move
	return apply(s, a)
end
local rng   -- each test starts its own
-- One throw of a poor hand (a steady one ends the match in a turn), kubbs thrown in better.
local function throwOne(s)
	if s.phase ~= "throw" then error("not a throw: " .. s.phase .. ", " .. tostring(s.m.text), 2) end
	return apply(s, scriptedAction(s, rng, s.setup.kind == "toss" and 1 or 5))
end
local function has(s, kind, move)
	for _, e in ipairs(s:need().variant.events) do
		if e.kind == kind and (move == nil or e.move == move) then return e end
	end
	return nil
end
local function next_(s, side)
	for _ = 1, 40 do
		if s.setup.kind == "baton" and s.setup.side == side then return end
		throwOne(s)
	end
	error("no baton of " .. side)
end

test("power: two computers play to the end; it restores, replays and rebuilds the same", function()
	local s = session.new(opts { maxTurns = 40 })
	expect.eq(s.opts.scene, "forge")
	local start, log, bought = s:snapshot(), {}, 0
	while s.phase ~= "over" do
		local r = #log % 25 == 0 and twin(s) or nil
		local a = s:cpuAction()
		if a.type == "variant" then bought = bought + 1 end
		expect.truthy(s:apply(a).ok)
		if r then
			r:apply(a)
			expect.eq(r:hash(), s:hash())
		end
		log[#log + 1] = { a = a, h = s:hash() }
		assert(#log < 1500, "a game that does not end")
		expect.eq(tw.modes.get("power").shape(s.m.game), nil)
	end
	expect.truthy(bought > 2, "bought " .. bought)
	local n = s:need()
	expect.eq(n.file, nil)
	expect.truthy(n.winner)
	expect.eq(n.variant.name, "Power Kubb")
	expect.eq(n.title, s.m.game.teams[s.m.game.winner].name .. " wins")
	expect.truthy(#n.lines >= 2 and n.how, "the end in words")
	local facts = {}
	for _, side in ipairs { "A", "B" } do
		local f = tw.modes.get("power").facts(s, side)
		facts[side] = f
		expect.eq(f.result, s.m.game.winner == side and "won" or "lost")
		expect.eq(f.vsBot, "club")
		expect.eq(json.encode(tw.modes.get("power").facts(twin(s), side)), json.encode(f))
	end
	expect.eq(facts.A.moves + facts.B.moves, bought)
	local info = tw.web.replay.new({ setup = session.setupOf(start), log = log, names = "check", checkCpu = true,
		h0 = session.fnv(start) }):finish()
	expect.truthy(not info.differs, "the replay agrees")
	expect.truthy(not info.forged, "every action is the computer's own")
end)

test("power: people's purchases are theirs alone, and the log rebuilds", function()
	rng = tw.autothrow.rng(9)
	local trust = tw.web.trust
	local s = session.new(people { raising = "auto", opening = "six" })
	local start, log, ctx = s:snapshot(), {}, { host = "nobody" }
	local bought = 0
	for _ = 1, 60 do
		if s.phase ~= "throw" then break end
		local mine, theirs = s.setup.side == "A" and "m1" or "m2", s.setup.side == "A" and "m2" or "m1"
		for _, m in ipairs(s:need().variant.moves) do
			if m.ok and not m.aim then
				local a = { type = "variant", act = "buy", move = m.id }
				expect.eq(trust.apply(s, a, { from = theirs, ctx = ctx }).refused, "sender")
				expect.truthy(trust.apply(s, a, { from = mine, ctx = ctx, check = true }).ok)
				log[#log + 1] = { a = a, h = s:hash(), from = mine }
				bought = bought + 1
				break
			end
		end
		local a = scriptedAction(s, rng, s.setup.kind == "toss" and 1 or 5)
		expect.truthy(s:apply(a).ok)
		log[#log + 1] = { a = a, h = s:hash(), from = mine }
	end
	expect.truthy(bought > 3, "bought " .. bought)
	local _, out = trust.rebuild { start = start, log = log, ctx = ctx, check = false }
	expect.truthy(out.ok, out.why)
end)

test("power: the view of a match just begun", function()
	local s = session.new(people())
	local v = s:need().variant
	expect.eq(v.id, "power")
	expect.eq(v.power.A, 0)
	expect.eq(v.cap, 600)
	expect.eq(#v.moves, #power.moves)
	local r = s:apply { type = "variant", act = "buy", move = "bonus" }
	expect.eq(r.ok, false)
	expect.eq(r.why, "power")
end)

test("power: every move, bought and played, with a boulder standing and a move armed", function()
	rng = tw.autothrow.rng(9)
	local s = session.new(people { raising = "auto", opening = "six" })
	next_(s, "A")
	give(s, "A", 600)
	buy(s, "bonus")
	expect.eq(s.setup.of, 7)
	throwOne(s)
	give(s, "A", 600)
	buy(s, "lowg")
	expect.truthy(s.ts.law.g < 5, "the plan is made at half gravity")
	expect.eq(s:need().variant.armed, "lowg")
	throwOne(s)
	expect.eq(s.ts.law and s.ts.law.g, nil)
	give(s, "A", 600)
	buy(s, "giant")
	expect.eq(s.ts.special.baton, 2)
	local rec = throwOne(s)
	expect.eq(rec.recording.result.blast, nil)
	-- who draws it, on any screen, is told its length: in the recording and while it plays
	local function longs(list) local n = 0 for _, it in ipairs(list) do if it.long then expect.eq(it.id, rec.recording.projectile.id); n = n + it.long end end return n end
	for _, r in ipairs { json.decode(json.encode(rec.recording)), tw.web.wide.recording("B", rec.recording) } do
		expect.eq(r.projectile.long, 2)
		expect.eq(longs(r.items), 2)
		expect.eq(longs(r.bodies), 2)
	end
	expect.eq(longs(s:showAt(0.2).items), 2)
	expect.eq(longs(s:showAt(99).items), 2)
	expect.eq(longs(s:view().items), 0, "picked up")
	for _, it in ipairs(s.m.debris.list) do expect.truthy(it.id ~= "baton3", "picked up") end
	give(s, "A", 600)
	buy(s, "bandit")
	throwOne(s)
	give(s, "A", 600)
	buy(s, "boulder", { x = 0.2, y = 1.1 })
	throwOne(s)
	give(s, "A", 600)
	buy(s, "shield", { kubb = "a3" })
	next_(s, "B")
	-- the shielded kubb is on the pitch all through the throw's playback
	local before = session.restore(s:snapshot(), { A = true, B = true, cpu = true })
	local played = before:apply(scriptedAction(before, tw.autothrow.rng(3), 5)).recording
	local function shows(items) for _, it in ipairs(items) do if it.id == "a3" then return true end end return false end
	expect.truthy(shows(played.items), "in the recording's items")
	expect.truthy(shows(before:showAt(0.2).items), "while it plays")
	expect.truthy(shows(before:showAt(99).items), "and at its end")
	expect.eq(s.setup.of, 5)
	expect.eq(s.ts.special.boxes[1].id, "boulder")
	expect.eq(s.ts.special.shield, "a3")
	give(s, "B", 600)
	buy(s, "bomb")
	rec = throwOne(s)
	local e = has(s, "blast")
	expect.truthy(e, "it went off")
	expect.eq(s:need().variant.frame, "B")
	expect.truthy(e.y > 3, "toward A's end, as B sees it: " .. e.y)
	expect.near(e.x, rec.recording.result.blast.x, 1e-9, "the recording's, in the thrower's frame")
	expect.near(e.y, rec.recording.result.blast.y, 1e-9)
	next_(s, "A")
	expect.eq(s.setup.of, 7)
	expect.eq(s.ts.special, nil)
end)

test("power: a kubb healed before the throw in, and the match goes on", function()
	rng = tw.autothrow.rng(9)
	local s = session.new(people { raising = "auto", opening = "six", seed = 4 })
	for _ = 1, 60 do
		local n = s:need()
		if s.setup.kind == "toss" and n.variant.heals[n.side] == 0 then
			give(s, n.side, 600)
			local id
			for _, m in ipairs(s:need().variant.moves) do if m.id == "heal" then id = m.targets[1].kubb end end
			local base = #s.m.game:baseKubbs(n.side)
			buy(s, "heal", { kubb = id })
			expect.eq(#s.m.game:baseKubbs(n.side), base + 1)
			for _ = 1, 8 do if s.phase == "throw" then throwOne(s) end end
			return
		end
		throwOne(s)
	end
	error("no kubb was thrown in")
end)

test("power: side B sets a boulder where it sees it, and each view turns it", function()
	local wide = tw.web.wide
	rng = tw.autothrow.rng(9)
	local s = session.new(people { raising = "auto", opening = "six" })
	next_(s, "B")
	give(s, "B", 600)
	local v = s:need().variant
	expect.eq(v.frame, "B")
	local t
	for _, m in ipairs(v.moves) do if m.id == "boulder" then t = m.targets end end
	expect.truthy(t.y1 <= 4.0001, "B's own half is the near one: " .. t.y1)
	local r = session.restore(s:snapshot(), { A = true, B = true, cpu = true })
	buy(s, "boulder", { x = 0.5, y = 1.2, frame = "B" })
	local e = s:need().variant.effects[1]
	expect.near(e.x, 0.5, 1e-9); expect.near(e.y, 1.2, 1e-9)
	expect.near(s.m.game.variant.effects[1].y, 6.8, 1e-9)
	-- the same place said in the thrower's own frame, and in the world's
	local r2 = session.restore(r:snapshot(), { A = true, B = true, cpu = true })
	buy(r, "boulder", { x = 0.5, y = 1.2 })
	buy(r2, "boulder", { x = -0.5, y = 6.8, frame = "world" })
	expect.eq(r:hash(), s:hash())
	expect.near(r2.m.game.variant.effects[1].y, 6.8, 1e-9)
	-- from A's end, and in the wide view
	for _, to in ipairs { "A", "world" } do
		local o = wide.modeView(s:need().variant, to)
		expect.eq(o.frame, to)
		expect.near(o.effects[1].x, -0.5, 1e-9); expect.near(o.effects[1].y, 6.8, 1e-9)
	end
	expect.near(wide.needTo(s:need(), "A").variant.effects[1].y, 6.8, 1e-9)
	expect.near(wide.out({ need = s:need() }, { kind = "side" }, "B", "B").need.variant.effects[1].y, 6.8, 1e-9)
	expect.near(s:need().variant.effects[1].y, 1.2, 1e-9)
end)

test("power: every client settles a kubb on the boulder the same, from the snapshot alone", function()
	rng = tw.autothrow.rng(9)
	local s = session.new(people { seed = 4 })
	local rock = power.byId.boulder
	local function settled(stands)
		local d = json.decode(s:snapshot())
		local g, turn = d.save.game, d.save.game.turn
		g.variant.effects = stands and { { id = 1, move = "boulder", side = "B", x = 1.2, y = 6, r = rock.r, starts = turn, ends = turn } } or {}
		g.variant.seq = 1
		local k = g.kubbs.b3
		k.kind, k.half = "field", "B"
		k.pose = { x = 1.2, y = 6, standing = true, angle = 0 }
		d.save.debris.exact.b3 = { x = 1.2, y = 6, z = 2 * rock.hz + tw.body.kinds.kubb.hz, ex = 1.2, ey = 6,
			qw = 1, qx = 1e-5, qy = 0, qz = 0, standing = true, seatAnchor = false }
		d.save.debris.settle = true
		local text = json.encode(d)
		local one = session.restore(text, { A = true, B = true, cpu = true })
		local two = session.restore(text, { A = true, B = true, cpu = true })
		expect.eq(one:hash(), two:hash(), "two clients settle it alike")
		local e = one.m.debris.exact.b3
		local z = e and e.z or 0
		throwOne(one)   -- (apply holds the match against its own restored copy, before and after)
		return z
	end
	expect.near(settled(true), 2 * rock.hz + tw.body.kinds.kubb.hz, 0.005, "held up")
	expect.truthy(settled(false) < 0.2, "and down without the boulder")
end)

test("power: a bomb thrown in slices is the bomb thrown whole", function()
	local function call(m, a)
		local r = json.decode(kubbCall(m, a == nil and "" or json.encode(a)))
		if type(r) == "table" and r.error then error(m .. ": " .. r.error, 2) end
		return r
	end
	rng = tw.autothrow.rng(9)
	local s = session.new(people { raising = "auto", opening = "six" })
	expect.eq(s.opts.wind, "off")
	next_(s, "B")
	give(s, "B", 600)
	buy(s, "bomb")
	local a, snap = scriptedAction(s, rng, 1), s:snapshot()
	call("restore", snap)
	local whole = call("apply", a)
	expect.truthy(whole.recording.result.blast, "it went off")
	local h = call("hash").hash
	call("restore", snap)
	local r, n = call("apply", { a = a, slice = { steps = 40 } }), 0
	while r.inFlight do r, n = call("advance", { steps = 40 }), n + 1 end
	expect.truthy(n > 2, "in slices: " .. n)
	expect.eq(call("hash").hash, h)
	expect.eq(json.encode(r.recording.result.blast), json.encode(whole.recording.result.blast))
	expect.eq(json.encode(r.need.variant), json.encode(whole.need.variant))
end)

-- (4.2.1) Teams of up to six a side, as Kubb's.
local function team(side, n, cpu)
	local ps = {}
	for i = 1, n do
		ps[i] = { name = side .. " player " .. i, key = not cpu and side .. i or nil, cpu = cpu, level = "pro" }
	end
	return { name = "Team " .. side, players = ps }
end

test("power: six a side, seven refused", function()
	local s = session.new(opts { cpu = {}, teams = { A = team("A", 6), B = team("B", 6) } })
	expect.eq(#s.opts.teams.A.players, 6)
	local ok, why = pcall(session.new, opts { cpu = {}, teams = { A = team("A", 7), B = team("B", 1) } })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("6 a side", 1, true) or tostring(why):find("a side", 1, true), tostring(why))
end)

test("power: teams play to the end, everyone throwing, and the log plays again", function()
	local s = session.new(opts { cpu = {}, teams = { A = team("A", 3, true), B = team("B", 2, true) } })
	local start = s:snapshot()
	local steps = s:cpuPlay { recordings = false }.steps
	expect.eq(s:need().kind, "over")
	local threw, bought, log, t = {}, 0, {}, session.restore(start)
	for i, x in ipairs(steps) do
		if x.a.type == "throw" then threw[t:need().setup.thrower.id] = true end
		if x.a.type == "variant" then bought = bought + 1 end
		expect.truthy(t:apply(x.a).ok ~= false)
		expect.eq(t:hash(), x.h)
		log[i] = { a = x.a, h = x.h }
	end
	local n = 0
	for _ in pairs(threw) do n = n + 1 end
	expect.eq(n, 5, "everyone threw")
	expect.truthy(bought > 0, "the teams bought moves")
	local f = tw.web.badgefacts.ofMode { start = start, log = log }
	expect.truthy(f.ok, tostring(f.why))
end)

test("power: a teammate may buy and throw; the other side may not", function()
	local trust = tw.web.trust
	local o = function(from) return { from = from, ctx = { host = "nobody" }, check = true } end
	local s = session.new(opts { cpu = "B", teams = { A = team("A", 3), B = team("B", 1) } })
	while s:need().side ~= "A" or s:need().kind ~= "throw" do s:cpuPlay { most = 1 } end
	give(s, "A", 280)
	local a
	for _, m in ipairs(s:need().variant.moves) do
		if m.ok and (not m.aim or m.aim == "kubb") then
			a = { type = "variant", act = "buy", move = m.id, kubb = m.targets and m.targets[1] or nil }
			break
		end
	end
	expect.truthy(a, "a move to buy")
	expect.eq(trust.apply(s, a, o "B1").refused, "sender")
	local r = trust.apply(s, a, o "A3")
	expect.truthy(r.ok, tostring(r.why))
end)
