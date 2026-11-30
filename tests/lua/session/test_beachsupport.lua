-- Whole-face support, including the fine physical trail (tools/terrainwitness.lua).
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
	local p = G.footprints[3]
	local x, y = p.x - 0.060 * p.fx, p.y - 0.060 * p.fy
	local q
	if kind == "side" then
		x = x - 0.072
		q = { 0.5, 0.5, 0.5, 0.5}
	else
		x, y = x - 0.060, y - 0.012
		q = kind == "inverted" and { 0, 1, 0, 0} or { 1, 0, 0, 0}
	end
	if side == "B" then x, y = -x, 8 - y; q = { tw.quat.mul(0, 0, 0, 1, table.unpack(q))} end
	local b = body.new("kubb", "probe")
	body.setPose(b, x, y, 0, table.unpack(q))
	world.restZ(b, G.views[side])
	return b, q
end
test("nested Beach cells support a bottom, top and broad side above every vertex", function()
	local G = match("A").gv.G
	for _, side in ipairs { "A", "B"} do
		for _, kind in ipairs { "upright", "inverted", "side"} do
			local b = onLip(G, side, kind)
			local vertex, other = manifold(b, G.views[side])
			expect.near(other, 0, 1e-12)
			expect.near(vertex, kind == "side" and -0.00260631 or -0.00112260, 1e-8)
		end
	end
end)
test("an incoming box lands on the Beach lip and comes to rest in both pitch frames", function()
	local G = match("A").gv.G
	local paths = {}
	for _, side in ipairs { "A", "B"} do
		-- The second side starts with the same pristine terrain as the first.
		local w = world.new { ground = ground.fork(G), scene = "beach", surface = "sand", side = side,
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

test("a rocking kubb settles across two lengthwise edges on the lip of Beach footprint six", function()
	-- Match seed 91: an earlier solver discarded one end of the contact span
	-- whenever the other was lower. It reached maxTime in both views.
	local G = ground.get(1106238252, "beach", "sand")
	local p = G.footprints[6]
	local x, y = p.x - 0.060 * p.fx + 0.074, p.y - 0.060 * p.fy
	local yaw = 97 * math.pi / 16
	local qw, qx, qy, qz = world.seat("sand", "kubb", x, y, math.cos(yaw/2), 0, 0, math.sin(yaw/2), G.views.A)
	qw, qx, qy, qz = tw.quat.mul(qw, qx, qy, qz, 0.5, 0.5, 0.5, 0.5)
	local ends = {}
	for _, side in ipairs {"A", "B"} do
		local w = world.new {ground=G, surface="sand", scene="beach", side=side, groundSeed=77}
		local sign, yy = 1, y
		local a, b, c, d = qw, qx, qy, qz
		if side == "B" then
			sign, yy = -1, 8 - y
			a, b, c, d = tw.quat.mul(0, 0, 0, 1, qw, qx, qy, qz)
		end
		-- Identical measured release height on both implementations and in both frames.
		local piece = world.launch(w, "kubb", "drop", sign*x, yy, 0.0868892770558814,
			a, b, c, d, sign*0.18, sign*0.07, -0.35, 0, 0, 0)
		local sharedLoad = false
		while not world.isAtRest(w) do
			world.step(w)
			local edges = 0
			for j, key in ipairs(piece.terrainKeys) do
				local slot, wood = 16 + j, (key - 17) % 64
				if wood >= 17 and wood <= 24 and piece.gStamp[slot] == piece.runNow and piece.gN[slot] > 0 then
					edges = edges + 1
				end
			end
			if edges >= 2 then sharedLoad = true end
		end
		expect.truthy(sharedLoad, "two lengthwise edges carried simultaneous positive reactions")
		expect.truthy(w.firstContact and not piece.awake, "reached physical rest")
		ends[side] = {sign*piece.x, side == "A" and piece.y or 8-piece.y, piece.z, w.time}
	end
	for i=1,4 do expect.near(ends.A[i], ends.B[i], 1e-9) end
end)

test("a lengthwise edge moving off a two-axis Beach knot has an opening gap", function()
	local G = ground.get(1106238252, "beach", "sand")
	local b = body.new("kubb", "knot")
	body.setPose(b, 0.60627671210742629, 3.3444172085657264, 0.032066090027728755,
		0.34548984268815541, 0.35274348266425448, 0.62125636905763704, 0.60848116482149861)
	local knotX, knotY = 0.62, 3.32
	local localX, localY = -b.hx + b.bevel, -b.hy
	local x = b.x + b.r11*localX + b.r12*localY
	local y = b.y + b.r21*localX + b.r22*localY
	local z = b.z + b.r31*localX + b.r32*localY
	local vz = -0.0001975721946732038
	-- The two crossings coincide at rest. After a translation along +y,
	-- evaluate the two different grid-line crossings on the same wood edge.
	local function gap(distance)
		local tx = (knotX - x)/b.r13
		local ty = (knotY - y - distance)/b.r23
		local function at(t)
			return z + b.r33*t + vz*distance - ground.at(G.views.A, x + b.r13*t, y + b.r23*t + distance)
		end
		return math.min(at(tx), at(ty))
	end
	local rate = (gap(1e-6) - gap(0))/1e-6
	expect.near(rate, 0.0070884, 1e-5)
	tw.collide.reset()
	tw.collide.groundField(b, world.tune.margin, G.views.A)
	local C = tw.collide.C
	for i=1,C.n do
		if math.abs(C.px[i]-knotX) < 1e-9 and math.abs(C.py[i]-knotY) < 1e-9 then
			expect.truthy(C.ny[i]/C.nz[i] + vz >= 0, "actual gap opens at both crossings")
		end
	end
end)
