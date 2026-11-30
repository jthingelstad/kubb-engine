import "core/match"
import "core/throwplan"

local flight, world, plan = tw.flight, tw.world, tw.plan
local law = tw.scenes.get("mars").law

test("Mars carry and hang time follow 3.71 m/s² with the same hand imparting the same speed", function()
	local v, loft = plan.speedFor(108), math.rad(32)
	local vx, vz = v * math.cos(loft), v * math.sin(loft)
	local h = flight.tune.handHeight
	local time = (vz + math.sqrt(vz * vz + 2 * 3.71 * h)) / 3.71
	local r, t = flight.carry(v, loft, h, flight.tune.dragK.baton, law)
	expect.near(r, vx * time, 1e-10)
	expect.near(t, time, 1e-10)
	expect.near(flight.speedForCarry(r, loft, h, flight.tune.dragK.baton, law), v, 1e-10)
	local earth, te = flight.carry(v, loft, h, flight.tune.dragK.baton)
	expect.truthy(r > 2 * earth and t > 2 * te)
end)

test("interleaved rigid worlds and drills use their own forces", function()
	local function launched(scene)
		local w = world.new { scene = scene, surface = scene == "mars" and "regolith" or "grass",
			ground = false, stakes = false, windX = 9 }
		local b = world.launchDrill(w, "d", 0, 0, 0, 40, 6, 40, 0, 6, 0, 0)
		return w, b
	end
	local mars, m = launched("mars")
	local earth, e = launched("day")
	expect.eq(m.dragK, 0); expect.eq(m.aeroK, 0); expect.eq(mars.windOn, false)
	expect.truthy(e.dragK > 0 and e.aeroK > 0 and earth.windOn)
	local vz, vy = m.vz, m.vy
	for _ = 1, 60 do world.step(earth); world.step(mars) end
	expect.near(m.vz, vz - 3.71 * mars.time, 1e-9)
	expect.near(m.vy, vy, 1e-9)
	expect.truthy(m.z > e.z)
end)

test("thin loose regolith spends the normal impact energy before the crust rebounds", function()
	local function rebound(vz)
		local w = world.new { scene = "mars", surface = "regolith", texture = false, stakes = false }
		local b = world.launch(w, "kubb", "d", 0, 2, tw.body.kinds.kubb.hz + 0.001,
			1, 0, 0, 0, 0, 0, -vz, 0, 0, 0)
		local up = 0
		for _ = 1, 20 do world.step(w); up = math.max(up, b.vz) end
		return up
	end
	expect.truthy(rebound(0.5) < 0.07)
	expect.truthy(rebound(3) > 0.5)
end)

test("Mars rocks have separate footprints that regenerate from a pitch seed", function()
	local G = tw.ground.get(51, "mars", "regolith")
	local first = G.obstacles[1]
	for seed = 61, 70 do tw.ground.get(seed, "mars", "regolith") end -- evict and rebuild
	local again = tw.ground.get(51, "mars", "regolith")
	expect.truthy(again ~= G)
	expect.eq(#again.obstacles, 5)
	expect.truthy(tw.ground.get(52, "mars", "regolith").obstacles[1].x ~= first.x)
	for i, o in ipairs(again.obstacles) do
		for k, v in pairs(G.obstacles[i]) do expect.eq(o[k], v) end
		expect.near(o.z - o.hz, tw.ground.at(again.views.A, o.x, o.y), 1e-10)
		local half = o.y < 4 and "A" or "B"
		local ctx = { half = half, obstacles = again.obstacles }
		local fp = tw.raising.pose(o.x, o.y, true)
		expect.eq(tw.raising.obstruction(fp, ctx), o.id)
		expect.eq(tw.raising.punishmentCheck(fp, ctx), false)
	end
end)

test("a rock deflects a low kubb on the same physical face in either frame", function()
	local G = tw.ground.get(51, "mars", "regolith")
	local r = tw.ground.describe(G, 1).obstacles[2]
	for _, side in ipairs { "A", "B" } do
		local x, y = tw.frame.point(side, r.x, r.y)
		local dx = side == "A" and 1 or -1
		local w = world.new { scene = "mars", surface = "regolith", ground = G, side = side }
		local b = world.launch(w, "kubb", "k", x - dx * (r.hx + 0.4), y, r.z + 0.06,
			1, 0, 0, 0, dx * 6, 0, 0, 0, 0, 0)
		for _ = 1, 35 do world.step(w) end
		expect.eq(w.firstHit.with, r.id)
		expect.truthy(dx * b.vx < 0)
	end
end)
