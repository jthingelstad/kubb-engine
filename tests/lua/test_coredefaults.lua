-- The core's defaults are the Playdate's (1.7.0; docs/CLIENTS.md "1.7.0"): the Playdate
-- vendors core/ alone and applies no tune, so with nothing applied the pieces, the plan and
-- the computer's hand are the core's, as before the web and the iPhone took the faithful set
-- (tests/lua/session/test_faithfulon.lua). This runs in the core's own Lua state.
import "core/body"
import "core/world"
import "core/collide"
import "core/flight"
import "core/autothrow"
local body, world, collide, flight, autothrow = tw.body, tw.world, tw.collide, tw.flight, tw.autothrow

test("the core's pieces: every faithful switch off", function()
	for _, k in ipairs { "realWeights", "batonEnd", "rimExact", "bevel" } do expect.eq(body.tune[k], 0, "body.tune." .. k) end
	expect.eq(body.tune.rimPoints, 4)
	for _, k in ipairs { "seatHold", "islands", "islandSub", "atTouch" } do expect.eq(world.tune[k], 0, "world.tune." .. k) end
	expect.eq(collide.tune.prismSweep, 0)
	-- (1.8.0) the pitch is the plane and the catch stays (the Playdate's stand-ins)
	expect.eq(world.tune.ground, 0, "world.tune.ground")
	expect.eq(world.tune.deadLanding, 1, "world.tune.deadLanding")
	expect.eq(flight.tune.dragK.baton, 0.0118)
	expect.eq(flight.tune.dragK.kubb, 0.0194)
end)

test("the core's hand: the Playdate's numbers", function()
	local ap = autothrow.tune.apart
	expect.eq(autothrow.tune.tiltApart, 1)
	expect.eq(ap.swingScale.club, 1.6)
	expect.eq(ap.kingScale.club, 1.15)
	expect.eq(ap.swingScale.beginner, 2.55)
	expect.eq(ap.swingScale.pro, 1)
	expect.eq(ap.swingScale.kid, nil, "Kid mode went in 2.1.1")
end)

test("the core's ground (1.8.0): a pitch given to a world is not stood on with the ground off", function()
	import "core/ground"
	local G = tw.ground.get(12345, "night", "grass")
	local w = world.new { surface = "grass", ground = G, side = "B",
		pieces = { { id = "k", kind = "kubb", x = 0.4, y = 3, yaw = 0.2 } } }
	expect.eq(w.pitch, false, "the plane")
	expect.eq(w.patches, false)
	local plain = world.new { surface = "grass", pieces = { { id = "k", kind = "kubb", x = 0.4, y = 3, yaw = 0.2 } } }
	local a, b = w.byId.k, plain.byId.k
	for _, f in ipairs { "x", "y", "z", "qw", "qx", "qy", "qz" } do expect.eq(a[f], b[f], f) end
end)

test("the core's plan: no meter or level has the arm's release (1.8.0)", function()
	import "core/throwplan"
	local plan = tw.plan
	for name, m in pairs(plan.meters) do expect.eq(m.arm, nil, "plan.meters." .. name .. ".arm") end
	for name, lv in pairs(plan.levels) do expect.eq(lv.arm, nil, "plan.levels." .. name .. ".arm") end
	expect.eq(plan.tune.gripDeg, 0)
	expect.eq(plan.tune.armR, 0.9)
end)
