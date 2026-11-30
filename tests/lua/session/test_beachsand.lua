-- The same pitch seed can be live in several sessions (including an online
-- check or a replay). Only the session that accepted a throw owns its wear.
import "session/api"
import "tests/lua/session/helpers"
local session, ground, json = tw.web.session, tw.ground, tw.web.json
session.useTune("pointer")

local function sandTest(name, fn)
	test(name, function()
		local previous = tw.world.tune.sandCraters
		tw.world.tune.sandCraters = 1
		local ok, err = pcall(fn)
		tw.world.tune.sandCraters = previous
		assert(ok, err)
	end)
end

local function beach(togo)
	return session.new { mode = "match", scene = "beach", surface = "sand", seed = 77,
		start = { year = 2026, month = 11, day = 29, hour = 12, min = 0 }, togo = togo }
end

sandTest("a worn pitch restores, replays and finishes sliced with the same wear", function()
	local s, other = beach(), beach()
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
	bad.opts.scene, bad.opts.surface = "bw", "sand"
	expect.eq(pcall(session.restore, bad), false)
end)

sandTest("the opening pair plays against the same starting pitch in either arrival order", function()
	local s, reverse = beach(true), beach(true)
	local a, b = s:togoCpuAction("A"), s:togoCpuAction("B")
	assert(s:apply(a).ok and reverse:apply(b).ok)
	expect.eq(s:snapshotTable().wear, nil)
	expect.eq(reverse:snapshotTable().wear, nil)
	s = session.restore(s:snapshot(), nil, { strict = true })
	assert(s:apply(b).ok and reverse:apply(a).ok)
	expect.truthy(s:snapshotTable().wear)
	expect.eq(s:snapshot(), reverse:snapshot())
end)

sandTest("a practice report remembers the sand before its throw and reset makes fresh sand", function()
	local s = session.new { mode = "practice", scene = "beach", surface = "sand" }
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
	s:setSurface("sand")
	expect.truthy(ground.pack(s:groundOf()))
	s:reset()
	expect.eq(ground.pack(s:groundOf()), nil)
end)
