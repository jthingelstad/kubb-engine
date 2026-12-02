-- The pitch as a place (1.8.0, world.tune.ground; core/ground, docs/notes/physics.md "The
-- pitch"): one pitch a seed, the same every time it is built and in either side's frame,
-- another for another seed; since 1.11.0 every pitch is exactly flat, the plane z = 0, and a
-- pitch is its material's patches and what stands on it; a client gets it as a grid
-- (ground.describe). Runs in the core's own Lua state: each test puts the ground on and back.
import "core/world"
import "core/ground"
import "core/scenes"
local world, ground, scenes = tw.world, tw.ground, tw.scenes

local function on(fn)
	return function()
		local was = world.tune.ground
		world.tune.ground = 1
		local ok, err = pcall(fn)
		world.tune.ground = was
		if not ok then error(err, 0) end
	end
end

local function park(seed) return ground.build(seed, scenes.groundOf("day", "grass"), world.surfaces.grass.field) end

test("the same seed builds the same pitch, bit for bit", function()
	local a, b = park(77), park(77)
	expect.eq(#a.HARD, #b.HARD)
	for i = 1, #a.HARD, 11 do expect.eq(a.HARD[i], b.HARD[i]); expect.eq(a.THICK[i], b.THICK[i]) end
	expect.eq(ground.get(77, "day", "grass"), ground.get(77, "day", "grass"), "cached: one pitch a match")
end)

test("another seed is other patches; Techno's floor is one material", function()
	local a, b = park(77), park(78)
	local differ = 0
	for i = 1, #a.HARD do if a.HARD[i] ~= b.HARD[i] then differ = differ + 1 end end
	expect.truthy(differ > #a.HARD * 0.9, "hardness differs almost everywhere: " .. differ .. " of " .. #a.HARD)
	local t = ground.get(77, "neon", "grid")
	expect.truthy(t.flat, "flat")
	expect.eq(t.patched, false)
	for i = 1, #t.HARD do expect.eq(t.HARD[i], 0) end
end)

test("every scene's pitch is exactly flat: no fall, no relief, no roots", function()
	for _, e in ipairs(scenes.list) do
		local shape = scenes.groundOf(e.id, e.surface)
		for _, k in ipairs { "slope", "relief", "scale", "fine", "fineScale", "roots" } do
			expect.eq(shape[k], nil, e.id .. " " .. k)
		end
		for _, seed in ipairs { 0, 41, 1038 } do
			local G = ground.get(seed, e.id, e.surface)
			expect.eq(G.flat, true, e.id .. " flat")
			expect.eq(G.H, nil, e.id .. ": no height field")
			local d = ground.describe(G)
			expect.eq(d.flat, true); expect.eq(d.top, 0); expect.eq(d.bottom, 0)
			expect.eq(#d.h, d.nx * d.ny)
			for i = 1, #d.h do
				expect.eq(d.h[i], 0); expect.eq(d.slopeX[i], 0); expect.eq(d.slopeY[i], 0)
			end
		end
	end
end)

test("which pitches keep patches of their material", function()
	local want = { day = true, night = true, tournament = true, snow = true, mars = true, bw = true,
		beach = false, court = false, neon = false }
	for _, e in ipairs(scenes.list) do
		local G = ground.get(5, e.id, e.surface)
		expect.eq(G.patched, want[e.id], e.id)
		if not G.patched then
			for i = 1, #G.HARD do expect.eq(G.HARD[i], 0); expect.eq(G.THICK[i], 0) end
		end
	end
end)

test("Black & White plays grass alone, on Park's pitch", function()
	local e = scenes.byId.bw
	expect.eq(table.concat(e.surfaces, ","), "grass")
	expect.eq(select(2, scenes.resolve("bw", "sand")), "grass")
	expect.eq(select(2, scenes.resolve("bw", "snow")), "grass")
	expect.eq(scenes.groundOf("bw", "grass"), scenes.groundOf("day", "grass"))
end)

test("core defaults keep the plane with the surface's texture", function()
	local G = ground.get(77, "beach", "sand")
	local w = world.new { scene = "beach", surface = "sand", ground = G, stakes = false }
	expect.eq(w.pitch, false)
	expect.eq(w.patches, false)
end)

test("on the pitch: no texture, and the patches' view only where the material varies", on(function()
	local w = world.new { scene = "day", surface = "grass", ground = ground.get(3, "day", "grass"), stakes = false, side = "B" }
	expect.eq(w.pitch, true)
	expect.truthy(w.patches and w.patches.flip, "side B's view of the patches")
	local b = world.new { scene = "beach", surface = "sand", ground = ground.get(3, "beach", "sand"), stakes = false }
	expect.eq(b.pitch, true)
	expect.eq(b.patches, false)
	local plane = world.new { scene = "day", surface = "grass", ground = false, stakes = false }
	expect.eq(plane.pitch, false)
end))

test("side B's view of the material is the half turn of side A's", function()
	local G = park(91)
	local A, B = ground.view(G, "A"), ground.view(G, "B")
	for _, p in ipairs { { 0, 0 }, { 1.3, 2.7 }, { -2.2, 7.9 }, { 0.05, 4 } } do
		local sa, ta = ground.stuff(A, p[1], p[2])
		local sb, tb = ground.stuff(B, -p[1], 8 - p[2])
		expect.near(sa, sb, 1e-12); expect.near(ta, tb, 1e-12)
	end
end)

test("a kubb set on the pitch stands plumb on the ground and rests there", on(function()
	local G = ground.get(3, "day", "grass")
	for _, side in ipairs { "A", "B" } do
		local w = world.new { surface = "grass", stakes = false, ground = G, side = side,
			pieces = { { id = "k", kind = "kubb", x = 0.3, y = 5 } } }
		local b = w.byId.k
		expect.eq(b.r33, 1, "plumb: no seat lean on the pitch")
		expect.near(b.z, b.hz, 1e-12, "its base on the ground")
		world.wake(b)
		local x0, y0 = b.x, b.y
		world.run(w, 3)
		expect.truthy(not b.awake, "asleep")
		expect.truthy((b.x - x0) ^ 2 + (b.y - y0) ^ 2 < 0.002 ^ 2, "it stays where it was set")
		expect.eq(b.toppled, false)
	end
end))

test("what a client draws: integers on a grid, in pitch coordinates", function()
	local G = ground.get(8, "day", "grass")
	local d = ground.describe(G, 0.5)
	expect.eq(d.step, 0.5)
	expect.eq(#d.h, d.nx * d.ny)
	expect.eq(#d.hard, d.nx * d.ny)
	expect.eq(d.x0, -3.5)
	expect.eq(d.y0, -3.5)
	for i = 1, #d.h, 13 do
		expect.eq(math.type(d.h[i]), "integer")
		expect.eq(math.type(d.slopeX[i]), "integer")
		expect.truthy(d.hard[i] >= -100 and d.hard[i] <= 100)
	end
	-- a sample is the material at its point
	local hd, th = ground.stuff(ground.view(G, "A"), d.x0 + 3 * d.step, d.y0 + 5 * d.step)
	expect.eq(d.hard[5 * d.nx + 4], math.floor(hd * 100 + 0.5))
	expect.eq(d.thick[5 * d.nx + 4], math.floor(th * 100 + 0.5))
end)

test("a stake stands its height above the ground, in either side's view", on(function()
	local G = ground.get(21, "night", "grass")
	for _, side in ipairs { "A", "B" } do
		local w = world.new { surface = "grass", ground = G, side = side }
		for i in ipairs(tw.pitch.stakes) do
			expect.eq(w.byId["stake" .. i].z, world.tune.stakeHeight / 2, side .. " stake " .. i)
		end
	end
end))
