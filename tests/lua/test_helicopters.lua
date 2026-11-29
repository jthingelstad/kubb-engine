-- The computer's helicopters (2026-11-28; docs/notes/computer-player.md "Rare helicopters").
-- autothrow.tune.tiltApart (built switched off, on at every level since 1.7.0) draws a baton's
-- sideways tilt apart from the
-- swing's shake, so a level's mistakes and the king shot's pressure no longer tilt it past
-- plan.tune.legalTiltDeg. The owner: "Helicopters in general are very rare"
-- (owner-2026-11-28#s19); the 150 real games score no illegal throw in 5,610 batons.
-- With the switch on (the default), each level's helicopters at the king, at a base kubb from 8 m and at
-- field kubbs 2, 4 and 6 m out stay under a ceiling over fixed seeds (choose only, no
-- physics), in the strength gate's style: the ceilings sit over a larger measurement
-- (tools/heliprobe.lua --n 20000), so an ordinary tuning change does not trip them and a
-- tilt that grows with the mistakes again does.
import "core/tw"
import "core/autothrow"
import "core/throwplan"

local autothrow, plan = tw.autothrow, tw.plan
local LEVELS = { "kid", "beginner", "club", "pro" }
local N = 2000

local function setup(target)
	local p
	local s = { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", surface = "grass" }
	if target == "king" then
		p = { id = "king", kind = "king", role = "king", x = 0, y = 4, toppled = false }
		s.kingShot = true
	elseif target == "base" then
		p = { id = "b1", kind = "kubb", role = "base", half = "B", x = 0, y = 8, toppled = false }
	else
		p = { id = "f1", kind = "kubb", role = "field", half = "B", x = 0, y = target, toppled = false }
	end
	s.pieces, s.targets = { p }, { p.id }
	return s
end

-- helicopters and the mean absolute tilt of n batons at target by level, seeds 1..n
local function count(target, level, n)
	local s, h, tilt = setup(target), 0, 0
	for seed = 1, n do
		local a = autothrow.choose(s, autothrow.rng(seed), 1, level)
		if a.legal == false then h = h + 1 end
		tilt = tilt + math.abs(a.tilt)
	end
	return h / n, tilt / n
end

local function withApart(on, fn)
	local t = autothrow.tune
	local was = t.tiltApart
	t.tiltApart = on and 1 or 0
	local ok, err = pcall(fn)
	t.tiltApart = was
	if not ok then error(err, 0) end
end

-- The ceilings, a share of batons, per level (the same at every target: the tilt is drawn
-- apart from the target's pressure). Measured over 20,000 seeds a cell with the switch on:
-- the rate is apart.heli plus the normal's tail past legalTiltDeg, under 0.01% at every level.
local CEIL = { kid = 0.035, beginner = 0.03, club = 0.008, pro = 0.005 }

test("helicopters: on by default since 1.7.0 (the hand's tilt apart from its shake)", function()
	expect.eq(autothrow.tune.tiltApart, 1)
end)

-- As the game throws: the default tune, no switch set.
test("helicopters: rare at every level and target", function()
	for _, l in ipairs(LEVELS) do
		for _, tg in ipairs({ "king", "base", 2, 4, 6 }) do
			local h, tilt = count(tg, l, N)
			local what = string.format("%s at %s: %.2f%% helicopters (ceiling %.1f%%), mean tilt %.1f", l,
				tostring(tg), 100 * h, 100 * CEIL[l], tilt)
			if os.getenv("HELI_PROBE") then print(what) end
			expect.truthy(h <= CEIL[l], what)
			expect.truthy(tilt < 10, what)
		end
	end
end)

test("helicopters: the king shot's pressure does not tilt the baton", function()
	for _, l in ipairs(LEVELS) do
		local hk, tk = count("king", l, N)
		local hf, tf = count(4, l, N)
		expect.truthy(math.abs(tk - tf) < 0.5, string.format("%s: king %.2f, field %.2f degrees", l, tk, tf))
	end
end)

-- Off, the hand is 1.5's: the king shot tilts with kingScale and beginner's and club's king
-- shots helicopter often. Pinned so the switch is seen to change something.
test("helicopters: off, beginner's and club's king shots helicopter (as 1.5 shipped)", function()
	withApart(false, function()
		expect.truthy(count("king", "beginner", 400) > 0.3)
		expect.truthy(count("king", "club", 400) > 0.2)
	end)
end)

-- The person's launch never takes a handTilt: plan.launch without one is the shake's tilt.
test("helicopters: a launch with no handTilt is the shake's tilt; with one, the hand's", function()
	local sol = plan.solve({ projectile = "baton", px = 0, py = 0, tx = 0, ty = 6, level = plan.levels.club }, {})
	local sw = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, shake = 0.3, smoothness = 0.7, pull = 1,
		how = "stopped" }
	local L0 = plan.launch(sol, sw, {}, {})
	local se = 0.3 * plan.levels.club.shakeGain
	expect.near(L0.tilt, plan.tune.shakeTiltDeg * se, 1e-9)
	local L1 = plan.launch(sol, sw, { handTilt = 4 }, {})
	expect.near(L1.tilt, 4, 1e-12)
	expect.eq(L1.legal, true)
	expect.near(L1.swivel, L0.swivel, 1e-12)
	expect.near(L1.speed, L0.speed, 1e-12)
	expect.near(L1.tumble, L0.tumble, 1e-12)
end)
