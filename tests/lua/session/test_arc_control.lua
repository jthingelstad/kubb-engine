import "session/session"
tw.web.session.useTune("pointer")
local plan = tw.plan

test("ARC fixes elevation and release pose while the tap changes only the line", function()
	for _, level in ipairs { "easy", "standard", "hard", "kid" } do
		for _, kind in ipairs { "baton", "kubb" } do
			for _, d in ipairs { 1, 4, 8 } do
				local q = { px = 0, py = 0, tx = 0, ty = d, projectile = kind, meter = plan.meter(level),
					surface = "grass", spin = 1, aimZ = plan.aimZFor("kubb"), release = 45 }
				local sol = plan.solve(q, {})
				local function swing(stop, back)
					return plan.launch(sol, { back = back or sol.back, releaseAngle = stop },
						{ arcOnly = true, spin = 1 }, {})
				end
				local mid = swing(sol.release)
				local early, late = swing(sol.releaseLo - 1), swing(sol.releaseHi + 1)
				for _, key in ipairs { "loft", "speed", "tilt", "tip", "tumble", "spin", "rollLand",
						"wobble", "noseDown", "legal", "release" } do
					expect.eq(early[key], mid[key], key)
					expect.eq(late[key], mid[key], key)
				end
				expect.eq(mid.loft, sol.loft)
				expect.truthy(early.swivel > mid.swivel and late.swivel < mid.swivel, level .. kind)
				local hard = swing(sol.release, sol.powerHi + 20)
				expect.eq(hard.loft, mid.loft)
				expect.truthy(hard.speed > mid.speed)
				q.release = 70
				expect.truthy(plan.solve(q, {}).loft > mid.loft)
			end
		end
	end
end)
