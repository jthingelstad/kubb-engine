-- The faithful pieces are the web's and the iPhone's (1.7.0; docs/notes/physics.md "The real
-- pieces", docs/CLIENTS.md "1.7.0"): the pointer tune, which tune/touch.lua shares, puts
-- tune/faithful.lua's set and tune/faithfulplan.lua's values into the core's tables.
-- tests/lua/test_coredefaults.lua pins the other half: without a tune (the Playdate) the
-- core keeps its own.
import "session/session"
import "core/body"
import "core/world"
import "core/collide"
import "core/flight"
import "core/autothrow"
tw.web.session.useTune("pointer")
local body, world, collide, flight, autothrow = tw.body, tw.world, tw.collide, tw.flight, tw.autothrow
local faithful, fplan = tw.tune.faithful, tw.tune.faithfulplan

test("the pointer tune applies the faithful set", function()
	for k, v in pairs(faithful.body) do expect.eq(body.tune[k], v, "body.tune." .. k) end
	for k, v in pairs(faithful.world) do expect.eq(world.tune[k], v, "world.tune." .. k) end
	for k, v in pairs(faithful.collide) do expect.eq(collide.tune[k], v, "collide.tune." .. k) end
	expect.eq(world.tune.atTouch, 0, "the moment of touch stays out")
end)

test("the pointer tune applies the plan's and the hand's values for the pieces", function()
	expect.near(flight.tune.dragK.baton, 0.0118 * 0.25 / 0.32, 1e-12, "a 320 g baton's drag")
	expect.near(flight.tune.dragK.kubb, 0.0194 * 0.40 / 0.46, 1e-12, "a 460 g kubb's drag")
	local ap = autothrow.tune.apart
	for name, byLevel in pairs(fplan.hand) do
		for lv, v in pairs(byLevel) do expect.eq(ap[name][lv], v, "autothrow.tune.apart." .. name .. "." .. lv) end
	end
	expect.eq(autothrow.tune.tiltApart, 1)
end)

test("touch shares pointer's apply, so the web and the iPhone play the same pieces", function()
	import "tune/touch"
	expect.eq(tw.tune.touch.apply, tw.tune.pointer.apply)
end)
