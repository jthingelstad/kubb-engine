-- The pitch as a place (1.8.0, world.tune.ground; core/ground, docs/notes/physics.md "The
-- pitch"): one pitch a seed, the same every time it is built and in either side's frame,
-- another for another seed; pieces stand on it and its contacts follow its normal; a client
-- gets it as a grid (ground.describe). Runs in the core's own Lua state: each test puts the
-- ground on and back.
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
	expect.eq(#a.H, #b.H)
	local nx = math.floor((ground.BOUNDS.x1 - ground.BOUNDS.x0) / ground.H_STEP + 0.5) + 1
	for i = 1, #a.H, 37 do
		expect.eq(a.H[i], b.H[i], "height " .. i)
		local x = ground.BOUNDS.x0 + ((i - 1) % nx) * ground.H_STEP
		local y = ground.BOUNDS.y0 + ((i - 1) // nx) * ground.H_STEP
		local _, ax, ay = ground.at(a.views.A, x, y)
		local _, bx, by = ground.at(b.views.A, x, y)
		expect.eq(ax, bx); expect.eq(ay, by)
	end
	for i = 1, #a.HARD, 11 do expect.eq(a.HARD[i], b.HARD[i]); expect.eq(a.THICK[i], b.THICK[i]) end
	expect.eq(ground.get(77, "day", "grass"), ground.get(77, "day", "grass"), "cached: one pitch a match")
end)

test("another seed is another pitch; Techno's floor is flat and even", function()
	local a, b = park(77), park(78)
	local differ = 0
	for i = 1, #a.H do if a.H[i] ~= b.H[i] then differ = differ + 1 end end
	expect.truthy(differ > #a.H * 0.9, "heights differ almost everywhere: " .. differ .. " of " .. #a.H)
	local t = ground.get(77, "neon", "grid")
	expect.truthy(t.flat, "flat")
	for i = 1, #t.H do expect.eq(t.H[i], 0) end
	for i = 1, #t.HARD do expect.eq(t.HARD[i], 0) end
end)

test("the background shapes stay modest: a scene's heights and slopes", function()
	for _, id in ipairs { "tournament", "day", "night", "beach", "snow" } do
		local e = scenes.byId[id]
		local G = ground.get(5, id, e.surface)
		if id == "beach" then G = ground.build(G.seed, G.shape, G.material) end
		local most = 0
		local step, bounds = ground.H_STEP, ground.BOUNDS
		for y = bounds.y0, bounds.y1 - step / 2, step do
			for x = bounds.x0, bounds.x1 - step / 2, step do
				-- Each slope component is affine across the patch. Its largest
				-- magnitude is attained at a corner (checked from inside the cell).
				for _, dx in ipairs { 1e-7, step - 1e-7 } do
					for _, dy in ipairs { 1e-7, step - 1e-7 } do
						local _, gx, gy = ground.at(G.views.A, x + dx, y + dy)
						most = math.max(most, math.sqrt(gx * gx + gy * gy))
					end
				end
			end
		end
		-- a fall of at most 1 in 50 and bumps of a few cm: never past 8 degrees anywhere
		expect.truthy(most < 0.14, id .. ": steepest " .. most)
		-- the fall over the grid's 15 m and the bumps either way
		local e2 = scenes.groundOf(id, e.surface)
		local span = e2.slope * 16.6 + 2 * e2.relief
		expect.truthy(G.top - G.bottom <= span, id .. ": heights within " .. span .. ": " .. (G.top - G.bottom))
	end
end)

test("Beach has a sparse seeded trail in the geometry clients draw", function()
	local previous
	for _, seed in ipairs { 77, 78 } do
		local G = ground.get(seed, "beach", "sand")
		local bare = ground.get(seed, "bw", "sand")
		expect.eq(ground.get(seed, nil, "sand").footprints, nil)
		expect.eq(ground.describe(bare).detail, nil)
		for i, h in ipairs(bare.H) do expect.eq(G.H[i], h, "background height") end
		for i, h in ipairs(bare.HARD) do
			expect.eq(G.HARD[i], h)
			expect.eq(G.THICK[i], bare.THICK[i])
		end
		local d = ground.describe(G)
		expect.eq(#d.detail, 6)
		expect.truthy(d.top >= G.top * 1000 and d.bottom <= G.bottom * 1000)
		for i, p in ipairs(d.detail) do
			expect.eq(p.step, 0.02)
			expect.eq(#p.h, p.nx * p.ny)
			local depth = 0
			for k, h in ipairs(p.h) do
				local ix, iy = (k - 1) % p.nx, (k - 1) // p.nx
				local x, y = p.x0 + ix * p.step, p.y0 + iy * p.step
				expect.truthy(tw.pitch.onPitch(x, y))
				local a, sx, sy = ground.at(G.views.A, x, y)
				local b = ground.at(bare.views.A, x, y)
				depth = math.max(depth, b - a)
				expect.eq(h, math.floor(1000 * a + 0.5))
				expect.eq(p.slopeX[k], math.floor(1000 * sx + 0.5))
				expect.eq(p.slopeY[k], math.floor(1000 * sy + 0.5))
				expect.truthy(a <= b and a >= G.bottom and sx * sx + sy * sy < 0.57 ^ 2)
				if ix == 0 or iy == 0 or ix == p.nx - 1 or iy == p.ny - 1 then
					expect.eq(a, b, "the print joins the background at the detail perimeter")
				end
			end
			expect.truthy(depth > 0.007 and depth < 0.013, "heel depth in print " .. i)
			if i > 1 then
				local dx, dy = p.x0 - d.detail[i - 1].x0, p.y0 - d.detail[i - 1].y0
				local spacing = math.sqrt(dx * dx + dy * dy)
				expect.truthy(spacing > 0.49 and spacing < 0.72, "walking pace")
			end
		end
		if previous then
			expect.truthy(previous.x0 ~= d.detail[1].x0 or previous.y0 ~= d.detail[1].y0)
		end
		previous = d.detail[1]
	end
end)

test("Beach detail reproduces the physical cells and their slopes in both frames", function()
	local delta = 1e-6
	for _, seed in ipairs { 77, 78 } do
		local G = ground.get(seed, "beach", "sand")
		for _, p in ipairs(ground.describe(G, 0.5).detail) do
			for j = 0, p.ny - 2 do
				for i = 0, p.nx - 2 do
					local k = 1 + i + j * p.nx
					local x0, y0 = p.x0 + i * p.step, p.y0 + j * p.step
					-- At a knot the slope is one-sided. Both views select
					-- the same physical side, including a 10 cm grid line.
					local _, ax, ay = ground.at(G.views.A, x0, y0)
					local _, bx, by = ground.at(G.views.B, -x0, 8 - y0)
					expect.near(ax, -bx, 1e-12)
					expect.near(ay, -by, 1e-12)
					for _, u in ipairs { 0.001, 0.53, 0.999 } do
						local v = 1 - u
						local x, y = x0 + u * p.step, y0 + v * p.step
						local lo = (1-u)*p.h[k] + u*p.h[k+1]
						local hi = (1-u)*p.h[k+p.nx] + u*p.h[k+p.nx+1]
						local published = ((1-v)*lo + v*hi) / 1000
						for _, view in ipairs { G.views.A, G.views.B } do
							local xx, yy = x, y
							if view.flip then xx, yy = -x, 8-y end
							local h, sx, sy = ground.at(view, xx, yy)
							expect.near(h, published, 0.000500001, "only the published mm rounding")
							expect.near(sx, (ground.at(view, xx+delta, yy)-ground.at(view, xx-delta, yy))/(2*delta), 1e-7)
							expect.near(sy, (ground.at(view, xx, yy+delta)-ground.at(view, xx, yy-delta))/(2*delta), 1e-7)
						end
					end
				end
			end
		end
	end
end)

test("a drop into a Beach heel reaches the ground later in either frame", on(function()
	local G = ground.get(77, "beach", "sand")
	local bare = ground.get(77, "bw", "sand")
	local p = G.footprints[4]
	local x, y = p.x - 0.060 * p.fx, p.y - 0.060 * p.fy
	local z = ground.at(bare.views.A, x, y) + 0.4
	local q = math.sqrt(0.5)
	for _, side in ipairs { "A", "B" } do
		local xx, yy = x, y
		if side == "B" then xx, yy = -x, 8 - y end
		local function impact(field)
			local w = world.new { ground = field, side = side, surface = "sand", stakes = false }
			world.launch(w, "baton", "drop", xx, yy, z, q, q, 0, 0, 0, 0, -0.2, 0, 0, 0)
			while not w.firstContact and w.time < 1 do world.step(w) end
			return assert(w.firstContact).t
		end
		local t, t0 = impact(G), impact(bare)
		expect.truthy(t > t0, "side " .. side)
		print(string.format("      Beach pitch seed 77, side %s, heel at %.3f, %.3f; first contact %.5f s, bare %.5f s",
			side, xx, yy, t, t0))
	end
end))

test("core defaults keep Beach on the sand plane", function()
	local G = ground.get(77, "beach", "sand")
	local w = world.new { scene = "beach", surface = "sand", ground = G, stakes = false }
	expect.eq(w.gv, false)
end)

test("buried roots raise the camping pitch that clients draw and pieces touch", on(function()
	local seed = 77
	local shape = scenes.groundOf("night", "grass")
	local smooth = {}
	for k, v in pairs(shape) do if k ~= "roots" then smooth[k] = v end end
	local G = ground.get(seed, "night", "grass")
	local bare = ground.build(seed, smooth, world.surfaces.grass.field)
	local d, ref = ground.describe(G), ground.describe(bare)
	local rise, at = 0, nil
	for i = 1, #d.h do
		local height = d.h[i] - ref.h[i]
		expect.truthy(height >= 0, "root overburden only adds to the forest floor")
		if height > rise then rise, at = height, i end
	end
	expect.truthy(rise > 0, "ridge visible at the default client spacing")
	local x = d.x0 + ((at-1) % d.nx)*d.step
	local y = d.y0 + ((at-1) // d.nx)*d.step
	local h = ground.at(G.views.A, x, y)
	expect.near(ground.at(G.views.B, -x, 8-y), h, 1e-12)
	local function impact(field)
		local w = world.new { ground = field, surface = "grass", stakes = false }
		-- Drop a standing kubb from the same absolute pose into the two worlds.
		world.launch(w, "kubb", "k", x, y, h+0.25, 1,0,0,0, 0,0,-1, 0,0,0)
		while not w.firstContact and w.time < 1 do world.step(w) end
		return assert(w.firstContact)
	end
	local rooted, plain = impact(G), impact(bare)
	expect.truthy(rooted.t < plain.t, "the ridge meets a falling kubb earlier")
	print(string.format("      Camping seed %d, client ridge %d mm at %.2f, %.2f; first contact %.5f s, bare %.5f s",
		seed, rise, x, y, rooted.t, plain.t))
end))

test("pitch contact normals differentiate the rendered height, including beyond the boundary", function()
	local G, d = park(77), 1e-5
	for _, view in ipairs { G.views.A, G.views.B } do
		local function check(x, y)
			local _, gx, gy = ground.at(view, x, y)
			local dx = (ground.at(view, x + d, y) - ground.at(view, x - d, y)) / (2 * d)
			local dy = (ground.at(view, x, y + d) - ground.at(view, x, y - d)) / (2 * d)
			expect.near(gx, dx, 1e-9); expect.near(gy, dy, 1e-9)
		end
		for i = 0, 49 do
			for j = 0, 79 do check(-2.47 + i * 0.1, 0.017 + j * 0.1) end
		end
		check(-4, 3.13); check(4, 3.13); check(0.19, -4); check(0.19, 12); check(-4, 12)
	end
end)

test("side B's view is the half turn of side A's", function()
	local G = park(91)
	local A, B = ground.view(G, "A"), ground.view(G, "B")
	for _, p in ipairs { { 0, 0 }, { 1.3, 2.7 }, { -2.2, 7.9 }, { 0.05, 4 } } do
		local ha, gxa, gya = ground.at(A, p[1], p[2])
		local hb, gxb, gyb = ground.at(B, -p[1], 8 - p[2])
		expect.near(ha, hb, 1e-12, "height")
		expect.near(gxa, -gxb, 1e-12, "slope x")
		expect.near(gya, -gyb, 1e-12, "slope y")
		local sa, ta = ground.stuff(A, p[1], p[2])
		local sb, tb = ground.stuff(B, -p[1], 8 - p[2])
		expect.near(sa, sb, 1e-12); expect.near(ta, tb, 1e-12)
	end
end)

test("a kubb set on the pitch stands on the ground under it, along its normal, and rests there", on(function()
	-- a steep test pitch (1 in 20, no bumps), so the lean is plain
	local G = ground.build(3, { slope = 0.05, relief = 0, patch = 0 }, world.surfaces.grass.field)
	local w = world.new { surface = "grass", stakes = false, ground = G, side = "A",
		pieces = { { id = "k", kind = "kubb", x = 0.3, y = 5 } } }
	local b = w.byId.k
	local h, gx, gy = ground.at(w.gv, b.x, b.y)
	local il = 1 / math.sqrt(1 + gx * gx + gy * gy)
	expect.near(b.r13 * -gx * il + b.r23 * -gy * il + b.r33 * il, 1, 1e-9, "its long axis along the normal")
	expect.near(b.z - b.hz, h, 0.004, "its base on the ground")
	world.wake(b)
	local x0, y0 = b.x, b.y
	world.run(w, 3)
	expect.truthy(not b.awake, "asleep on the slope")
	expect.truthy((b.x - x0) ^ 2 + (b.y - y0) ^ 2 < 0.002 ^ 2, "it stays where it was set")
	expect.eq(b.toppled, false)
end))

test("the ground's shape moves pieces: a kubb lying on a fall steeper than its friction slides down", on(function()
	-- snow (mu 0.25) on a 1 in 2.5 fall: the ground's normal leans 22 degrees, past friction's 14
	local G = ground.build(4, { slope = 0.4, relief = 0, patch = 0 }, world.surfaces.snow.field)
	local w = world.new { surface = "snow", stakes = false, ground = G, side = "A",
		pieces = { { id = "k", kind = "kubb", x = 0, y = 4, qw = math.sqrt(0.5), qx = math.sqrt(0.5), qy = 0, qz = 0 } } }
	local b = w.byId.k
	local z0 = b.z
	world.wake(b)
	for _ = 1, 240 do world.step(w) end
	expect.truthy(b.z < z0 - 0.02, string.format("it went downhill: %.4f to %.4f", z0, b.z))
end))

test("on the plane the ground's call is not made: the core's ground contacts are as before", function()
	local w = world.new { surface = "grass", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = 3 } } }
	expect.eq(w.gv, false)
end)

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
	-- a sample is the field at its point
	local h = ground.at(ground.view(G, "A"), d.x0 + 3 * d.step, d.y0 + 5 * d.step)
	expect.eq(d.h[5 * d.nx + 4], math.floor(h * 1000 + 0.5))
end)

test("a stake stands its height above the ground where it is driven, in either side's view", on(function()
	local G = ground.get(21, "night", "grass")
	for _, side in ipairs { "A", "B" } do
		local w = world.new { surface = "grass", ground = G, side = side }
		for i, s in ipairs(tw.pitch.stakes) do
			local b = w.byId["stake" .. i]
			local h = ground.at(w.gv, s.x, s.y)
			expect.near(b.z - h, world.tune.stakeHeight / 2, 1e-12, side .. " stake " .. i)
		end
	end
end))

test("only ground crossing the wood around its centre certifies broad support", on(function()
	local G = ground.build(3, { slope = 0, relief = 0, patch = 0 }, world.surfaces.grass.field)
	local w = world.new { ground = G, stakes = false, fixtures = false }
	local V = G.views.A
	local h = ground.at(V, 0, 4)
	local b = world.launch(w, "kubb", "k", 0, 4, h+0.2, 1,0,0,0, 0,0,0,0,0,0)
	local support, body = tw.terrainSupport, tw.body
	body.setPose(b, 0, 4, h+b.hz-0.0001, 1,0,0,0)
	expect.truthy(support.straddles(b, V))
	body.setPose(b, 0, 4, h+b.hz+0.0001, 1,0,0,0)
	expect.truthy(not support.straddles(b, V))
	expect.truthy(support.straddles(b, V, world.tune.slop))
	body.setPose(b,0,4,h+b.hz+2*world.tune.slop,1,0,0,0)
	expect.truthy(not support.straddles(b, V, world.tune.slop))
	-- Touch just the lower edge of a tilted face.
	local halfTilt = math.rad(25)/2
	body.setPose(b, 0, 4, h+b.hz, math.cos(halfTilt),0,math.sin(halfTilt),0)
	b.z = b.z+h-body.lowestZ(b)-0.0001
	expect.truthy(not support.straddles(b, V))
	expect.truthy(not support.encloses(b, V, world.tune.slop, true), "a loaded tilted edge cannot support its centre")
end))

test("Beach excavation moves an equal volume into the rim in either pitch frame", on(function()
	local old = world.tune.sandCraters
	world.tune.sandCraters = 1
	local ok,err=pcall(function()
		local base = ground.get(501,"beach","sand")
		local a,b = ground.owned(base),ground.owned(base)
		local x,y = .4,3.8
		ground.displaceSand(a.views.A,x,y,0.00013,{})
		ground.displaceSand(b.views.B,-x,8-y,0.00013,{})
		local wear = ground.pack(a)
		expect.truthy(wear)
		expect.eq(ground.pack(b), wear)
		expect.eq(ground.pack(base), nil)
		for _, V in pairs(a.views) do
			local dx, dy, eps = x + 0.017, y + 0.023, 1e-6
			if V.flip then dx, dy = -dx, 8 - dy end
			local _, gx, gy = ground.at(V, dx, dy)
			local left, right = ground.at(V, dx - eps, dy), ground.at(V, dx + eps, dy)
			local below, above = ground.at(V, dx, dy - eps), ground.at(V, dx, dy + eps)
			expect.near(gx, (right - left) / (2 * eps), 1e-8)
			expect.near(gy, (above - below) / (2 * eps), 1e-8)
		end
		expect.truthy(a.support ~= b.support and a.support ~= base.support)
		local restored = ground.owned(base,wear)
		local before, drawn = ground.describe(base), ground.describe(a)
		expect.truthy(before.detail and #before.detail > 0)
		expect.truthy(#drawn.detail > #before.detail, "draw both the Beach tracks and the new crater")
		local seen = false
		for j = #before.detail+1, #drawn.detail do
			local patch = drawn.detail[j]
			for iy = 0, patch.ny-1 do
				for ix = 0, patch.nx-1 do
					local xx, yy = patch.x0+ix*patch.step, patch.y0+iy*patch.step
					local height = ground.at(a.views.A, xx, yy)
					expect.near(patch.h[iy*patch.nx+ix+1]*0.001, height, 0.000501)
					if height > ground.at(base.views.A, xx, yy)+0.0005 then seen = true end
				end
			end
		end
		expect.truthy(seen, "raised rim in the client grid")
		local removed, raised = 0,0
		for i=1,#base.H do
			expect.eq(a.H[i], restored.H[i])
			local change = (a.H[i]-base.H[i])*ground.H_STEP^2
			if change>0 then raised=raised+change else removed=removed-change end
		end
		expect.truthy(removed>0 and math.abs(raised-removed)<1e-12)
		local bw = ground.get(501,"bw","sand")
		expect.eq(ground.owned(bw),bw)
		expect.eq(ground.owned(bw,wear),nil)
	end)
	world.tune.sandCraters = old
	if not ok then error(err,0) end
end))
