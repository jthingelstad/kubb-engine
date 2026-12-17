-- The two-tap throw lets down at 175 degrees, before the old crank's
-- backswing limit. A slower line has to come from ARC, not extra speed.
import "session/api"
import "session/check"
tw.web.session.useTune("pointer")
local S, T, P, J = tw.web.session, tw.web.throw, tw.plan, tw.web.json
local function trial(name, run)
	test("timed POWER: " .. name, function()
		local old, height, hand = T.tune.timedLimit, T.tune.fixedAimHeight, P.tune.flatHand
		T.tune.timedLimit, T.tune.fixedAimHeight, P.tune.flatHand = true, true, 1
		local ok, err = pcall(run)
		T.tune.timedLimit, T.tune.fixedAimHeight, P.tune.flatHand = old, height, hand
		if not ok then error(err, 0) end
	end)
end

trial("the floor follows the stance and keeps the chosen ARC", function()
	local s = S.new { mode = "practice", scene = "day" }
	s:setTarget(1.5, 8, false)
	s:setStance(1.5, 0)
	s:setArc(15)
	local baseline = s.ts.sol.back
	expect.truthy(baseline < 175)
	s:setStance(1.5, -0.8)
	local a = s:aimView()
	expect.eq(a.controls.arc.value, a.controls.arc.min)
	expect.eq(a.plan.release, a.controls.arc.min)
	expect.truthy(a.plan.release > 15 and a.plan.release < 15 + P.tune.arcStepDeg)
	expect.near(a.plan.back, T.timedBackLimit(), 1e-5)
	expect.eq(s.ts.release, 15)
	s:setStance(1.5, 0)
	expect.eq(s.ts.sol.release, 15)
	expect.eq(s.ts.sol.back, baseline)
	s:setStance(1.5, -0.8)
	s:stepArc(1)
	expect.near(s.ts.sol.release, a.plan.release + P.tune.arcStepDeg, 1e-7)
	s:setDrill(true)
	expect.eq(s.ts.arcMin, P.tune.driveKneeDeg)
end)

trial("near shots through the full legal diagonal fit every scene", function()
	for _, scene in ipairs(tw.scenes.list) do
		local s = S.new { mode = "practice", scene = scene.id, surface = scene.surface }
		local w = T.tune.halfWidth
		local far = tw.drill.tune.markerFar
		s:setTarget(w, far, false)
		s:setStance(-w, -T.tune.backMax)
		local longest = math.sqrt((2*w)^2 + (far + T.tune.backMax)^2)
		expect.near(s.ts.sol.dist, longest, 1e-8, scene.id)
		for _, d in ipairs { 1, 1.5, 2, 4, 8, 8.19, 8.2, 8.8, 9.5, 11, longest } do
			local q = { projectile = "baton", px = 0, py = 0, tx = 0, ty = d,
				law = s.ts.law, meter = P.meter(), aimZ = P.aimZFor("kubb"), release = 80 }
			local f, raised = P.arcFloor(q, T.timedBackLimit())
			expect.eq(q.release, 80)
			if raised then
				q.release = f - 0.001
				expect.truthy(P.solve(q, {}).back > T.timedBackLimit(), scene.id .. " " .. d)
			end
			for _, r in ipairs { f, (f + 165) / 2, 165 } do
				q.release = r
				expect.truthy(P.solve(q, {}).back < 175, scene.id .. " " .. d .. " " .. r)
			end
		end
	end
	-- Even the most efficient arc cannot carry to this out-of-domain
	-- target. Never invent power or turn the whole slider into one point.
	local q = { projectile = "baton", px = 0, py = 0, tx = 0, ty = 25, meter = P.meter(), release = 120 }
	expect.eq(P.arcFloor(q, T.timedBackLimit()), P.arcFloor(q))
	expect.eq(q.release, 120)
end)

local function timed(s, back, stop)
	local points = { { phase = "down", timed = true, x = 0, y = 0, t = 0 },
		{ x = 0, y = back / 600, t = 0.3 }, { x = 0, y = back / 600, t = 0.4 } }
	local n = math.ceil((back + stop) / 1300 * 120)
	for i = 1, n do
		local a = (back + stop) * i / n
		points[#points + 1] = { phase = i == n and "up" or nil, x = 0, y = (back - a) / 600, t = 0.4 + a / 1300 }
	end
	return s:frame { touch = points, slice = true }
end

trial("both pitch frames accept a centred tap through replay and restore", function()
	for _, side in ipairs { "A", "B" } do
		local s = S.new { mode = "match", first = side, seed = 7,
			start = { year = 2026, month = 12, day = 17, hour = 8, min = 0 } }
		local snap = s:snapshot()
		local peer = S.restore(snap)
		s:setTarget(2.5, 8.6, false)
		s:setStance(-2.5, -3)
		s:setArc(0)
		local p = s:aimView().plan
		local out = timed(s, (p.powerLo + p.powerHi) / 2, p.release)
		local a = J.decode(J.encode(assert(out.action)))
		expect.truthy(a.swing.back < 175)
		expect.eq(a.verdicts.powerV, 0)
		expect.eq(a.verdicts.releaseV, 0)
		expect.truthy(tw.web.check.throw(peer, a).ok)
		local inferred = J.decode(J.encode(a))
		inferred.plan, inferred.swing.cant = nil, nil
		expect.truthy(tw.web.check.throw(peer, inferred).ok)
		out.later()
		expect.truthy(peer:apply(a).ok)
		expect.eq(peer:hash(), s:hash())
		expect.eq(S.restore(peer:snapshot()):hash(), s:hash())
		-- The same low line is still possible without the development
		-- flag. Verify the new check by replaying its unmodified action.
		T.tune.timedLimit = false
		local old = S.restore(snap, { sides = { side } })
		old:setTarget(2.5, 8.6, false)
		old:setStance(-2.5, -3)
		old:setArc(0)
		expect.truthy(old.ts.sol.powerLo > 175)
		local low = assert(timed(old, 174, old.ts.sol.release).action)
		local before = S.restore(snap)
		expect.truthy(tw.web.check.throw(before, low).ok)
		T.tune.timedLimit = true
		expect.eq(tw.web.check.throw(before, low).ok, false)
	end
end)
