import "session/api"
import "session/check"
tw.web.session.useTune("pointer")
local session, throw, check = tw.web.session, tw.web.throw, tw.web.check
local function match(scene, extra)
	local opts = { mode = "match", seed = 51, scene = scene, wind = "strong",
		start = { year = 2026, month = 11, day = 29, hour = 12, min = 0 } }
	for k, v in pairs(extra or {}) do opts[k] = v end
	return session.new(session.sceneOptions(opts))
end

test("human, computer and opening throws solve for the same Mars, across restore", function()
	local m, earth = match("mars"), match("day")
	expect.eq(m.opts.surface, "regolith"); expect.eq(m.opts.set, "nasa")
	expect.eq(m.opts.wind, "off"); expect.eq(m.ts.windX, 0)
	expect.eq(earth.opts.wind, "strong"); expect.eq(earth.ts.law, nil)
	local law = tw.scenes.get("mars").law
	local function solve(s, drill)
		if drill then throw.setDrill(s.ts, true) end
		throw.setTarget(s.ts, 0.73, 5.8, false)
		throw.setArc(s.ts, 80)
		return s.ts.sol
	end
	local start = m:snapshot()
	local restored = session.restore(start)
	for _, drill in ipairs { false, true } do
		local p = solve(m, drill)
		local e = solve(earth, drill)
		local copy = solve(restored, drill)
		expect.eq(p.law, law); expect.eq(copy.speed, p.speed)
		expect.truthy(p.speed < e.speed and p.back < e.back)
		expect.truthy((p.T or p.flightT) > (e.T or e.flightT))
		local last = throw.arcPoints(m.ts)
		last = last[#last]
		local endY = drill and (m.ts.playerY + p.land * math.cos(p.swivel)) or m.ts.playerY + (p.handFwd + p.speed * math.cos(math.rad(p.loft)) * p.flightT) * math.cos(p.swivel)
		expect.near(last[2], endY, 1e-5)
		if drill then
			local v = p.speed
			local e = math.rad(p.loft)
			local h = tw.flight.tune.handHeight - tw.drill.tune.landZ
			local time = (v * math.sin(e) + math.sqrt((v * math.sin(e)) ^ 2 + 2 * 3.71 * h)) / 3.71
			expect.near(v * math.cos(e) * time, p.land, 1e-8)
			-- 3.3.0: a person's drill target is where the kubb lands, so it lands on it
			expect.near(p.land, p.dist, 1e-9)
		end
		expect.near(last[3], drill and tw.drill.tune.landZ or p.aimZ, 1e-5)
	end
	expect.eq(restored.m.game:context("B").obstacles[1].x, m:groundOf().obstacles[1].x)
	local function cpu(s)
		return tw.autothrow.choose(s.setup, tw.plan.rng(61), 0).plan
	end
	expect.eq(cpu(m).law, law); expect.truthy(cpu(m).back < cpu(earth).back)
	local a, b = match("mars", { togo = true }), match("day", { togo = true })
	expect.truthy(a:togoCpuAction("B").launch.speed < b:togoCpuAction("B").launch.speed)
	expect.eq(a:togoCpuAction("B").launch.speed, session.restore(a:snapshot()):togoCpuAction("B").launch.speed)
end)

test("the live check accepts a person's Mars release from its own meter", function()
	local s = match("mars")
	s:setTarget(0.73, 5.8, false)
	local ts = s.ts
	local p = ts.sol
	local r = { back = p.back, releaseAngle = p.release, flickFrac = 1, smoothness = 1, shake = 0, pull = 1 }
	local L, how = throw.playerLaunch(ts, r)
	local a = s:throwAction(L, how, { back = r.back, stop = r.releaseAngle, verdicts = L })
	local result = check.throw(session.restore(s:snapshot()), a)
	expect.truthy(result.ok, tostring(result.why))
end)
