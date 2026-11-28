-- The square arrival (plan.tune.square, built switched off; docs/notes/throw.md "The square
-- arrival"): with it on, a baton leaves the hand leaning as its release lets go of it
-- (launch.tip, an additive field), and the plan turns it to arrive level and end on. Here:
-- every throw of a match played with it on carries its lean and passes check.throw (a
-- person's) or is the very action the engine makes again (the computer's); a match recorded
-- with it off replays bit for bit with it on; a lean the plan does not give is refused.
import "session/session"
import "session/json"
import "session/check"
import "session/replay"
import "core/autothrow"
import "core/throwplan"
tw.web.session.useTune("pointer")
local session, json, check, replay = tw.web.session, tw.web.json, tw.web.check, tw.web.replay
local autothrow, plan = tw.autothrow, tw.plan
local floor, abs, pi = math.floor, math.abs, math.pi

local START = { year = 2026, month = 11, day = 28, hour = 9, min = 0 }

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end

-- with plan.tune.square set to v for the length of fn, put back after (errors too)
local function withSquare(v, fn)
	local was = plan.tune.square
	plan.tune.square = v
	local ok, err = pcall(fn)
	plan.tune.square = was
	if not ok then error(err, 0) end
end

-- A pointer swing to `stop`, from `back` (test_check's, shorter)
local function pointerThrow(s, r)
	local back, stop = 60 + r.next() * 90, 30 + r.next() * 60
	local dps, arm, dt = 600 + r.next() * 900, 0, 1 / 60
	while arm > -back do
		arm = math.max(-back, arm - 400 * dt)
		local o = s:frame { dt = dt, arm = arm }
		if o.action then return o end
	end
	for _ = 1, 600 do
		arm = math.min(stop, arm + dps * dt)
		local o = s:frame { dt = dt, arm = arm }
		if o.action then return o end
		if arm >= stop then
			for _ = 1, 40 do
				o = s:frame { dt = dt, arm = arm }
				if o.action then return o end
			end
			return nil
		end
	end
end

-- A short match against the computer (side B): the log, and each person's throw with the
-- session as it stood before it.
local function play(seed)
	local s = session.new { mode = "match", seed = seed, cpu = "B", start = START, raising = "hand",
		wind = "off", maxTurns = 8, surface = "grass",
		teams = { A = { name = "Ada", players = { { name = "Ada", level = "club", key = "m1" } } },
			B = { name = "Computer", players = { { name = "Computer", level = "pro" } } } } }
	local start = s:snapshot()
	local log, throws = {}, {}
	local r = autothrow.rng(5000 + seed)
	local guard = 0
	while s:need().kind ~= "over" do
		guard = guard + 1
		assert(guard < 3000, "the match ends")
		local n = s:need()
		local a
		if n.kind == "throw" and session.isCpu(s, s.setup.side) then
			local before = s:snapshot()
			local f
			for _ = 1, 2000 do f = s:frame { dt = 1 / 60 }; if f.action then break end end
			a = f.action
			throws[#throws + 1] = { before = before, action = json.decode(json.encode(a)), cpu = true }
		elseif n.kind == "throw" then
			local before = s:snapshot()
			local f
			for _ = 1, 20 do
				f = pointerThrow(s, r)
				if f and f.action then break end
			end
			assert(f and f.action, "a person's throw leaves")
			a = f.action
			throws[#throws + 1] = { before = before, action = json.decode(json.encode(a)) }
		elseif n.kind == "raise" then
			a = { type = "raise", choice = #n.choices }
			s:apply(a)
		elseif n.kind == "punish" then
			a = { type = "punish", x = n.cursor.x, y = n.cursor.y }
			assert(s:apply(a).ok ~= false)
		end
		log[#log + 1] = { a = json.decode(json.encode(a)), h = s:hash() }
	end
	return { start = start, log = log, throws = throws }
end

test("square: the release's lean is upright at 6 o'clock, flat from 4, smooth between", function()
	expect.eq(plan.releaseTip(0), 0)
	expect.near(plan.releaseTip(60), pi / 2, 1e-12)
	expect.near(plan.releaseTip(120), pi / 2, 1e-12)
	expect.near(plan.releaseTip(30), pi / 4, 1e-12)
	local prev = -1
	for r = 0, 70, 0.5 do
		local t = plan.releaseTip(r)
		expect.truthy(t >= prev, "monotonic at " .. r)
		prev = t
	end
end)

test("square off: the plan and the launch are as before, no lean", function()
	local q = { projectile = "baton", px = 0, py = 0, tx = 0, ty = 6, aimZ = plan.aimZFor("kubb"), level = "pro",
		release = plan.sharedArcFor(6) }
	local sol = plan.solve(q, {})
	expect.eq(sol.square, nil)
	local L = plan.launch(sol, { back = sol.back, releaseAngle = sol.release, flickFrac = 1, shake = 0 }, {}, {})
	expect.eq(L.tip, nil)
end)

test("square on: a clean throw from 2 to 9 m is planned to arrive level, inside the wrist's range", function()
	withSquare(1, function()
		for _, lname in ipairs(plan.LEVELS) do
			for d = 2, 9, 0.5 do
				for _, rel in ipairs { plan.sharedArcFor(d), plan.arcFor("baton", d) } do
					local q = { projectile = "baton", px = 0, py = 0, tx = 0, ty = d, aimZ = plan.aimZFor("kubb"),
						level = lname, release = rel }
					local sol = plan.solve(q, {})
					expect.truthy(sol.square, "square at " .. d)
					-- the lean plus the turn is a quarter turn and a whole number of half turns
					local A = sol.squareTip + sol.squareTurn
					local k = (A - pi / 2) / pi
					expect.near(k, floor(k + 0.5), 1e-9, lname .. " " .. d .. " m")
					local arm = sol.speed / plan.tune.armR
					expect.truthy(sol.tumble >= arm * (1 - plan.tune.wristShare) - 1e-9
						and sol.tumble <= arm * (1 + plan.tune.wristShare) + 1e-9, "the wrist's range at " .. d)
					-- a level arrival is aimed through the kubb's middle, not over it
					expect.truthy(sol.aimZ < plan.aimZFor("kubb"), "aimed lower at " .. d)
					-- the clean launch leans as the plan's release does
					local L = plan.launch(sol, { back = sol.back, releaseAngle = sol.release, flickFrac = 1, shake = 0 },
						{}, {})
					expect.near(L.tip, sol.squareTip, 1e-12)
				end
			end
		end
		-- the turn by distance: the owner's half turn at 4 m and whole turn at 8 m, both one in 8 m
		local function turns(d)
			local sol = plan.solve({ projectile = "baton", px = 0, py = 0, tx = 0, ty = d, aimZ = plan.aimZFor("kubb"),
				level = "pro", release = plan.sharedArcFor(d) }, {})
			return (sol.squareTip + sol.squareTurn) / (2 * pi), sol.squareTurn / (2 * pi)
		end
		local a8, t8 = turns(8)
		expect.near(t8, 1, 0.01, "one turn at 8 m")
		expect.near(a8, 1.25, 1e-9, "the upper end leads at 8 m")
		local a4, t4 = turns(4)
		expect.near(a4, 0.75, 1e-9, "the lower (held) end leads at 4 m")
		expect.truthy(t4 > 0.5 and t4 < 0.7, "about half a turn at 4 m: " .. t4)
		-- under flight.tune.nearM nothing changes: the short throw's own hand and turn
		local sol = plan.solve({ projectile = "baton", px = 0, py = 0, tx = 0, ty = 1.2, aimZ = plan.aimZFor("kubb"),
			level = "pro", release = plan.sharedArcFor(1.2) }, {})
		expect.eq(sol.square, nil)
	end)
end)

test("square on: every throw of a match carries its lean and checks; off, the same log replays bit for bit", function()
	local off = play(2)
	withSquare(1, function()
		-- a match recorded with the switch off replays with it on, hash for hash
		local s = session.restore(off.start, replay.NOBODY)
		for i, e in ipairs(off.log) do
			if e.a.type == "throw" then expect.eq(e.a.launch.tip, nil, "no lean off") end
			s:apply(copy(e.a))
			expect.eq(s:hash(), e.h, "an old action replays the same, action " .. i)
		end
		local m = play(2)
		local n, cpu, leaning = 0, 0, 0
		for _, t in ipairs(m.throws) do
			local s1 = session.restore(t.before)
			if t.action.how == "baton" and t.action.launch.tip ~= nil then leaning = leaning + 1 end
			local res = check.throw(s1, t.action)
			expect.truthy(res.ok, tostring(res.why) .. " " .. json.encode(t.action))
			if t.cpu then cpu = cpu + 1 else n = n + 1 end
			-- a lean off by a hundredth of a radian is not the release's
			if not t.cpu and t.action.how == "baton" and t.action.launch.tip ~= nil then
				local bad = copy(t.action)
				bad.launch.tip = bad.launch.tip + 0.01
				expect.eq(check.throw(session.restore(t.before), bad).ok, false, "a forged lean")
			end
		end
		expect.truthy(n > 5 and cpu > 3, "both sides' throws: " .. n .. ", " .. cpu)
		expect.truthy(leaning > 10, "batons that lean: " .. leaning)
		-- and the same log replays hash for hash
		local s2 = session.restore(m.start, replay.NOBODY)
		for i, e in ipairs(m.log) do
			s2:apply(copy(e.a))
			expect.eq(s2:hash(), e.h, "action " .. i)
		end
	end)
	-- with the switch off a lean is a plan this engine does not give
	local on
	withSquare(1, function() on = play(3) end)
	local refused = 0
	for _, t in ipairs(on.throws) do
		if not t.cpu and t.action.how == "baton" and t.action.launch.tip ~= nil then
			expect.eq(check.throw(session.restore(t.before), t.action).ok, false, "a lean, off")
			refused = refused + 1
		end
	end
	expect.truthy(refused > 0, "some lean refused off")
end)
