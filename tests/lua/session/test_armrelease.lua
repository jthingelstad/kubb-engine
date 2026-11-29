-- The arm's release (1.8.0; plan.tune "The arm's release", docs/notes/throw.md): with the
-- pointer tune (tune/faithfulplan.lua) a person's baton on the Easy, Standard and Hard meters
-- leaves a hinged hand: it leans by the arm's angle at the stop the swing measured and turns
-- at the arm's rate for its launch speed, each plus the wrist's setting the plan chose so the
-- planned swing arrives level and end on (plan.wristFor). Line, length and
-- loft keep the meter's forgiveness; the lean and the turn take none. The check's side is in
-- test_check.lua ("check: the arm's release").
-- tests/lua/test_coredefaults.lua pins the other half: no core table has it.
import "session/session"
import "session/throw"
import "core/throwplan"
import "core/world"
tw.web.session.useTune("pointer")
local plan, world, throw = tw.plan, tw.world, tw.web.throw
local abs, pi, sin, cos = math.abs, math.pi, math.sin, math.cos

local PY = 1
local function solveAt(d, meter, release)
	local q = { projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d, release = release or plan.arcFor("baton", d),
		meter = meter or plan.meter(), aimZ = plan.aimZFor("kubb") }
	return plan.solve(q, {}), q
end
local function swingAt(sol, dBack, dRel, flick, shake, pull)
	shake = shake or 0
	return { back = sol.back + (dBack or 0), releaseAngle = sol.release + (dRel or 0), flickFrac = flick or 1,
		smoothness = 1 - shake, shake = shake, pull = pull or 1, how = "stopped" }
end
-- the baton's attitude as the world finds its first touch of the lone kubb (throw.arrivalOf)
local function arrive(sol, L, d)
	local w = world.new { surface = "grass", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = PY + d } } }
	local b = world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton", sol.handZ, sol.handFwd,
		L.tip or sol.handTip)
	local att
	w.onContact = function(_, a, o)
		if o and not att and (a == b or o == b) then att = throw.arrivalOf(b, sin(L.swivel), cos(L.swivel)).att end
	end
	for _ = 1, 8 * 240 do
		world.step(w)
		if world.isAtRest(w) then break end
	end
	return att, w.byId.k.toppled
end

test("arm: on for a person's Easy, Standard and Hard meters only, never the Kid meter or a computer", function()
	for _, n in ipairs { "easy", "standard", "hard" } do expect.truthy(plan.armFor(plan.meters[n]), n) end
	expect.truthy(not plan.armFor(plan.meters.kid), "kid meter")
	for _, n in ipairs(plan.LEVELS) do expect.truthy(not plan.armFor(plan.levels[n]), n) end
end)

test("arm: the same swing gives the same launch, bit for bit", function()
	local sol = solveAt(6)
	local sw = swingAt(sol, 2.5, -3.25, 0.97, 0.08, -1)
	local a = plan.launch(sol, sw, { nerves = true }, {})
	local b = plan.launch(sol, sw, { nerves = true }, {})
	for _, k in ipairs { "speed", "loft", "swivel", "tilt", "tumble", "tip" } do expect.eq(a[k], b[k], k) end
end)

test("arm: the lean is the arm's angle at the stop and the turn the arm's rate for the speed plus the wrist's", function()
	for _, d in ipairs { 4, 6, 8 } do
		local sol = solveAt(d)
		expect.truthy(sol.arm, "planned with the arm at " .. d)
		for _, dr in ipairs { -4, 0, 3 } do
			local L = plan.launch(sol, swingAt(sol, 1, dr, 0.95), { nerves = true }, {})
			expect.near(L.tip, math.rad(sol.release + dr + plan.tune.gripDeg), 1e-12, "lean")
			expect.near(L.tumble, L.speed / plan.tune.armR + sol.wristRate, 1e-12, "turn: the arm's and the wrist's")
		end
	end
end)

test("arm: line, length and loft are as the square arrival's for the same swing (the bars' forgiveness, unchanged)", function()
	local M = plan.meters.standard
	for _, d in ipairs { 4, 8 } do
		local sol = solveAt(d)
		M.arm = 0
		local sol0 = solveAt(d)
		M.arm = 1
		-- (a piece's aim height goes by the predicted arrival, so the line is compared on an
		-- empty spot, where neither plan moves the aim)
		local q = { projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d, release = plan.arcFor("baton", d),
			meter = plan.meter(), aimZ = 0 }
		sol = plan.solve(q, {})
		M.arm = 0
		sol0 = plan.solve(q, {})
		M.arm = 1
		for _, sw in ipairs { swingAt(sol, 1.5, -2, 1, 0.1), swingAt(sol, -1, 1.5, 1, 0.2, -1) } do
			local a = plan.launch(sol, sw, { nerves = true }, {})
			local b = plan.launch(sol0, sw, { nerves = true }, {})
			for _, k in ipairs { "speed", "loft", "swivel", "tilt" } do expect.eq(a[k], b[k], k .. " at " .. d) end
		end
	end
end)

test("arm: the plan's wrist brings a perfect swing in level and end on at every range, and it fells the kubb", function()
	for _, d in ipairs { 3, 4, 5, 6, 7, 8 } do
		local sol = solveAt(d)
		expect.near(plan.wrapArrival(sol.arrival), 0, 1e-9, "predicted level at " .. d)
		expect.truthy(abs(sol.wristRate) < plan.tune.wristRateMax, "inside the wrist's range at " .. d)
		expect.eq(sol.wristAngle, 0)
		local L = plan.launch(sol, swingAt(sol), { nerves = true }, {})
		expect.near(L.tumble, L.speed / plan.tune.armR + sol.wristRate, 1e-12, "arm plus wrist")
		local att, fell = arrive(sol, L, d)
		expect.truthy(att and abs(att - 90) < 10, "arrived within 10 degrees of level at " .. d .. ": " .. tostring(att))
		expect.truthy(fell, "felled at " .. d)
	end
end)

test("arm: a wrist that cannot reach square takes its range's end, and the plan says where it arrives", function()
	local was = plan.tune.wristRateMax
	plan.tune.wristRateMax = 0.5
	local ok, err = pcall(function()
		local sol = solveAt(5)
		expect.near(abs(sol.wristRate), 0.5, 1e-12, "the range's end")
		expect.truthy(abs(plan.wrapArrival(sol.arrival)) > 0.1, "not level, and said so")
	end)
	plan.tune.wristRateMax = was
	if not ok then error(err, 0) end
end)

test("arm: a release late inside its bar arrives turned further than one early", function()
	for _, d in ipairs { 4, 6, 8 } do
		local sol = solveAt(d)
		local h = 0.8 * sol.level.releaseHalf
		local early = arrive(sol, plan.launch(sol, swingAt(sol, 0, -h), { nerves = true }, {}), d)
		local late = arrive(sol, plan.launch(sol, swingAt(sol, 0, h), { nerves = true }, {}), d)
		expect.truthy(early and late and early < 90 and late > 90 and late - early > h,
			("at %g m early %s, late %s"):format(d, tostring(early), tostring(late)))
	end
end)

test("arm: a softer flick turns the baton slower with the speed it loses", function()
	local sol = solveAt(8)
	local full = plan.launch(sol, swingAt(sol, 0, 0, 1), { nerves = true }, {})
	local soft = plan.launch(sol, swingAt(sol, 0, 0, 0.9), { nerves = true }, {})
	expect.truthy(soft.tumble < full.tumble and soft.speed < full.speed)
	local w = sol.wristRate
	expect.near((soft.tumble - w) / (full.tumble - w), soft.speed / full.speed, 1e-12, "the arm's part with the speed")
end)

test("arm: a steady swing's cant is the shake's as before and never a helicopter", function()
	local sol = solveAt(8)
	for _, shake in ipairs { 0, 0.05, 0.15, 0.2499 } do
		for _, pull in ipairs { -1, 1 } do
			local L = plan.launch(sol, swingAt(sol, 0, 0, 1, shake, pull), { nerves = true, tilt = 20 * pull }, {})
			expect.truthy(L.legal and abs(L.tilt) <= plan.tune.legalTiltDeg, "steady " .. shake)
		end
	end
end)

test("arm: the swing plane's measured tilt (a touch stroke's cant) cants the baton, never the line", function()
	local sol = solveAt(8)
	local sw = swingAt(sol, 0, 0, 1, 0.05, 1)
	local a = plan.launch(sol, sw, { nerves = true }, {})
	sw.cantDeg = 12.5
	local b = plan.launch(sol, sw, { nerves = true }, {})
	expect.near(b.tilt - a.tilt, 12.5, 1e-12, "the cant adds to the tilt")
	for _, k in ipairs { "speed", "loft", "swivel", "tumble", "tip" } do expect.eq(a[k], b[k], k) end
	expect.eq(b.cant, 12.5)
	sw.cantDeg = 40
	expect.eq(plan.launch(sol, sw, { nerves = true }, {}).legal, false, "a stroke 40 degrees off its line helicopters")
end)

test("arm: touch's cant is the stroke's own angle over the flick's window", function()
	import "session/touch"
	local touch = tw.web.touch
	local g = { hx = {}, hy = {}, hn = 0 }
	for i = 1, 10 do g.hn = i; g.hx[i] = 0.5 + 0.01 * i; g.hy[i] = 0.8 - 0.02 * i end
	expect.near(touch.cantOf(g), math.deg(math.atan(0.01, 0.02)), 1e-9, "a straight stroke's angle")
	for i = 1, 10 do g.hx[i] = 0.5 end
	expect.eq(touch.cantOf(g), 0, "no sideways motion, no cant")
	-- the last ticks only sideways (a slide before the lift): 90, the most a stroke gives
	for i = 1, 10 do g.hx[i] = 0.5 + 0.01 * i; g.hy[i] = 0.3 end
	expect.near(touch.cantOf(g), 90, 1e-12, "all sideways")
end)

