-- The same pitch seed can be live in several sessions (including an online
-- check or a replay). Only the session that accepted a throw owns its wear.
import "session/api"
import "tests/lua/session/helpers"
local session, ground, json = tw.web.session, tw.ground, tw.web.json
session.useTune("pointer")

local function park(togo)
	return session.new { mode = "match", scene = "day", surface = "grass", seed = 77,
		start = { year = 2026, month = 11, day = 29, hour = 12, min = 0 }, togo = togo }
end

test("a worn pitch restores, replays and finishes sliced with the same wear", function()
	local s, other = park(), park()
	local start = s:snapshot()
	local a = scriptedAction(s, tw.autothrow.rng(912), 1)
	assert(s:apply(a).ok)
	local finish = s:snapshot()
	expect.truthy(s:snapshotTable().wear, "the real throw deformed the ground")
	expect.eq(other:snapshot(), start, "equal seeded terrains are independent")
	local r = session.restore(finish, nil, { strict = true, names = "check" })
	expect.eq(r:snapshot(), finish)
	expect.truthy(r:groundOf() ~= s:groundOf())
	local replay = tw.web.replay.new { start = start, log = { { a = a, h = s:hash() } } }
	assert(replay:step().ok)
	expect.eq(replay.s:snapshot(), finish)
	replay:rewind()
	expect.eq(replay.s:snapshot(), start)
	local function call(method, arg)
		return json.decode(kubbCall(method, json.encode(arg or {})))
	end
	assert(not call("restore", { snap = start }).error)
	local out = call("apply", { a = a, slice = { steps = 3 } })
	expect.truthy(out.inFlight)
	expect.truthy(call("snapshot").error)
	assert(not call("restore", { snap = start }).error)
	expect.eq(kubbCall("snapshot", ""), start)
	out = call("apply", { a = a, slice = { steps = 9 } })
	while out.inFlight do out = call("advance", { steps = 31 }) end
	expect.truthy(out.ok, out.error)
	expect.eq(kubbCall("snapshot", ""), finish)
	local bad = s:snapshotTable()
	bad.wear = "not ground wear"
	expect.eq(pcall(session.restore, bad, nil, { strict = true }), false)
	bad.wear = s:snapshotTable().wear
	bad.opts.surface = "sand"
	expect.eq(pcall(session.restore, bad), false)
end)

test("the opening pair plays against the same starting pitch in either arrival order", function()
	local s, reverse = park(true), park(true)
	local a, b = s:togoCpuAction("A"), s:togoCpuAction("B")
	assert(s:apply(a).ok and reverse:apply(b).ok)
	expect.eq(s:snapshotTable().wear, nil)
	expect.eq(reverse:snapshotTable().wear, nil)
	s = session.restore(s:snapshot(), nil, { strict = true })
	assert(s:apply(b).ok and reverse:apply(a).ok)
	expect.truthy(s:snapshotTable().wear)
	expect.eq(s:snapshot(), reverse:snapshot())
end)

test("a practice report remembers the turf before its throw and reset makes fresh grass", function()
	local s = session.new { mode = "practice", scene = "day", surface = "grass" }
	local a = { type = "throw", how = "baton", seq = 0, stance = { x = 0, y = 0 },
		target = { x = 1, y = 6 }, launch = { speed = 5, loft = .5, swivel = .05, tilt = 0, tumble = 2 } }
	assert(s:apply(a).ok)
	local worn = ground.pack(s:groundOf())
	expect.truthy(worn)
	a.seq = 1
	local result = s:apply(a)
	assert(result.ok)
	local report = session.restorePractice(s.practiceBefore)
	expect.eq(ground.pack(report:groundOf()), worn)
	expect.eq(json.encode(report:apply(a).recording), json.encode(result.recording))
	expect.eq(ground.pack(report:groundOf()), ground.pack(s:groundOf()))
	s:setSurface("grass")
	expect.truthy(ground.pack(s:groundOf()))
	s:reset()
	expect.eq(ground.pack(s:groundOf()), nil)
end)

test("Beach ground deltas reconstruct the complete grid through landings and restore", function()
	local function call(method, args)
		local text = kubbCall(method, args and json.encode(args) or "")
		local result = json.decode(text)
		assert(not result.error, result.error)
		return result, #text
	end
	local function read(previous)
		local reply, bytes = call("groundDelta", previous and { token = previous.token })
		local full, fullBytes = call("ground")
		if reply.delta then
			local delta = reply.delta
			local pitch = {}
			for key, value in pairs(previous.pitch) do pitch[key] = value end
			pitch.top, pitch.bottom, pitch.detail = delta.top, delta.bottom, nil
			if delta.detail then
				pitch.detail = {}
				for i, rect in ipairs(delta.detail) do
					pitch.detail[i] = rect.sample or previous.pitch.detail[rect.from]
				end
			end
			reply.pitch = pitch
		end
		expect.eq(json.encode(reply.pitch), json.encode(full.pitch))
		return reply, bytes, fullBytes
	end
	local s = session.new { mode = "match", scene = "beach", surface = "sand", seed = 31,
		start = { year = 2026, month = 11, day = 30, hour = 12, min = 0 } }
	local start = s:snapshot()
	call("restore", { snap = start })
	local fresh = read()
	local previous, reductions, changes = fresh, 0, 0
	local rng = tw.autothrow.rng(912)
	for _ = 1, 12 do
		local n = s:need()
		local action
		if n.kind == "throw" then
			action = scriptedAction(s, rng, 1)
		elseif n.kind == "raise" then
			action = { type = "raise", choice = n.default }
		elseif n.kind == "punish" then
			action = { type = "punish", x = n.cursor.x, y = n.cursor.y }
		else
			break
		end
		assert(s:apply(action).ok)
		assert(call("apply", action).ok)
		local reply, bytes, fullBytes = read(previous)
		expect.truthy(reply.delta)
		if bytes < fullBytes / 2 then reductions = reductions + 1 end
		if json.encode(reply.pitch.detail) ~= json.encode(previous.pitch.detail) then changes = changes + 1 end
		previous = reply
	end
	expect.truthy(changes >= 2, "checks multiple changed landings")
	expect.truthy(reductions >= 2, "successive landings transmit substantially smaller replies")
	expect.eq(kubbCall("snapshot", ""), s:snapshot())
	call("restore", { snap = s:snapshot() })
	local restored = read(previous)
	expect.eq(restored.delta, nil, "restore installs a new owner")
	local stale = read(previous)
	expect.eq(stale.delta, nil, "stale token receives a full grid")
	call("restore", { snap = start })
	local new = read(restored)
	expect.eq(json.encode(new.pitch), json.encode(fresh.pitch))
end)
