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
	expect.eq(ap.swingScale.kid, 1.5)
end)
