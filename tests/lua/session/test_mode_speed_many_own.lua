-- Kubb 99 (modes/speed/many.lua) kept by the one device that played every lane (4.0.14,
-- docs/notes/races.md "One device's own log"): a person on the dial against seven computers.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local MANY = tw.speedMany
local bots, many = manyBots, manyRace -- helpers.lua

-- The whole game, played frame by frame as a client plays it: { start, log, r }.
local OWN
local function own()
	if OWN then return OWN end
	local p = bots(8)
	p[1] = { name = "Alex" }
	local r = many(p, 5)
	local start = r:snapshot()
	r:setControl { lanes = { "A" }, cpu = true }
	local log, arms, at = {}, nil, 1
	local lands, mid = 0, 0 -- the kubbs that landed in the person's lane, and those under a swing
	-- back past the power it asks for, then through to its release
	local function swing()
		local sol = r.ts.sol
		local back, list = (sol.powerLo + sol.powerHi) / 2, { 0, -5 }
		for x = -5 - 400 / 60, -back, -400 / 60 do list[#list + 1] = x end
		list[#list + 1] = -back
		for x = -back + 40, sol.release, 40 do list[#list + 1] = x end
		for _ = 1, 8 do list[#list + 1] = sol.release end
		return list
	end
	for frame = 1, 60 * 610 do
		if r.race.phase == "over" then break end
		local now, arm = math.floor(frame * 1000 / 60), nil
		if r:need().kind == "throw" and now >= r.race.rec.A.known then
			if not arms then arms, at = swing(), 1 end
			arm, at = arms[at], math.min(at + 1, #arms)
		end
		local busy, landed, thrown = tw.web.throw.swingBusy(r.ts), false, false
		for _, a in ipairs(r:frame { dt = 1 / 60, now = now, arm = arm }.actions) do
			if a.lane == "A" and a.type == "throw" then arms, thrown = nil, true end
			if a.lane == "A" and a.act == "land" then lands, landed = lands + 1, true end
			log[#log + 1] = { a = json.decode(json.encode(a)) }
		end
		if busy and landed then
			mid = mid + 1
			expect.truthy(thrown or tw.web.throw.swingBusy(r.ts), "the swing goes on when a kubb lands")
		end
	end
	OWN = { start = start, log = log, r = r, lands = lands, mid = mid }
	return OWN
end
local function facts(log, more)
	local d = { start = own().start, log = log, checkCpu = true, checkThrows = true, oneDevice = true }
	for k, v in pairs(more or {}) do d[k] = v end
	return tw.web.badgefacts.ofMode(d)
end
-- The game as it stood before the first action `want` picks, and that action.
local function before(want)
	local x = session.restore(own().start)
	for _, e in ipairs(own().log) do
		if want(x, e.a) then return x, json.decode(json.encode(e.a)) end
		expect.truthy(x:apply(e.a).ok)
	end
	error("no such action")
end
local function held(r, a) return r:raceCheck(a, true, true) end

test("the game as it was played passes, and says what it did without the option", function()
	expect.eq(own().r.race.phase, "over")
	local mine, any = facts(own().log), facts(own().log, { oneDevice = false })
	expect.truthy(mine.ok, tostring(mine.why))
	expect.eq(json.encode(mine), json.encode(any))
	expect.truthy(own().r.race.rec.A.got > 0, "the person was sent kubbs")
	expect.truthy(own().lands > 5 and own().mid > 0, own().lands .. " landed, " .. own().mid .. " in a swing")
end)

test("the log is in the order of its throws' times, to 5 s", function()
	-- the person's throws, then everybody else's
	local first, rest = {}, {}
	for _, e in ipairs(own().log) do
		local to = e.a.lane == "A" and e.a.type == "throw" and first or rest
		to[#to + 1] = e
	end
	local log = {}
	for _, list in ipairs { first, rest } do for _, e in ipairs(list) do log[#log + 1] = e end end
	expect.eq(facts(log).ok, false)

	local r, a = before(function(_, x) return x.lane == "B" and x.type == "throw" and x.t > 15000 end)
	local C = r.race.rec.C
	local clock, known = C.clock, C.known
	expect.truthy(held(r, a).ok)
	C.clock, C.known = a.t + MANY.RULES.settle, a.t + 8000
	expect.truthy(held(r, a).ok, "a computer's throw held a while")
	C.clock = a.t + MANY.RULES.settle + 1
	expect.truthy(tostring(held(r, a).why):find("^t: "), "the log is past it")
	expect.truthy(r:raceCheck(a, true).ok, "a pitch's log is in the order it came")
	-- a mark moves a lane's clock and is no throw
	C.clock, C.known = r.race.limit, a.t
	expect.truthy(held(r, a).ok, "a lane that marked the limit")
	C.clock, C.known = clock, known
end)

test("a person's got counts every kubb due 5 s before the throw", function()
	local r, a = before(function(x, b)
		return b.lane == "A" and b.type == "throw" and MANY.dueTo(x, "A", b.t) > x.race.rec.A.got
	end)
	expect.truthy(held(r, a).ok, "as it was thrown")
	-- the same throw 5 s later, still without them
	a.t, a.got = a.t + MANY.RULES.settle, r.race.rec.A.got
	expect.truthy(tostring(held(r, a).why):find("5 s before"))
	expect.truthy(r:raceCheck(a, true).ok, "on a pitch its news may be 20 s behind")
end)

test("a computer's rival is the one the seed gives", function()
	local r, a = before(function(_, x) return x.lane == "B" and x.type == "throw" and x.t > 15000 end)
	local to = a.to
	for _, K in ipairs(r.race.lanes) do
		if K ~= "B" then
			a.to = K
			expect.eq(held(r, a).ok, K == to, "B to " .. K)
			expect.truthy(r:raceCheck(a, true).ok, "a pitch's host may know less")
		end
	end
	-- the person's last throw was still being worked out: the computer saw them in
	a.to = to
	r.race.rec.A.out, r.race.rec.A.outAt = "early", a.t - 100
	expect.truthy(held(r, a).ok)
end)

test("a page back from a long pause sends what was due before its own throw or mark", function()
	-- slice: the throws worked out in slices, as a page does, or in the frame. The last pause
	-- is past the end of the race
	for _, case in ipairs { { { steps = 400 }, 90000 }, { false, 90000 }, { { steps = 400 }, 610000 } } do
		local slice, pause = case[1], case[2]
		local r = many({ { name = "Alex" }, table.unpack(bots(8), 2) }, 3)
		local start = r:snapshot()
		r:setControl { lanes = { "A" }, cpu = true }
		local log, most = {}, 0
		local function frame(now, arm)
			local o = r:frame { dt = 1 / 60, now = now, arm = arm, slice = slice or nil }
			for _, a in ipairs(o.actions) do log[#log + 1] = { a = json.decode(json.encode(a)) } end
			most = math.max(most, #o.actions)
			if o.later then tw.web.slice.resume(tw.web.slice.new("own", o.later), "all") end
			local a = o.actions[#o.actions]
			return a and a.lane == "A" and a.type == "throw"
		end
		local sol = r.ts.sol
		local back, arms = (sol.powerLo + sol.powerHi) / 2, {}
		for x = 0, -back, -400 / 60 do arms[#arms + 1] = x end
		arms[#arms + 1] = -back
		for x = -back + 40, sol.release, 40 do arms[#arms + 1] = x end
		for _ = 1, 8 do arms[#arms + 1] = sol.release end
		-- the frame it is released in, and there the pause
		local alone, at = session.restore(start), nil
		alone:setControl { lanes = { "A" }, cpu = false }
		for i, x in ipairs(arms) do
			if alone:frame { dt = 1 / 60, now = i * 16, arm = x }.actions[1] then at = i break end
		end
		local thrown = false
		for i = 1, at do thrown = frame(i * 16 + (i == at and pause or 0), arms[i]) end
		for i = 1, 4 do frame((at + i) * 16 + pause) end
		expect.eq(thrown, pause == 90000, "the person threw")
		expect.truthy(#log > 32 and most > 16, "a long pause: " .. #log .. " throws, " .. most .. " in one frame")
		local last = 0
		for _, e in ipairs(log) do
			if e.a.type == "throw" or e.a.lane == "A" then
				expect.truthy(e.a.t >= last, "in the order of their times")
				last = e.a.t
			end
		end
		local x = session.restore(start)
		for i, e in ipairs(log) do
			expect.truthy(held(x, e.a).ok, "action " .. i)
			expect.truthy(x:apply(e.a).ok)
		end
	end
end)
