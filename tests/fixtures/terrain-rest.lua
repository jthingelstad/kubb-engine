-- Six calibration releases that remained awake in an experimental first-contact
-- solver. Keep their full-precision inputs under the shipping wasmoon math.
local cases = {
	-- scene, terrain seed, heading, loft, spin, speed
	{ "beach", 1009, -0.16666666666666666, 27.166666666666668, 22, 7.0466245256967488 },
	{ "beach", 1011, -0.033333333333333347, 37.5, 22, 6.7843259791102231 },
	{ "mars", 1010, 0.30000000000000004, 5.8333333333333339, 0, 13.249129151065118 },
	{ "mars", 1008, 0.16666666666666671, 6.5, -22, 11.402103556044491 },
	{ "mars", 1004, -0.10000000000000001, 7.8333333333333339, -44, 11.682169854909645 },
	{ "mars", 1006, 0.033333333333333305, 7.1666666666666661, 44, 12.148565025803904 },
}
tw.tune.faithful.apply()
tw.tune.faithfulplan.apply()
for _, c in ipairs(cases) do
	local scene, seed, heading, loft, spin, speed = table.unpack(c)
	local surface = tw.scenes.get(scene).surface
	local w = tw.world.new { scene = scene, surface = surface, ground = tw.ground.get(seed, scene, surface), stakes = false, fixtures = false }
	local l = tw.drill.body(1, 1, spin, {}, loft)
	local piece = tw.world.launchDrill(w, "k", 0, 0, heading, loft, speed, l.noseDown, l.rollLand, l.spin, l.wobble, 0)
	assert(tw.world.completion(w) == nil)
	tw.world.run(w)
	assert(tw.world.result(w).completion == "rest" and not piece.awake, scene .. " seed " .. seed .. " reached deadline")
	-- At the deadline a sleeping world is still at rest; an awake one is capped.
	w.time = tw.world.tune.maxTime - 4e-13
	assert(tw.world.completion(w) == "rest")
	tw.world.wake(piece)
	tw.world.run(w, 0)
	assert(tw.world.result(w).completion == "deadline")
end
