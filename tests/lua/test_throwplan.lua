-- The throw plan (core/throwplan, tw.plan): the power and loft scales, the
-- gauge's targets from a target, a stance and a plan, and the launch from a
-- measured swing. Swing results are written out here (the fields core/swing
-- reports), so nothing depends on core/swing. Real physics where it says so;
-- tolerances, not exact numbers.
import "core/throwplan"
import "core/flight"
import "core/drill"
import "core/world"
local plan, flight, drill, world = tw.plan, tw.flight, tw.drill, tw.world

local sqrt, abs, rad = math.sqrt, math.abs, math.rad

local function dist(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- A clean swing that hits the solution's targets dead center.
local function cleanSwing(sol, over)
	local r = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, smoothness = 1, shake = 0,
		pull = 1, how = "stopped" }
	for k, v in pairs(over or {}) do r[k] = v end
	if over and over.smoothness and not over.shake then r.shake = 1 - over.smoothness end
	return r
end

local function solve(projectile, px, py, tx, ty, release, level)
	return plan.solve({ projectile = projectile, px = px, py = py, tx = tx, ty = ty, release = release,
		level = level }, {})
end

-- ---------- the scales ----------

test("plan: the power scale hits its anchors, rises and inverts", function()
	expect.near(plan.reach(30), 0, 1e-9, "7 o'clock")
	expect.near(plan.reach(10), 0, 1e-9, "the dead zone")
	expect.near(plan.reach(90), 4, 1e-9, "9 o'clock")
	expect.near(plan.reach(120), 8, 1e-9, "10 o'clock")
	-- corner to corner, 9.4 m, about 10:20
	local corner = plan.backFor(sqrt(5 * 5 + 8 * 8))
	expect.truthy(corner > 125 and corner < 132, string.format("corner to corner at %.1f degrees", corner))
	expect.truthy(plan.reach(150) > 12, "11 o'clock is past any throw from the baseline")
	local last = -1
	for b = 30, 180, 2 do
		local R = plan.reach(b)
		expect.truthy(R > last or b == 30, "monotonic at " .. b)
		expect.near(plan.backFor(R), b, 1e-6, "inverse at " .. b)
		last = R
	end
	-- the speed carries the reach at the reference arc
	for _, b in ipairs { 60, 90, 120, 150 } do
		local _, ly = flight.predict(0, 0, 0, plan.tune.refLoftDeg, plan.speedFor(b))
		expect.near(ly, plan.reach(b), 1e-6, "speedFor carries reach at " .. b)
		expect.near(plan.backForSpeed(plan.speedFor(b)), b, 1e-6)
	end
	expect.eq(plan.speedFor(20), 0)
end)

test("plan: the loft scale is the line through 5 and 3 o'clock, and inverts", function()
	expect.near(plan.loftFor(30), 12, 1e-9)
	expect.near(plan.loftFor(90), 32, 1e-9)
	expect.near(plan.loftFor(135), 47, 1e-9)
	expect.near(plan.loftFor(150), 52, 1e-9)
	expect.near(plan.loftFor(180), 62, 1e-9)
	expect.near(plan.tune.refLoftDeg, plan.loftFor(90), 1e-9, "the reference arc is 3 o'clock")
	for rel = 15, 165, 15 do expect.near(plan.releaseFor(plan.loftFor(rel)), rel, 1e-9) end
	expect.eq(plan.loftFor(-100), plan.tune.loftMinDeg)
	-- the drive (0.16): under the knee a steeper line to loftAt0 at 6 o'clock
	expect.near(plan.loftFor(15), 7, 1e-9)
	expect.near(plan.loftFor(0), plan.tune.loftAt0, 1e-9)
	for rel = 0, 15, 2.5 do expect.near(plan.releaseFor(plan.loftFor(rel)), rel, 1e-9) end
	expect.eq(plan.loftFor(-100, true), plan.tune.lineMinDeg, "the one line keeps its floor")
	expect.eq(plan.loftFor(400), plan.tune.loftMaxDeg)
	expect.eq(plan.clampRelease(-5), 0, "a baton's from 6 o'clock (0.16: the drive)")
	expect.eq(plan.clampRelease(0, "kubb"), 15, "a thrown kubb's from half past 5, as before")
	expect.eq(plan.clampRelease(200), 165)
	expect.eq(plan.arcFor("drill"), 135)
	-- a baton's default release goes by the distance, never by the target's kind (Jamie,
	-- 2026-11-20); from 0.16 the line is lowered (the drive, owner-2026-11-22#s2) and the
	-- line before is plan.sharedArcFor, the computer's
	expect.near(plan.sharedArcFor(8), 60, 1e-9)
	expect.near(plan.sharedArcFor(5), 37.5, 1e-9)
	expect.near(plan.sharedArcFor(2), 15, 1e-9)
	expect.eq(plan.sharedArcFor(0.5), 15, "never under its floor")
	expect.eq(plan.sharedArcFor(30), 165, "never over the range")
	expect.eq(plan.arcFor("king", 4), plan.arcFor("field", 4), "the kind of target does not count")
	expect.near(plan.arcFor("baton", 1.5), 6, 1e-9, "1.5 m: the drive")
	expect.near(plan.arcFor("baton", 4), 13.6, 1e-9)
	expect.eq(plan.arcFor("baton", 0.5), 15, "point blank: the short bowl, as before")
	expect.near(plan.arcFor("baton", 6), plan.sharedArcFor(5), 1e-9, "at 6 m the line before's 5 m")
	expect.near(plan.arcFor("baton", 8), plan.sharedArcFor(8), 1e-9, "at 8 m as before")
	expect.eq(plan.arcFor("baton", 30), plan.sharedArcFor(30), "past 8 m the line before")
	expect.eq(plan.arcFor("base"), plan.arcFor("baton", 8), "no distance: a baseline throw")
end)

-- ---------- stance, snap, solve ----------

test("plan: the default stance is straight behind the target, as far forward as allowed", function()
	local o = {}
	plan.stance(1.2, 7, 0, 2.5, 2.4, o)
	expect.eq(o.x, 1.2); expect.eq(o.y, 2.5)
	plan.stance(-2.9, 7, 0, nil, 2.4, o)
	expect.eq(o.x, -2.4); expect.eq(o.y, 0)
end)

test("plan: snap finds the nearest standing target within the radius", function()
	local ts = { { x = -1, y = 8 }, { x = 0, y = 8 }, { x = 0.1, y = 7.9 }, { x = 0, y = 4 } }
	local p, i = plan.snap(0.05, 7.95, ts, #ts, 0.25)
	expect.eq(i, 3); expect.eq(p, ts[3])
	expect.eq(plan.snap(0, 6, ts, #ts, 0.25), nil)
	expect.eq(plan.snap(0, 8, ts, 1, 0.25), nil, "only the first n")
end)

test("plan: a 3 o'clock baton at the plan's backswing lands on a base kubb 8 m out", function()
	local sol = solve("baton", 0, 0, 1, 8, 90)
	expect.near(sol.loft, 32, 1e-9)
	expect.near(sol.back, 120 + 0.6, 1.5, "about 10 o'clock") -- 8.06 m out
	local L = plan.launch(sol, cleanSwing(sol), { projectile = "baton", tilt = 0 }, {})
	expect.near(L.speed, sol.speed, 1e-6)
	expect.near(L.loft, sol.loft, 1e-9)
	expect.truthy(L.legal and L.steady and L.over == 0)
	local lx, ly = flight.predict(0, 0, L.swivel, L.loft, L.speed)
	expect.truthy(dist(lx, ly, 1, 8) < 0.03, string.format("predicted landing %.3f m off", dist(lx, ly, 1, 8)))
	-- the same throw in core/world: it hits b and topples it; on an empty pitch it
	-- first touches the ground just short of the kubb (the baton's ends reach down
	-- before its center does)
	local w = world.new { surface = "grass", stakes = false, groundSeed = 1,
		pieces = { { id = "b", kind = "kubb", x = 1, y = 8, yaw = 0 } } }
	world.launchBaton(w, 0, 0, L.swivel, L.loft, L.speed, L.tumble, L.tilt)
	world.run(w)
	local res = world.result(w)
	expect.eq(res.firstHit and res.firstHit.with, "b", "first body hit")
	expect.eq(res.toppled[1], "b", "toppled")
	local e = world.new { surface = "grass", stakes = false, groundSeed = 1 }
	world.launchBaton(e, 0, 0, L.swivel, L.loft, L.speed, L.tumble, L.tilt)
	world.run(e, 2)
	local fc = e.firstContact
	local off = dist(fc.x, fc.y, 1, 8)
	expect.truthy(off < 0.35, string.format("first touches the ground %.2f m from the kubb", off))
end)

test("plan: a lower arc needs more backswing for the same target; farther needs more", function()
	local prev
	for _, rel in ipairs { 135, 90, 75, 60, 30 } do
		local s = solve("baton", 0, 0, 0, 7, rel)
		if prev then expect.truthy(s.back > prev, string.format("release %d needs more than the arc above", rel)) end
		prev = s.back
	end
	local a, b = solve("baton", 0, 0, 0, 5, 90), solve("baton", 0, 0, 0, 8, 90)
	expect.truthy(b.back > a.back)
	-- 4 m at 3 o'clock is 9 o'clock on the dial
	expect.near(solve("baton", 0, 4, 0, 8, 90).back, 90, 1e-6)
	-- swivel: a target to the right is a positive swivel, as core/flight takes it
	expect.truthy(solve("baton", 0, 0, 1, 8, 90).swivel > 0)
	expect.truthy(solve("baton", 0, 0, -1, 8, 90).swivel < 0)
end)

test("plan: the levels' targets narrow from kid to pro", function()
	expect.eq(#plan.LEVELS, 4)
	local wP, wR = math.huge, math.huge
	for _, name in ipairs(plan.LEVELS) do
		local s = solve("baton", 0, 0, 0, 8, 90, name)
		local lv = plan.levels[name]
		expect.near(s.powerHi - s.powerLo, 2 * lv.powerHalf, 1e-9)
		expect.near(s.releaseHi - s.releaseLo, 2 * lv.releaseHalf, 1e-9)
		expect.near((s.powerLo + s.powerHi) / 2, s.back, 1e-9)
		expect.truthy(s.powerHi - s.powerLo < wP and s.releaseHi - s.releaseLo < wR, name .. " narrower")
		wP, wR = s.powerHi - s.powerLo, s.releaseHi - s.releaseLo
	end
	local b = solve("baton", 0, 0, 0, 8, 90, "beginner")
	expect.eq(b.powerHi - b.powerLo, 30); expect.eq(b.releaseHi - b.releaseLo, 60)
	expect.eq(solve("baton", 0, 0, 0, 8, 90).level, plan.levels.club, "club by default")
end)

-- ---------- the launch ----------

test("plan: errors are forgiven inside a target and count in full past it, continuously", function()
	for _, name in ipairs(plan.LEVELS) do
		local lv = plan.levels[name]
		local sol = solve("baton", 0, 0, 0, 8, 90, name)
		local function at(over) return plan.launch(sol, cleanSwing(sol, over), nil, {}) end
		-- power: speed is continuous across both edges and steeper outside
		for _, sgn in ipairs { -1, 1 } do
			local edge = sol.back + sgn * lv.powerHalf
			local a, b = at { back = edge - sgn * 1e-6 }, at { back = edge + sgn * 1e-6 }
			expect.near(a.speed, b.speed, 1e-4, name .. " power edge")
			expect.eq(a.powerV, 0); expect.eq(b.powerV, sgn)
			local inside = abs(at { back = edge - sgn * 1 }.speed - a.speed)
			local outside = abs(at { back = edge + sgn * 1 }.speed - b.speed)
			expect.truthy(outside > inside * 1.2, name .. " steeper past the edge")
		end
		expect.truthy(at { back = sol.powerLo - 10 }.speed < sol.speed, "short")
		expect.truthy(at { back = sol.powerHi + 10 }.speed > sol.speed, "long")
		-- release: loft is continuous at the edges
		for _, sgn in ipairs { -1, 1 } do
			local edge = sol.release + sgn * lv.releaseHalf
			local a, b = at { releaseAngle = edge - sgn * 1e-6 }, at { releaseAngle = edge + sgn * 1e-6 }
			expect.near(a.loft, b.loft, 1e-4, name .. " release edge")
			expect.eq(a.releaseV, 0); expect.eq(b.releaseV, sgn)
		end
		-- inside the target the loft moves inGain of the release's error
		local d = lv.releaseHalf / 2
		expect.near(at { releaseAngle = sol.release + d }.loft - sol.loft,
			lv.inGain * d * (plan.loftFor(90) - plan.loftFor(30)) / 60, 1e-9)
	end
	expect.near(plan.shrink(0.5, 1, 0.3), 0.15, 1e-12)
	expect.near(plan.shrink(-3, 1, 0.3), -2.3, 1e-12)
end)

test("plan: the flick scales the speed; a sky ball leaves high", function()
	local sol = solve("baton", 0, 0, 0, 8, 90)
	local half = plan.launch(sol, cleanSwing(sol, { flickFrac = 0.5 }), nil, {})
	expect.near(half.speed, sol.speed * 0.5, 1e-9)
	local sky = plan.launch(sol, cleanSwing(sol, { releaseAngle = 185, how = "sky" }), nil, {})
	expect.eq(sky.releaseV, 1)
	expect.truthy(sky.loft > 65, string.format("sky ball at %.0f degrees", sky.loft))
	local _, ly = flight.predict(0, 0, 0, sky.loft, sky.speed)
	expect.truthy(ly < 6, string.format("and lands short (%.1f m)", ly))
	expect.eq(select(2, plan.verdictText(sky)), "HIGH")
end)

test("plan: shake tilts and pulls; overpower raises its costs; tilt and shake add to a helicopter", function()
	local sol = solve("baton", 0, 0, 0, 8, 90, "pro")
	local shaky = plan.launch(sol, cleanSwing(sol, { smoothness = 0.7, pull = 1 }), { tilt = 0 }, {})
	expect.near(shaky.tilt, 90 * 0.3, 1e-9)
	expect.truthy(shaky.swivel > sol.swivel and shaky.legal and not shaky.steady)
	local left = plan.launch(sol, cleanSwing(sol, { smoothness = 0.7, pull = -1 }), { tilt = 0 }, {})
	expect.truthy(left.tilt < 0 and left.swivel < sol.swivel)
	-- 30 degrees past the power target at pro doubles the costs
	local over = plan.launch(sol, cleanSwing(sol, { smoothness = 0.7, back = sol.powerHi + 30 }), { tilt = 0 }, {})
	expect.near(over.over, 1, 1e-9)
	expect.near(over.tilt, 2 * shaky.tilt, 1e-9)
	expect.truthy(over.swivel - sol.swivel > 1.9 * (shaky.swivel - sol.swivel))
	expect.truthy(not over.legal, "2 x 27 = 54 degrees: a helicopter")
	expect.eq(select(3, plan.verdictText(over)), "SHAKY")
	expect.eq(over.powerV, 1)
	-- under the power target nothing is overpowered
	expect.eq(plan.launch(sol, cleanSwing(sol, { back = sol.powerLo - 20 }), nil, {}).over, 0)
	-- a planned tilt and the shake add toward the limit, or take away
	local csol = solve("baton", 0, 0, 0, 8, 90, "club")
	local r = cleanSwing(csol, { smoothness = 0.6, pull = 1 }) -- 90 x 0.4 x 0.75 = 27
	expect.truthy(plan.launch(csol, r, { tilt = 0 }, {}).legal)
	expect.truthy(not plan.launch(csol, r, { tilt = 10 }, {}).legal)
	expect.truthy(plan.launch(csol, r, { tilt = -10 }, {}).legal)
	-- the same shake costs a beginner less than a pro
	local bsol = solve("baton", 0, 0, 0, 8, 90, "beginner")
	expect.truthy(plan.launch(bsol, cleanSwing(bsol, { smoothness = 0.8 }), nil, {}).tilt < shaky.tilt)
	-- with no nerves the tumble is the plan's: the shake alone does not turn it
	expect.near(shaky.tumble, sol.tumble, 1e-12)
	local p, rl, st = plan.verdictText(plan.launch(sol, cleanSwing(sol), nil, {}))
	expect.eq(p .. " " .. rl .. " " .. st, "ON ON STEADY")
end)

-- ---------- kubbs ----------

-- A drill launched on an empty grass pitch from the baseline (y = 0); returns
-- the kubb's body at rest.
local function drillRest(px, L, seed)
	local w = world.new { surface = "grass", stakes = false, groundSeed = seed }
	local b = world.launchDrill(w, "p", px, 0, L.swivel, L.loft, L.speed, L.noseDown, L.rollLand, L.spin,
		L.wobble)
	world.run(w)
	return b, w
end

test("plan: drill.solveAt at half past 1 (47 degrees) rests about on the target in real physics", function()
	-- A clean drill runs on from where it lands, a different way each throw
	-- (2026-11-16), and solveAt aims short by how far it runs on on average.
	-- Nine targets near to far, four grounds each: about on the target along
	-- the throw on average, half a metre or so off on average, never wildly.
	-- (When drills stopped dead, 2026-11-15: 0.04 m off on average.)
	local sum, worst, n, along = 0, 0, 0, 0
	for _, m in ipairs { { 0, 4.2 }, { 1.2, 4.5 }, { -1.5, 4.8 }, { 0, 6 }, { 1.5, 5.5 }, { -2, 6.5 },
			{ 0, 8 }, { -2, 7.5 }, { 1, 8.4 } } do
		for seed = 1, 4 do
			local sol = drill.solveAt(m[1], m[2], 0, 47)
			expect.near(sol.loft, 47, 1e-9)
			local t = drill.tune
			local b = drillRest(sol.x, { swivel = sol.swivel, loft = sol.loft, speed = sol.speed,
				noseDown = t.noseDownDeg, rollLand = 0, spin = t.spiral, wobble = 0 }, seed)
			local e = dist(b.x, b.y, m[1], m[2])
			sum, n = sum + e, n + 1
			along = along + (b.x - m[1]) * math.sin(sol.swivel) + (b.y - m[2]) * math.cos(sol.swivel)
			if e > worst then worst = e end
		end
	end
	expect.truthy(abs(along / n) < 0.25, string.format("rests %+.2f m along on average", along / n))
	expect.truthy(sum / n < 0.7, string.format("mean %.2f m off", sum / n))
	expect.truthy(worst < 2.5, string.format("worst %.2f m off", worst))
	-- drill.solve is drill.solveAt at the distance's loft
	local a, b = drill.solve(0.5, 6, 0), {}
	drill.solveAt(0.5, 6, 0, a.loft, b)
	expect.near(a.speed, b.speed, 1e-12); expect.near(a.swivel, b.swivel, 1e-12)
	-- a stance away from straight behind turns the swivel
	expect.truthy(drill.solveAt(0, 6, 0, 47, {}, -1).swivel > 0)
end)

test("plan: a planned drill from a stance rests on the target; spin and shake reach the body", function()
	local sol = solve("kubb", 0.5, 0, 0, 6, plan.arcFor("drill"))
	expect.near(sol.loft, 47, 1e-9)
	expect.truthy(sol.back > 95 and sol.back < 115, string.format("a 6 m drill at %.0f degrees back", sol.back))
	local L = plan.launch(sol, cleanSwing(sol), { projectile = "kubb", spin = 0 }, {})
	expect.near(L.speed, sol.speed, 1e-6)
	expect.truthy(L.legal and L.tumble == 0 and L.wobble == 0)
	expect.near(L.spin, drill.tune.spiral, 1e-9, "only the wrist's natural spiral")
	expect.eq(L.noseDown, drill.tune.noseDownDeg)
	-- (one ground until 2026-11-16, within 0.4 m: a lucky one. The run on is a
	-- different one every throw; over ten grounds it was 0.44 m off on average
	-- then, 0.73 with the air's drag before drill.tune.slide was measured again
	-- with it (bound 0.8 meanwhile), 0.38 since; 0.59 since an impact's
	-- friction is solved in the bounce, the run on shorter but wider)
	local off = 0
	for seed = 1, 10 do
		local b = drillRest(0.5, L, seed)
		off = off + dist(b.x, b.y, 0, 6) / 10
	end
	-- (0.75 from 0.11: an unspun drill is never caught, and a kubb that rolls on is
	-- no longer stopped by the turf's hold on its spin; bound 0.7 until then)
	expect.truthy(off < 0.85, string.format("rests %.2f m off on average", off))
	-- spin: + taps spin it clockwise from behind (as drill's CUT_A), on top of the spiral
	local R = plan.launch(sol, cleanSwing(sol), { projectile = "kubb", spin = 2 }, {})
	expect.near(R.spin, 2 * plan.tune.spinPerStep + drill.tune.spiral, 1e-9)
	-- a shaky drill wobbles, worse overpowered
	local s1 = plan.launch(sol, cleanSwing(sol, { smoothness = 0.5 }), { projectile = "kubb" }, {})
	local s2 = plan.launch(sol, cleanSwing(sol, { smoothness = 0.5, back = sol.powerHi + 20 }), { projectile = "kubb" }, {})
	expect.truthy(s1.wobble > 0 and s2.wobble > s1.wobble, string.format("wobble %.1f then %.1f", s1.wobble, s2.wobble))
	expect.truthy(s2.legal, "a kubb has no helicopter rule")
end)

test("plan: the power verdict counts the flick; a slow flick on the target is SLOW", function()
	local sol = solve("baton", 0, 0, 0, 8, 90)
	-- Jamie's first play-test throw (2026-11-15): back on the target, a 534 deg/s flick
	local L = plan.launch(sol, cleanSwing(sol, { flickFrac = 0.53 }), nil, {})
	expect.eq(L.powerV, -2)
	expect.eq((plan.verdictText(L)), "SLOW")
	-- short of the target with the backswing short too is SHORT
	L = plan.launch(sol, cleanSwing(sol, { back = sol.powerLo - 10, flickFrac = 0.53 }), nil, {})
	expect.eq(L.powerV, -1)
	-- a full flick on the target is ON; a little slow but inside is still ON
	expect.eq(plan.launch(sol, cleanSwing(sol), nil, {}).powerV, 0)
	expect.eq(plan.launch(sol, cleanSwing(sol, { flickFrac = 0.97 }), nil, {}).powerV, 0)
end)

test("plan: tilt goes to 20 degrees in 5 degree taps", function()
	expect.eq(plan.tune.tiltStepDeg, 5)
	expect.eq(plan.tune.tiltMaxDeg, 20)
	local sol = solve("baton", 0, 0, 0, 8, 90)
	local L = plan.launch(sol, cleanSwing(sol), { tilt = 20 }, {})
	expect.near(L.tilt, 20, 1e-9)
	expect.truthy(L.legal, "20 degrees planned with a steady swing is legal")
end)

test("plan: nerves are off unless asked for; on, the same swing draws the same miss", function()
	local sol = solve("baton", 0, 0, 0, 8, 90, "club")
	local clean = plan.launch(sol, cleanSwing(sol), nil, {})
	expect.near(clean.swivel, sol.swivel, 1e-12)
	expect.eq(clean.sideDeg, 0)
	expect.eq(clean.lenShare, 0)
	expect.eq(clean.sideV, 0)
	local a = plan.launch(sol, cleanSwing(sol), { nerves = true }, {})
	local b = plan.launch(sol, cleanSwing(sol), { nerves = true }, {})
	expect.truthy(a.sideDeg ~= 0 and a.lenShare ~= 0, "a clean swing still has nerves")
	expect.eq(a.sideDeg, b.sideDeg)
	expect.eq(a.lenShare, b.lenShare)
	expect.near(a.swivel, sol.swivel + rad(a.sideDeg), 1e-12)
	expect.near(a.speed, clean.speed * sqrt(1 + a.lenShare), 1e-9)
	-- another swing, another draw
	local c = plan.launch(sol, cleanSwing(sol, { back = sol.back + 1 }), { nerves = true }, {})
	expect.truthy(c.sideDeg ~= a.sideDeg)
	-- a stream: two draws from it
	local r1, r2 = plan.rng(7), plan.rng(7)
	local d = plan.launch(sol, cleanSwing(sol), { nerves = r1 }, {})
	local z1, z2 = r2.normal(1), r2.normal(1)
	expect.near(d.sideDeg, z1 * d.sdSide, 1e-12)
	expect.near(d.lenShare, z2 * d.sdLen, 1e-12)
	-- and a baton's third draw is its tumble: sdTurns turns over the planned flight
	local z3 = r2.normal(1)
	expect.near(d.tumble, sol.tumble + z3 * d.sdTurns * 2 * math.pi / sol.flightT, 1e-9)
end)

-- (the plan with the upright release, the square arrival off: on from 1.5.0 at club, pro and a person's meters, tests/lua/session/test_square.lua)
test("plan: the release sets the tumble, a turn over the flight inside the wrist's range", function() squareAt(0, function()
	-- a full throw at 8 m: one turn over the clean flight
	local sol = solve("baton", 0, 0, 0, 8, 90, "club")
	expect.near(sol.tumble * sol.flightT / (2 * math.pi), plan.levels.club.tumbleTurns, 1e-9)
	expect.near(plan.launch(sol, cleanSwing(sol), nil, {}).tumble, sol.tumble, 1e-12)
	-- a 2 m lob: the arm is slow and the wrist cannot add a whole turn
	local lob = solve("baton", 0, 0, 0, 2, 90, "club")
	expect.near(lob.tumble * lob.flightT / (2 * math.pi), 0.5, 0.03)
	expect.truthy(lob.tumble * lob.flightT / (2 * math.pi) < 0.8)
	-- a slow flick is a slow wrist: less turn
	local slow = plan.launch(sol, cleanSwing(sol, { flickFrac = 0.85 }), nil, {})
	expect.near(slow.tumble, 0.85 * sol.tumble, 1e-9)
	-- with nerves the turn varies throw to throw, seeded, and more for a beginner
	local function spread(level)
		local s = solve("baton", 0, 0, 0, 8, 90, level)
		local rng, sum, sq, n = plan.rng(5), 0, 0, 400
		for _ = 1, n do
			local turns = plan.launch(s, cleanSwing(s), { nerves = rng }, {}).tumble * s.flightT / (2 * math.pi)
			sum, sq = sum + turns, sq + turns * turns
		end
		local mean = sum / n
		return mean, sqrt(sq / n - mean * mean)
	end
	local cm, cs = spread("club")
	expect.near(cm, plan.levels.club.tumbleTurns, 0.03, "club: the habit on average")
	expect.near(cs, plan.levels.club.tumbleSd, 0.03)
	local bm, bs = spread("beginner")
	expect.near(bm, 0.62, 0.03)
	local _, ps = spread("pro")
	expect.truthy(bs > cs and ps < cs)
	-- a drilled kubb draws no tumble and keeps the computer's stream as before
	local k = solve("kubb", 0, 0, 0, 6, 135, "club")
	expect.eq(plan.launch(k, cleanSwing(k), { projectile = "kubb", nerves = plan.rng(9) }, {}).tumble, 0)
end) end)

test("plan: nerves grow with effort, roughness, overpower and level; the verdict names the side", function()
	local lv = plan.levels.club
	local near = solve("baton", 0, 0, 0, 4, 90, "club")
	local far = solve("baton", 0, 0, 0, 10, 90, "club")
	local sn = plan.nervesSd("club", near.back, 0, 1)
	local sf = plan.nervesSd("club", far.back, 0, 1)
	expect.truthy(sf > sn, "a longer throw is less true")
	expect.truthy(plan.nervesSd("club", far.back, 0.5, 1) > sf, "roughness")
	expect.truthy(plan.nervesSd("club", far.back, 0, 2) > sf, "overpower")
	-- (from 0.13 club's angle is pro's, 0.5; pro is still truer in length and in its swing)
	expect.truthy(plan.nervesSd("beginner", far.back, 0, 1) > sf and plan.nervesSd("pro", far.back, 0, 1) <= sf)
	local _, lenClub = plan.nervesSd("club", far.back, 0, 1)
	local _, lenPro = plan.nervesSd("pro", far.back, 0, 1)
	expect.truthy(lenPro < lenClub)
	expect.truthy(plan.nervesSd("club", near.back, 0, 1) >= lv.nervesDeg * plan.tune.effortMin - 1e-12)
	-- the fan widens with range, in metres more than in proportion
	local hn = plan.spread(near, 4)
	local hf = plan.spread(far, 10)
	expect.truthy(hf / hn > 10 / 4)
	local fan = plan.fan(far, 0, 0, 0, 10, nil, {})
	expect.near(fan.lx, -fan.rx, 1e-12)
	expect.near(math.abs(fan.rx), hf, 1e-12)
	expect.near(fan.ly, 10, 1e-12)
	-- sideV: right is +, within straightM straight
	local o = plan.launch(far, cleanSwing(far), { nerves = plan.rng(3) }, {})
	local want = o.sideM > plan.tune.straightM and 1 or (o.sideM < -plan.tune.straightM and -1 or 0)
	expect.eq(o.sideV, want)
	expect.eq(o.sideV == 1, o.swivel > far.swivel and abs(o.sideM) > plan.tune.straightM)
	expect.eq(plan.sideText(-1), "PULLED LEFT")
	expect.eq(plan.sideText(0), "STRAIGHT")
	expect.eq(plan.sideText(1), "PULLED RIGHT")
	expect.eq(select(4, plan.verdictText(o)), plan.sideText(o.sideV))
end)

test("arm: the forearm leaves with the speed and direction of the two moving links", function()
	local t = plan.tune
	local flex0, ratio0 = t.elbowFlexDeg, t.elbowRateRatio
	local ok, message = pcall(function()
		local upper, fore = t.upperArmM, t.armR - t.upperArmM
		for _, q in ipairs({ {0,0}, {15,-0.3}, {24,0.25}, {30,-1} }) do
			t.elbowFlexDeg, t.elbowRateRatio = q[1], q[2]
			local shoulder, elbow, rate = math.rad(17), math.rad(q[1]), 8
			local function hand(time)
				local a = shoulder + rate * time
				local b = a + elbow + q[2] * rate * time
				return upper * math.sin(a) + fore * math.sin(b), -upper * math.cos(a) - fore * math.cos(b)
			end
			local dt = 1e-6
			local x1, z1 = hand(-dt)
			local x2, z2 = hand(dt)
			local vx, vz = (x2-x1)/(2*dt), (z2-z1)/(2*dt)
			expect.near(plan.armRate(math.sqrt(vx*vx + vz*vz)), rate * (1+q[2]), 1e-7)
			expect.near(plan.armTip(math.deg(math.atan(vz, vx))), shoulder + elbow + math.rad(t.gripDeg), 1e-7)
		end
	end)
	t.elbowFlexDeg, t.elbowRateRatio = flex0, ratio0
	assert(ok, message)
end)

test("arm: joint errors add at the hand and a faster forward stroke reduces cant", function()
	local t = plan.tune
	local d = t.armR - t.upperArmM
	expect.near(plan.armPathCant(0, 0, 1), 0, 1e-12)
	expect.near(plan.armPathCant(0.05, 0, 1), math.deg(math.atan(0.05)), 1e-12)
	expect.near(plan.armPathCant(0, 0.05, 1), math.deg(math.atan(0.05*d/t.armR)), 1e-12)
	expect.near(plan.armPathCant(0.05, -0.05*t.armR/d, 1), 0, 1e-12)
	expect.truthy(plan.armPathCant(0.1, 0.03, 1) < plan.armPathCant(0.1, 0.03, 0.8))
end)

test("arm: a novice can use a wrist without planning a square arrival", function()
	for _, level in ipairs { "kid", "beginner" } do
		local q = { projectile = "baton", px = 0, py = 0, tx = 0, ty = 6, release = 60, level = level }
		local ordinary = plan.solve(q, {})
		expect.truthy(not ordinary.arm)
		q.arm = true
		local sol = plan.solve(q, {})
		expect.truthy(sol.arm)
		local rate = plan.armRate(sol.speed)
		local wrist = 2 * math.pi * plan.level(level).tumbleTurns / sol.flightT - rate
		local limit = plan.tune.wristRateMax
		expect.near(sol.wristRate, math.max(-limit, math.min(limit, wrist)), 1e-9)
		local L = plan.launch(sol, cleanSwing(sol), {}, {})
		expect.near(L.tip, plan.armTip(sol.release), 1e-9)
		expect.near(L.tumble, plan.armRate(L.speed) + sol.wristRate, 1e-9)
	end
end)

test("arm: lateral speed uses the vertical lever of each link", function()
	local t = plan.tune
	local flex, ratio = t.elbowFlexDeg, t.elbowRateRatio
	local ok, message = pcall(function()
		t.elbowFlexDeg, t.elbowRateRatio = 23, -0.4
		local shoulder = math.rad(17)
		local elbow = shoulder + math.rad(23)
		local upper, lower = t.upperArmM, t.armR - t.upperArmM
		local vx = upper * math.cos(shoulder) + lower * 0.6 * math.cos(elbow)
		local vz = upper * math.sin(shoulder) + lower * 0.6 * math.sin(elbow)
		local lateral = 0.08 * upper * math.cos(shoulder) + 0.12 * lower * math.cos(elbow)
		local actual = plan.armPathCant(0.08, 0.04, 1, math.deg(math.atan(vz, vx)))
		expect.near(actual, math.deg(math.atan(lateral, math.sqrt(vx*vx + vz*vz))), 1e-9)
		t.elbowFlexDeg, t.elbowRateRatio = 0, -1 - upper/lower
		expect.truthy(not pcall(plan.armRate, 5), "a stationary hand cannot give the requested speed")
	end)
	t.elbowFlexDeg, t.elbowRateRatio = flex, ratio
	assert(ok, message)
end)

test("arm: a crouched drive checks the wrist continuously across both short-throw boundaries", function()
	local t, old = plan.tune, plan.tune.armBowl
	local ok, message = pcall(function()
		t.armBowl = 1
		for _, level in ipairs { "kid", "club" } do
			for _, boundary in ipairs { flight.tune.nearTurnM, flight.tune.nearM } do
				local launches = {}
				for _, side in ipairs { -1, 1 } do
					local q = { arm = true, projectile = "baton", px = 1, py = 4, tx = 1,
						ty = 4 + boundary + side * 0.0001, aimZ = plan.aimZFor("kubb"), level = level, release = 0 }
					local sol = plan.solve(q, {})
					expect.truthy(sol.arm)
					local L = plan.launch(sol, cleanSwing(sol), {}, {})
					expect.near(L.tip, plan.armTip(sol.release) + sol.handTip, 1e-8)
					expect.truthy(math.abs(sol.wristRate) <= t.wristRateMax + 1e-10)
					launches[#launches+1] = L
				end
				expect.near(launches[1].tip, launches[2].tip, 0.002)
				expect.near(launches[1].tumble, launches[2].tumble, 0.002)
			end
		end
		-- Deliberately start too low on a flat pitch. The measured orientation
		-- determines how high the hand needs to be; horizontal velocity is intact.
		local w = world.new { fixtures = false, stakes = false }
		local b = world.launchBaton(w, 0, 0, 0, 0, 3, 1, 0, "baton", 0.06, 0.1, 0.2)
		expect.near(tw.body.lowestZ(b), flight.tune.nearLow, 1e-9)
		expect.near(b.vy, 3, 1e-9)
	end)
	t.armBowl = old
	assert(ok, message)
end)

test("wrist: held wood follows angular impulse about a moving joint", function()
	local t = plan.tune
	local K, B, flex, ratio = t.wristK, t.wristB, t.elbowFlexDeg, t.elbowRateRatio
	local ok, problem = pcall(function()
		t.elbowFlexDeg, t.elbowRateRatio = 0, 0
		local back, stop, speed, loft = 60, 30, 5, 24
		local turn = -speed / t.armR
		local time = 2 * rad(back + stop) * t.armR / speed
		local accel = turn / time
		local start = rad(t.gripDeg - loft) - turn * time / 2
		local k = tw.body.kinds.baton
		local inertia = t.handInertia + tw.body.inertia(k, tw.body.massOf("baton", k))
		for _, kb in ipairs { {0,0}, {0,0.04}, {1.41,0.04}, {1.41,2*sqrt(inertia*1.41)}, {1.41,0.25} } do
			t.wristK, t.wristB = kb[1], kb[2]
			-- Direct integration of the absolute angle from joint torque,
			-- with no use of the relative-coordinate solution in heldBaton.
			local angle, rate, dt = start, 0, time / 2500
			local function torque(at, a, w)
				local neutral = start + accel * at * at / 2
				return (t.wristK * (neutral-a) + t.wristB * (accel*at-w)) / inertia
			end
			for i = 0, 2499 do
				local at = i * dt
				local a0 = torque(at, angle, rate)
				local wm = rate + a0 * dt / 2
				local am = torque(at+dt/2, angle+rate*dt/2, wm)
				angle, rate = angle + wm*dt, rate + am*dt
			end
			local tip, spin = plan.heldBaton(back, stop, speed, loft)
			expect.near(tip, angle, 1e-5)
			expect.near(spin, rate, 1e-4)
			if t.wristK == 0 and t.wristB == 0 then expect.near(spin, 0, 1e-12) end
		end
	end)
	t.wristK, t.wristB, t.elbowFlexDeg, t.elbowRateRatio = K, B, flex, ratio
	assert(ok, problem)
end)

test("an eccentric baton returns its measured grip point and speed at release", function()
	local t = plan.tune
	local old, dyn = t.batonLever, t.wristDynamics
	local ok, message = pcall(function()
		t.wristDynamics = 1
		for _, lever in ipairs { -0.09, 0, 0.09 } do
			t.batonLever = lever
			for _, tilt in ipairs { -35, 0, 45 } do
				local w = world.new { fixtures = false, stakes = false }
				local yaw, loft, speed, spin, tip = 0.71, 31, 7.2, -6.3, -0.82
				local x, y, z = 0.6, 0.7, 0.58
				local b = world.launchBaton(w, x, y, yaw, loft, speed, spin, tilt, "baton", z, 0, tip)
				local rx, ry, rz = -lever*b.r13, -lever*b.r23, -lever*b.r33
				expect.near(b.x+rx, x); expect.near(b.y+ry, y); expect.near(b.z+rz, z)
				expect.near(b.vx + b.wy*rz-b.wz*ry, speed*math.cos(rad(loft))*math.sin(yaw))
				expect.near(b.vy + b.wz*rx-b.wx*rz, speed*math.cos(rad(loft))*math.cos(yaw))
				expect.near(b.vz + b.wx*ry-b.wy*rx, speed*math.sin(rad(loft)))
				local fl = flight.launch(flight.new(), x,y,yaw,loft,speed,spin,tilt,z,0,tip,b)
				expect.eq(fl.x,b.x); expect.eq(fl.vz,b.vz)
			end
		end
	end)
	t.batonLever, t.wristDynamics = old, dyn
	assert(ok, message)
end)

test("a timed forward stroke matches its midpoint, release speed and loaded wrist", function()
	local p, t = tw.plan, tw.plan.tune
	local drive, lever, flex, ratio = t.strokeDrive, t.batonLever, t.elbowFlexDeg, t.elbowRateRatio
	local ok, err = pcall(function()
		t.strokeDrive, t.batonLever, t.elbowFlexDeg, t.elbowRateRatio = 1, 0, 0, 0
		local back, stop, speed = 65, 42, 8
		local travel = math.rad(back + stop)
		local duration = 2 * travel * t.armR / speed
		local r = {strokeTime = duration, strokeMid = 0.25, strokeBack = back}
		local tip0, spin0 = p.heldBaton(back, stop, speed, 35)
		-- With constant acceleration the timing reconstructs the original
		-- quadratic. Its integrated wrist agrees with the closed solution.
		local tip, spin = p.heldBaton(back, stop, speed, 35, nil, nil, r)
		expect.near(tip, tip0, 0.002)
		expect.near(spin, spin0, 0.025)
		for _,mid in ipairs {0.12, 0.25, 0.5, 0.76, 0.94} do
			r.strokeMid = mid
			local last = 0
			for i = 0, 100 do
				local x = p.strokeFraction(r, stop, speed, i/100)
				expect.truthy(x >= last-1e-9)
				if i == 0 then expect.near(x, 0) elseif i == 50 then expect.near(x, mid) end
				last = x
			end
			expect.near(last, 1)
			expect.near((1-p.strokeFraction(r, stop, speed, 1-1e-6))/1e-6, 2, 0.0002)
		end
		r.strokeMid = 0.5
		local tip1, spin1 = p.heldBaton(back, stop, speed, 35, nil, nil, r)
		r.strokeTime = duration * 1.4
		local tip2, spin2 = p.heldBaton(back, stop, speed, 35, nil, nil, r)
		expect.truthy(math.abs(tip0-tip1) > 0.01 and math.abs(spin0-spin1) > 0.1)
		expect.truthy(math.abs(tip1-tip2) > 1e-4 and math.abs(spin1-spin2) > 0.1)
	end)
	t.strokeDrive, t.batonLever, t.elbowFlexDeg, t.elbowRateRatio = drive, lever, flex, ratio
	if not ok then error(err) end
end)

test("the clean loaded arm puts the centre of the released baton through the intended plane", function()
	local t = plan.tune
	local trial = { armR=.62, upperArmM=.30, elbowFlexDeg=15, elbowRateRatio=-.3,
		batonLever=.045, armBowl=1, wristDynamics=1, jointDrive=1, jointAim=1 }
	local old = {}
	for k,v in pairs(trial) do old[k], t[k] = t[k], v end
	local ok, message = pcall(function()
		for _, dist in ipairs { 4, 6, 8 } do
			local w = world.new { fixtures=false, stakes=false }
			local sol = plan.solve({ arm=true, projectile="baton", tx=0, ty=dist, px=0, py=0,
				release=45, level="club", aimZ=plan.aimZFor("kubb"), law=w.law }, {})
			local launch = plan.launch(sol, cleanSwing(sol), {}, {})
			local b = world.launchBaton(w, 0,0,launch.swivel,launch.loft,launch.speed,launch.tumble,
				launch.tilt,"test",launch.handZ,launch.handFwd,launch.tip)
			local z = flight.heightAt(dist-b.y,b.z,b.vy,b.vz,flight.tune.dragK.baton,w.law)
			expect.near(z,sol.aimZ,0.002)
		end
	end)
	for k,v in pairs(old) do t[k]=v end
	assert(ok,message)
end)

test("the clean inkast plans its strength from centre velocity and the ground's run-on", function()
	local t=plan.tune
	local trial={armR=.62,upperArmM=.30,elbowFlexDeg=15,elbowRateRatio=-.3,
		batonLever=.045,armDrill=1,jointDrive=1,jointInkast=1,jointBackDeg=65,
		jointPace=1,jointFollowTime=.06,strokeDrive=1,wristDynamics=1}
	local old,gripEnd,gripSide={},world.tune.drillGripEnd,world.tune.drillGripSide
	for k,v in pairs(trial) do old[k],t[k]=t[k],v end
	old.jointDrillAim=t.jointDrillAim
	world.tune.drillGripEnd,world.tune.drillGripSide=1,.25
	local ok,err=pcall(function()
		local q={projectile="kubb",level="pro",px=1,py=0,tx=.8,ty=5.2,release=110,spin=0,surface="sand",armPace=1450}
		local function miss(enabled)
			t.jointDrillAim=enabled
			local sol=plan.solve(q,{})
			local stroke=plan.typicalStroke(sol.back,sol.release,q.armPace,{})
			local L=plan.drillGrip(sol,sol.speed,sol.loft,1,1,0,{},sol.back,sol.release,stroke)
			local x,y,z,_,_,_,_,vx,vy,vz=world.drillLaunchState(q.px,q.py,sol.swivel,L.loft,L.speed,
				L.noseDown,L.rollLand,L.spin,L.wobble,0,0,0,0,L.handZ,L.handFwd)
			local h=sqrt(vx*vx+vy*vy)
			local angle=math.atan(vz,h)
			local R=flight.carry(sqrt(h*h+vz*vz),angle,z-drill.tune.landZ,flight.tune.dragK.kubb)
			local ahead=R+drill.slideFor(math.deg(angle),q.surface,0,R)
			local right=drill.rollFor(math.deg(angle),q.surface,0,R)
			return dist(x+(vx*ahead+vy*right)/h,y+(vy*ahead-vx*right)/h,q.tx,q.ty)
		end
		local before,after=miss(0),miss(1)
		expect.truthy(after<before, string.format("before %.3f, after %.3f",before,after))
	end)
	for k,v in pairs(old) do t[k]=v end
	world.tune.drillGripEnd,world.tune.drillGripSide=gripEnd,gripSide
	if not ok then error(err) end
end)
