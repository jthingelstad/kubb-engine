-- The spin slider is in taps. The action contains both the chosen taps
-- and the actual launch in rad/s. Check both sides of the first tap.
import "session/api"
import "session/check"
import "session/replay"
tw.web.session.useTune("pointer")
local drill, plan, session, json = tw.drill, tw.plan, tw.web.session, tw.web.json

local function spinMode(mode, name, run)
	test(name, function()
		local old, step = drill.tune.zeroSpin, plan.tune.spinPerStep
		expect.eq(old, 1, "neutral is the default")
		drill.tune.zeroSpin = mode
		local ok, err = pcall(run)
		tw.plan, plan.tune.spinPerStep, drill.tune.zeroSpin = plan, step, old
		if not ok then error(err, 0) end
	end)
end

spinMode(0, "the legacy drill keeps its wrist spiral and controls", function()
	local s = session.new { mode = "practice", drill = true }
	local c = s:aimView().controls.spin
	expect.eq(c.baseRad, 3)
	expect.eq(c.firstRad, nil)
	expect.eq(c.launchRad, nil)
	for _, taps in ipairs { -1, -0.5, -1e-10, 0, 1e-10, 0.5, 1 } do
		local spin = drill.body(1, 1, taps * 22, {}).spin
		expect.near(spin, taps * 22 + (taps < 0 and -3 or 3), 1e-12)
		expect.near(drill.plannedSpin(spin), taps * 22, 1e-12)
	end
end)

spinMode(1, "neutral drill: continuous at zero and both knees, with numbered speeds unchanged", function()
	local s = session.new { mode = "practice", drill = true }
	for _, sign in ipairs { -1, 1 } do
		for _, v in ipairs { 0, 1e-10, 0.25, 0.5, 1 - 1e-10, 1, 1 + 1e-10, 1.5, 2, 2.75, 3 } do
			local taps, expected = sign * v, sign * (v <= 1 and v * 25 or v * 22 + 3)
			s:setSpin(taps)
			local c = s:aimView().controls.spin
			expect.eq(c.value, taps)
			expect.eq(c.baseRad, 0)
			expect.eq(c.firstRad, 25)
			expect.eq(c.radPerTap, 22)
			local spin = drill.body(1, 1, taps * 22, {}).spin
			expect.near(spin, expected, 1e-12)
			expect.eq(c.launchRad, spin)
			expect.near(drill.plannedSpin(spin), taps * 22, 1e-12)
		end
	end
end)

spinMode(1, "neutral drill: the knee follows the plan, with a standalone core fallback", function()
	plan.tune.spinPerStep = 16
	expect.eq(drill.launchSpin(-8), -9.5)
	expect.eq(drill.plannedSpin(9.5), 8)
	expect.eq(drill.launchSpin(17), 20)
	tw.plan = nil
	expect.eq(drill.launchSpin(11), 12.5)
	expect.eq(drill.plannedSpin(-12.5), -11)
end)

-- Set up two kubbs to drill, so the next throw also checks the spin
-- carried through the action and a restored session.
local function inkast(side)
	local s = session.new { mode = "match", seed = 7, first = side == "A" and "B" or "A",
		start = { year = 2026, month = 12, day = 17, hour = 9, min = 0 } }
	local prefix = string.lower(side)
	for i = 1, 6 do
		local down = i == 1 and { prefix .. "1", prefix .. "2" } or {}
		tw.match.resolve(s.m, { toppled = down, kingToppled = false, touched = {}, bodies = {} }, false)
		s:advance()
		if s.setup.kind == "toss" then break end
	end
	expect.eq(s.setup.kind, "toss")
	expect.eq(s.setup.side, side)
	return s:snapshot()
end

-- The timed tap's touch samples at the middle of the bars.
local function release(s)
	local p = s:aimView().plan
	local back = (p.powerLo + p.powerHi) / 2
	local points = { { phase = "down", timed = true, x = 0, y = 0, t = 0 },
		{ x = 0, y = back / 600, t = 0.3 }, { x = 0, y = back / 600, t = 0.4 } }
	local n = math.ceil((back + p.release) / 1300 * 120)
	for i = 1, n do
		local a = (back + p.release) * i / n
		points[#points + 1] = { phase = i == n and "up" or nil, x = 0, y = (back - a) / 600, t = 0.4 + a / 1300 }
	end
	return json.decode(json.encode(assert(s:frame { touch = points }.action)))
end

spinMode(1, "neutral drill: a timed drill validates, restores and replays in both pitch frames", function()
	for _, side in ipairs { "A", "B" } do
		local snap = inkast(side)
		-- At 4.2e-9 taps the planned rate lies below the old rounding
		-- tolerance, while the real launch lies just above it.
		for _, taps in ipairs { -1.25, -0.5, -4.2e-9, 0, 4.2e-9, 0.5, 1.25 } do
			local s, peer = session.restore(snap), session.restore(snap)
			s:setSpin(taps)
			local expected = s:aimView().controls.spin.launchRad
			local a = release(s)
			expect.eq(a.plan.spin, taps)
			expect.near(a.launch.spin, expected, 1e-12)
			local checked = tw.web.check.throw(peer, a)
			expect.truthy(checked.ok, checked.why)
			local other = json.decode(json.encode(a))
			other.plan.spin = taps + 0.25
			expect.eq(tw.web.check.throw(peer, other).ok, false)
			other.plan = nil
			expect.truthy(tw.web.check.throw(peer, other).ok)
			expect.truthy(peer:apply(a).ok)
			expect.eq(peer:hash(), s:hash())
			expect.eq(session.restore(peer:snapshot()):aimView().controls.spin.value, taps)
			local r = tw.web.replay.new { start = snap, log = { { a = a, h = s:hash() } }, checkThrows = true }
			expect.truthy(r:step().ok)
			local info = r:info()
			expect.eq(info.throwsChecked, 1)
			expect.eq(info.outOfBounds, false)
			expect.eq(info.differs, false)
		end
	end
end)
