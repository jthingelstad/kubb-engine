-- Sliced throws (1.7.0; session/slice, docs/SESSION.md "Sliced throws"): what the door
-- answers while a job is in flight, showAt's answer from the recording so far, and every
-- sliced call against its unsliced self (the golden corpus's own proof is
-- tests/slices/equivalence.mjs, under wasmoon). Desktop Lua has no host clock here, so the
-- budgets are counts of steps (and the default, slice.tune.steps).
import "session/api"
import "session/json"
local json = tw.web.json

local function call(m, a)
	local text = kubbCall(m, a == nil and "" or json.encode(a))
	return json.decode(text)
end
local function ok(m, a)
	local r = call(m, a)
	if type(r) == "table" and r.error then error(m .. ": " .. r.error, 2) end
	return r
end

ok("useTune", { name = "pointer" })
local START = { year = 2026, month = 11, day = 28, hour = 9, min = 0 }
local OPTS = { mode = "match", cpu = "both", seed = 7101, surface = "grass", wind = "light", first = "A", start = START,
	maxTurns = 3 }

-- frames until the computer releases; returns that frame's answer (sliced when sl given)
local function release(sl)
	for _ = 1, 20000 do
		local f = ok("frame", { dt = 1 / 30, speed = 8, slice = sl })
		if f.action then return f end
	end
	error("no release")
end

local function finishAll(f, b)
	local n = 0
	while f.inFlight do
		f = ok("advance", b)
		n = n + 1
	end
	return f, n
end

test("a clocked slice respects playback's allowance for the next costly step", function()
	local S, W, P = tw.web.slice, tw.world, tw.playback
	local w = W.new { stakes = false }
	W.launchBaton(w, 0, 0, 0, 20, 7, 5, 0)
	local pb = P.new(w, 1/50)
	local job = S.new("throw", function() return S.rest(pb) end)
	-- Each step costs 3 ms. A second would take a 4 ms slice to 6 ms.
	-- Switch to a step budget and then finish the same job in one go.
	-- (This clock reads the world as it is stepped, which only the step in Lua shows.)
	local old, native = _G.__kubbClock, W.native
	_G.__kubbClock, W.native = function() return w.steps * 3 end, false
	local ran, err = pcall(function()
		expect.eq(S.resume(job, { budgetMs = 4 }), false)
		expect.eq(job.steps, 1)
		expect.eq(job.totalMs, 3)
		expect.eq(S.resume(job, { steps = 2 }), false)
		expect.eq(job.steps, 3)
		expect.eq(S.resume(job, "all"), true)
		expect.eq(job.result, pb)
		expect.eq(job.steps, pb.steps)
		expect.eq(pb.completion, "rest")
	end)
	_G.__kubbClock, W.native = old, native
	if not ran then error(err, 0) end
end)

test("a sliced throw: the same recording, hash and need as unsliced, whatever the budget", function()
	ok("new", OPTS)
	local u = release(nil)
	local uh = ok("hash").hash
	for _, b in ipairs { { steps = 1 }, { steps = 0 }, { steps = 37 }, {} } do
		ok("new", OPTS)
		local f = release(b)
		expect.truthy(f.inFlight, "in flight after the release")
		expect.eq(f.action.seq, u.action.seq)
		expect.eq(f.recording, nil, "no recording yet")
		local done, n = finishAll(f, b)
		expect.truthy(n > 0, "advanced")
		expect.truthy(done.flight and done.flight.done, "flight.done")
		expect.eq(json.encode(done.recording), json.encode(u.recording), "the recording")
		expect.eq(json.encode(done.need), json.encode(u.need), "the need")
		expect.eq(ok("hash").hash, uh, "the hash")
		expect.eq(json.encode(done.aim), json.encode(u.aim), "the next aim")
	end
end)

test("in flight: showAt holds the newest frame, the rest is refused, finish completes", function()
	ok("new", OPTS)
	local u = release(nil)
	local final = {}
	for k = 0, 8 do final[k] = ok("showAt", { t = k * 0.25 }) end
	ok("new", OPTS)
	local f = release({ steps = 5 })
	expect.truthy(f.inFlight)
	local sh = ok("showAt", { t = 30 })
	expect.truthy(sh.provisional and sh.held, "held past what is computed")
	expect.eq(#sh.projectileIds, 1)
	expect.eq(sh.projectileIds[1], u.recording.projectile.id)
	expect.truthy(sh.t <= sh.computed + 1e-12, "at the newest computed frame")
	expect.eq(sh.done, false)
	-- the pieces at a time computed are the final throw's, exactly
	for _ = 1, 40 do f = ok("advance", { steps = 7 }) end
	local mid = ok("showAt", { t = 0.25 })
	if not mid.held then
		expect.eq(json.encode(mid.items), json.encode(final[1].items), "the pieces at 0.25 s")
	end
	-- Independent calls reach their own handler while a throw is running, including
	-- errors from that handler and the pitch's original spelling under the room alias.
	for _, prefix in ipairs { "pitch", "room", "names", "neighbours", "record", "wood" } do
		local method = prefix .. ".missing"
		expect.eq(call(method).error, "unknown call " .. method)
	end
	expect.eq(call("other.missing").error, call("hash").error)
	-- refused while in flight, and nothing changes
	expect.truthy(call("hash").error, "hash refused")
	expect.truthy(call("snapshot").error, "snapshot refused")
	expect.truthy(call("frame", { dt = 0.016 }).error, "frame refused")
	expect.truthy(call("setTarget", { x = 0, y = 6 }).error, "aim refused")
	local r = call("apply", { type = "resign" })
	expect.eq(r.ok, false); expect.truthy(r.inFlight and r.why)
	r = call("cpuPlay", {})
	expect.eq(r.ok, false)
	expect.truthy(ok("need").inFlight, "need says so")
	expect.truthy(ok("flight").inFlight)
	-- finish: synchronously, the call's own answer
	local done = ok("finish")
	expect.eq(json.encode(done.recording), json.encode(u.recording))
	expect.eq(ok("advance").idle, true, "nothing in flight")
	expect.eq(ok("finish").idle, true)
	-- the finished throw draws as the unsliced one does, camera and all
	for k = 0, 8 do
		expect.eq(json.encode(ok("showAt", { t = k * 0.25 })), json.encode(final[k]), "showAt " .. k * 0.25)
	end
end)

test("a new match drops a job in flight", function()
	ok("new", OPTS)
	local f = release({ steps = 1 })
	expect.truthy(f.inFlight)
	ok("new", OPTS)
	expect.eq(ok("flight").idle, true)
	expect.eq(ok("need").inFlight, nil)
end)

test("a sliced cpuPlay, rebuild and replay end as unsliced", function()
	-- the computer's turn played on request, sliced
	ok("new", OPTS)
	local u = ok("cpuPlay", {})
	local uh = ok("hash").hash
	ok("new", OPTS)
	local f = ok("cpuPlay", { slice = { steps = 50 } })
	local d = finishAll(f, { steps = 50 })
	expect.eq(#d.steps, #u.steps)
	for i, st in ipairs(u.steps) do expect.eq(d.steps[i].h, st.h, "step " .. i) end
	expect.eq(ok("hash").hash, uh)
	-- its log, rebuilt sliced (use) and unsliced
	local log = {}
	for i, st in ipairs(u.steps) do log[i] = { a = st.a, from = "host1", h = st.h } end
	local setup = {}
	for k, v in pairs(OPTS) do if k ~= "mode" then setup[k] = v end end
	local rb = ok("rebuild", { setup = setup, log = log, ctx = { host = "host1" } })
	expect.truthy(rb.ok, tostring(rb.why))
	local srb = ok("rebuild", { setup = setup, log = log, ctx = { host = "host1" }, use = true, slice = { steps = 200 } })
	srb = finishAll(srb, { steps = 200 })
	expect.eq(srb.hash, rb.hash)
	expect.eq(srb.applied, rb.applied)
	expect.eq(ok("hash").hash, rb.hash, "use: the rebuilt match is the session")
	-- a replay's step and finish
	ok("replayLoad", { setup = setup, log = log })
	local a = ok("replayStep", { slice = { steps = 3 } })
	a = finishAll(a, { steps = 3 })
	expect.truthy(a.ok and a.recording and a.replay.i == 1)
	local fin = ok("replayFinish", { slice = { steps = 100 } })
	fin = finishAll(fin, { steps = 100 })
	expect.eq(fin.done, true); expect.eq(fin.differs, false)
	ok("replayEnd")
end)

test("applyFrom sliced: a forged throw is refused, an honest one taken, as unsliced", function()
	ok("new", { mode = "match", cpu = "B", seed = 7102, surface = "grass", wind = "off", first = "A", start = START,
		maxTurns = 2, teams = { A = { name = "Oak", players = { { name = "Ash", key = "mAsh" } } } } })
	local snap = kubbCall("snapshot", "")
	-- a person's throw on the dial
	local arms = { 0, -5 }
	local plan = ok("aim").aim.plan
	local back = (plan.powerLo + plan.powerHi) / 2
	local a = -5
	while a > -back do a = math.max(-back, a - 400 / 60); arms[#arms + 1] = a end
	while a < plan.release do a = math.min(plan.release, a + 2400 / 60); arms[#arms + 1] = a end
	for _ = 1, 6 do arms[#arms + 1] = plan.release end
	local action
	for _, x in ipairs(arms) do
		local f = ok("frame", { dt = 1 / 60, arm = x })
		if f.action then action = f.action; break end
	end
	if not action then action = ok("frame", { dt = 1 / 60 }).action end
	expect.truthy(action, "a throw")
	local uh = ok("hash").hash
	local ctx = { host = "mHost" }
	ok("restore", snap)
	local r = ok("applyFrom", { a = action, from = "mAsh", ctx = ctx, check = true, slice = { steps = 10 } })
	r = finishAll(r, { steps = 10 })
	expect.eq(r.ok, true)
	expect.eq(ok("hash").hash, uh)
	-- forged: the speed doubled
	ok("restore", snap)
	local forged = json.decode(json.encode(action))
	forged.launch.speed = forged.launch.speed * 2
	local units = 0
	r = ok("applyFrom", { a = forged, from = "mAsh", ctx = ctx, check = true, slice = { steps = 1 } })
	while r.inFlight do r = ok("advance", { steps = 1 }); units = units + 1 end
	expect.eq(r.ok, false)
	expect.eq(r.refused, "dial")
	expect.eq(kubbCall("snapshot", ""), snap, "nothing changed")
	print(string.format("      the forged throw's check took %d slices of one unit", units + 1))
end)
