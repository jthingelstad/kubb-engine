-- Whole-face support on the Beach's bilinear terrain (tools/terrainwitness.lua).
import "session/session"
local session, world, body, ground = tw.web.session, tw.world, tw.body, tw.ground
session.useTune("pointer")
local start = { year = 2026, month = 11, day = 20, hour = 12, min = 0}
local function match(side)
	local s = session.new(session.sceneOptions { mode = "match", scene = "beach", seed = 1038, first = side, start = start})
	return world.new { ground = s.m.ground, surface = "sand", scene = "beach", side = side, pieces = s.ts.items}
end
local function manifold(b, V)
	tw.collide.reset()
	tw.collide.groundField(b, 0.02, V)
	local C = tw.collide.C
	local vertex, other = -math.huge, -math.huge
	local keys = {}
	for i = 1, C.n do
		local d = -C.sep[i] / C.nz[i]
		local key = C.slot[i]
		expect.truthy(not keys[key], "one solver constraint per feature")
		keys[key] = true
		if key > 16 then other = math.max(d, other) else vertex = math.max(d, vertex) end
	end
	return vertex, other
end
test("Beach seats and loads the entire base on the match 1038 crest in both frames", function()
	for _, side in ipairs { "A", "B"} do
		local w = match(side)
		local b = w.byId.b4
		local vertex, other = manifold(b, w.gv)
		expect.near(other, 0, 1e-12)
		expect.near(vertex, -0.00013350, 1e-8)
		world.wake(b)
		world.step(w)
		local load = 0
		for j = 1, #b.terrainKeys do load = load + (b.gN[16 + j] or 0) end
		expect.truthy(load > 0, "crest carries an impulse")
	end
end)
local function onLip(G, side, kind)
	local x, y = 0.8, 2.3
	local q
	if kind == "side" then
		q = { 0.5, 0.5, 0.5, 0.5}
	else
		q = kind == "inverted" and { 0, 1, 0, 0} or { 1, 0, 0, 0}
	end
	if side == "B" then x, y = -x, 8 - y; q = { tw.quat.mul(0, 0, 0, 1, table.unpack(q))} end
	local b = body.new("kubb", "probe")
	body.setPose(b, x, y, 0, table.unpack(q))
	world.restZ(b, G.views[side])
	return b, q
end
test("Beach cells seat a bottom, top and broad side on the whole face, the same from both ends", function()
	local G = match("A").gv.G
	for _, kind in ipairs { "upright", "inverted", "side"} do
		local seen = {}
		for _, side in ipairs { "A", "B"} do
			local b = onLip(G, side, kind)
			local vertex, other = manifold(b, G.views[side])
			expect.truthy(vertex <= 1e-12, kind .. ": no vertex below the ground")
			expect.truthy(math.max(vertex, other) > -1e-12, kind .. ": seated on its highest support")
			seen[side] = vertex
		end
		expect.near(seen.A, seen.B, 1e-12, kind .. ": either frame")
	end
end)
test("an incoming box lands on Beach terrain and comes to rest in both pitch frames", function()
	local G = match("A").gv.G
	local paths = {}
	for _, side in ipairs { "A", "B"} do
		local w = world.new { ground = G, scene = "beach", surface = "sand", side = side,
			stakes = false, groundSeed = 77 }
		local at, q = onLip(G, side, "side")
		local direction = side == "A" and 1 or -1
		local b = world.launch(w, "kubb", "drop", at.x, at.y, at.z + 0.065, q[1], q[2], q[3], q[4],
			direction * 0.18, direction * 0.07, -0.35, 0, 0, 0)
		local path = {}
		for i = 1, 2000 do
			world.step(w)
			path[i] = { direction * b.x, side == "B" and 8 - b.y or b.y, b.z}
			if not b.awake then break end
		end
		expect.truthy(w.firstContact and not b.awake, "drop settled before the simulation cutoff")
		expect.truthy(#b.terrainKeys > 0, "moving box reached an edge or face support")
		paths[side] = path
	end
	expect.eq(#paths.A, #paths.B)
	for i, p in ipairs(paths.A) do
		for j = 1, 3 do expect.near(p[j], paths.B[i][j], 1e-9, "same physical trajectory") end
	end
end)
test("terrain warm-start slots retain the wood and land feature across solver runs", function()
	local b = body.new("kubb", "cache")
	local slot = tw.terrainSupport.slot
	local first = slot(b, 3111, 0, 1)
	b.gStamp[first] = 1
	local second = slot(b, 3222, 1, 2)
	expect.truthy(first ~= second and b.gStamp[second] == nil, "new feature starts cold")
	expect.eq(slot(b, 3111, 1, 2), first, "continuing feature retains its slot")
	expect.eq(b.gStamp[first], 1, "last solve still available")
	for run = 3, 500 do
		local fresh = slot(b, 1000 + run, run - 1, run)
		expect.eq(b.gStamp[fresh], nil, "recycled slot starts cold")
		b.gStamp[fresh] = run
	end
	expect.truthy(#b.terrainKeys <= 4, "cache size follows consecutive manifolds")
end)
test("two endpoints of a ridge carry a horizontal base; a knot admits either edge orientation", function()
	local G = ground.build(1, { slope = 0.01}, {})
	local bounds, step = ground.BOUNDS, ground.H_STEP
	local nx = math.floor((bounds.x1 - bounds.x0) / step + 0.5) + 1
	local function setHeight(fn)
		for i = 1, #G.H do
			local x = bounds.x0 + (i - 1) % nx * step
			local y = bounds.y0 + math.floor((i - 1) / nx) * step
			G.H[i] = fn(x, y - 4)
		end
		G.top, G.bottom = 0, -2
		G.views.A.top, G.views.B.top = 0, 0
		ground.prepareBoxSupport(G)
	end
	setHeight(function(x) return -0.1 * math.abs(x) end)
	local b = body.new("kubb", "ridge")
	body.setPose(b, 0, 4, b.hz, 1, 0, 0, 0)
	tw.collide.reset()
	tw.collide.groundField(b, 1e-6, G.views.A)
	local C = tw.collide.C
	expect.eq(C.n, 2)
	expect.near(math.abs(C.py[1] - C.py[2]), 2 * b.hy, 1e-10)
	for i = 1, 2 do expect.near(C.nz[i], 1, 1e-12) end
	setHeight(function(x, y) return -0.1 * (math.abs(x) + math.abs(y)) end)
	for _, sign in ipairs { -1, 1} do
		-- The straight wood edge passes exactly through the terrain knot; one
		-- arbitrary choice of a neighbouring cell's normal cannot serve both.
		body.setPose(b, 0, 4 + sign * b.hy, 0, 1, 0, 0, 0)
		expect.near(world.restZ(b, G.views.A), b.hz, 1e-11)
		local _, other = manifold(b, G.views.A)
		expect.near(other, 0, 1e-11)
	end
end)

test("a speculative box vertex uses normal separation on an inclined boundary cell", function()
	local G = ground.build(0, {}, {})
	local bounds, step = ground.BOUNDS, ground.H_STEP
	local nx = math.floor((bounds.x1 - bounds.x0) / step + 0.5) + 1
	for i = 1, #G.H do G.H[i] = bounds.x0 + (i - 1) % nx * step end
	G.top, G.bottom = bounds.x1, bounds.x0
	G.views.A.top = G.top
	ground.prepareBoxSupport(G)
	local b = body.new("kubb", "boundary")
	b.bevel = 0
	local margin = 0.01
	body.setPose(b, bounds.x1 - b.hx, 4, b.hz + G.top + 1.2 * margin, 1, 0, 0, 0)
	tw.collide.reset()
	tw.collide.groundField(b, margin, G.views.A)
	local C = tw.collide.C
	expect.eq(C.n, 2)
	for i = 1, C.n do expect.near(C.sep[i], 1.2 * margin / math.sqrt(2), 1e-12) end
end)
