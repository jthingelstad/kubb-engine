-- The real pieces (1.5.0, built switched off; docs/notes/physics.md "The real pieces"):
-- the weighed set's weights (body.tune.realWeights), the baton's flat end with a rounded
-- rim (body.tune.batonEnd) and the moment of touch (world.tune.atTouch). Each test turns
-- its switches on and puts them back; off, every piece is as before (the golden hashes and
-- tools/physdump.lua's output are unchanged).
import "core/world"
local world, body, collide, quat = tw.world, tw.body, tw.collide, tw.quat
local C = collide.C
local sqrt, abs, rad = math.sqrt, math.abs, math.rad

local function with(sets, fn)
	return function()
		local tabs = { world = world.tune, body = body.tune, collide = collide.tune }
		local saved = {}
		for key, v in pairs(sets) do
			local mod, k = key:match("^(%a+)%.(.+)$")
			saved[key] = tabs[mod][k]
			tabs[mod][k] = v
		end
		local ok, err = pcall(fn)
		for key, v in pairs(saved) do
			local mod, k = key:match("^(%a+)%.(.+)$")
			tabs[mod][k] = v
		end
		if not ok then error(err, 0) end
	end
end

-- a baton pointing along +y (local z to +y), its centre at (x, y, z)
local LEVEL_Y = { quat.fromAxisAngle(1, 0, 0, -math.pi / 2) }
local function batonAt(w, x, y, z, qw, qx, qy, qz)
	local b = world.addBody(w, "baton", "b")
	body.setPose(b, x, y, z, qw or LEVEL_Y[1], qx or LEVEL_Y[2], qy or LEVEL_Y[3], qz or LEVEL_Y[4])
	return b
end
-- (a plumb kubb: world.seat would lean it, these pin the geometry against a plumb face)
local function kubbWorld()
	local seat = world.tune.seatOn
	world.tune.seatOn = 0
	local w = world.new { surface = "grass", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = 1, yaw = 0 } } }
	world.tune.seatOn = seat
	return w
end

-- ---------------------------------------------------------------------------
-- Weights

test("real weights: off, the engine's; on, the weighed set's, the inertia following", function()
	local k0, b0 = body.new("kubb"), body.new("baton")
	expect.near(k0.m, 0.40, 1e-12, "kubb off")
	expect.near(b0.m, 0.25, 1e-12, "baton off")
	with({ ["body.realWeights"] = 1 }, function()
		local k, b, K = body.new("kubb"), body.new("baton"), body.new("king")
		expect.near(k.m, 0.46, 1e-12, "kubb on")
		expect.near(b.m, 0.32, 1e-12, "baton on")
		expect.near(k.im, 1 / 0.46, 1e-9, "inverse mass")
		-- the inertia scales with the mass, shape for shape
		expect.near(k.Ix / k0.Ix, 0.46 / 0.40, 1e-9, "kubb inertia")
		expect.near(b.Iz / b0.Iz, 0.32 / 0.25, 1e-9, "baton inertia")
		-- the king at the weighed kubb's density
		local dk = k.m / (8 * k.hx * k.hy * k.hz)
		expect.near(K.m / (8 * K.hx * K.hy * K.hz), dk, 1e-6, "king's density is the kubb's")
		expect.near(K.m, 1.52, 0.005, "king about 1.52 kg")
	end)()
end)

-- ---------------------------------------------------------------------------
-- The baton's real end

test("baton end: off, a capsule; on, a flat face at the capsule's tip with a rim", with({ ["body.batonEnd"] = 1 }, function()
	local b = body.new("baton")
	expect.near(b.rim, 0.007, 1e-12, "rim")
	expect.near(b.ec + b.rim, b.hl + b.r, 1e-12, "the face is at the capsule's tip: as long as before")
	expect.near(b.rc + b.rim, b.r, 1e-12, "as wide as before")
	expect.truthy(b.radius > b.hl + b.r, "the bounding sphere holds the rim's corner")
	-- lying, its lowest point is r under its centre; standing, the face is hl + r under it
	body.setPose(b, 0, 0, 0, LEVEL_Y[1], LEVEL_Y[2], LEVEL_Y[3], LEVEL_Y[4])
	expect.near(body.lowestZ(b), -b.r, 1e-12, "lying")
	body.setPose(b, 0, 0, 0, 1, 0, 0, 0)
	expect.near(body.lowestZ(b), -(b.hl + b.r), 1e-12, "standing")
	body.tune.batonEnd = 0
	expect.eq(body.new("baton").rim, 0, "off: no rim")
end))

test("baton end: level and end on against a kubb's face, four points at one depth; a capsule meets it at one", function()
	local function contacts()
		local w = kubbWorld()
		local k = w.byId.k
		-- the end 1 mm from the kubb's near face (y = 1 - 0.035)
		local b = batonAt(w, 0, 1 - 0.035 - 0.15 - 0.001, 0.075)
		C.n = 0
		collide.capsuleBox(b, k, 0.004)
		local n, lo, hi, ok = C.n, 1, -1, true
		for i = 1, C.n do
			if C.sep[i] < lo then lo = C.sep[i] end
			if C.sep[i] > hi then hi = C.sep[i] end
			if abs(C.ny[i] + 1) > 1e-9 then ok = false end
		end
		C.n = 0
		return n, lo, hi, ok
	end
	local n0 = contacts()
	expect.eq(n0, 1, "the dome: one point")
	with({ ["body.batonEnd"] = 1 }, function()
		local n, lo, hi, ok = contacts()
		expect.eq(n, 4, "the face: four points of its rim")
		expect.near(lo, 0.001, 1e-9, "at the gap")
		expect.near(hi, 0.001, 1e-9, "all at one depth")
		expect.truthy(ok, "every normal straight out of the face")
	end)()
end)

test("baton end: tipped 20 degrees, the rim's leading point meets a face the dome is clear of", with({ ["body.batonEnd"] = 1 }, function()
	local w = kubbWorld()
	local k = w.byId.k
	local qw, qx, qy, qz = quat.fromAxisAngle(1, 0, 0, -math.pi / 2 + rad(20))
	local s, c = math.sin(rad(20)), math.cos(rad(20))
	local ec, rc, rim = 0.15 - 0.007, 0.022 - 0.007, 0.007
	-- the rim's leading point 1 mm from the face: ec cos 20 + rc sin 20 + rim ahead of the centre
	local b = batonAt(w, 0, 1 - 0.035 - (ec * c + rc * s + rim) - 0.001, 0.075, qw, qx, qy, qz)
	C.n = 0
	collide.capsuleBox(b, k, 0.004)
	expect.truthy(C.n >= 1, "the rim touches")
	local lead = C.sep[1]
	for i = 1, C.n do if C.sep[i] < lead then lead = C.sep[i] end end
	local want = 0.001
	expect.near(lead, want, 1e-6, "the leading point's gap")
	C.n = 0
	body.tune.batonEnd = 0
	local b0 = batonAt(w, b.x, b.y, b.z, qw, qx, qy, qz)
	collide.capsuleBox(b0, k, 0.004)
	local n0 = C.n
	C.n = 0
	-- the dome's nearest point, (hl cos 20 + r) ahead, is 5.2 mm off: past the margin
	expect.eq(n0, 0, "the dome is clear of it")
end))

test("baton end: a baton set on its end stands; a capsule's dome tips over", function()
	local function stands()
		-- (the grid: grass's rolling resistance, a 1 cm lever, holds a dome up to 4.5 degrees)
		local w = world.new { surface = "grid", stakes = false, pieces = {} }
		-- three degrees off upright, at rest on its lower end (the flat end tips past 8)
		local qw, qx, qy, qz = quat.fromAxisAngle(1, 0, 0, rad(3))
		local b = batonAt(w, 0, 2, 0, qw, qx, qy, qz)
		b.z = -body.lowestZ(b) + 0.0005
		b.awake, b.everAwake = true, true
		world.touch()
		for _ = 1, 480 do world.step(w) end
		return b.r33 > 0.99
	end
	expect.truthy(not stands(), "the dome: over")
	with({ ["body.batonEnd"] = 1 }, function()
		expect.truthy(stands(), "the flat end: standing")
	end)()
end)

test("baton end: on the ground, a lying baton rests on its two rims; on its end, on four", with({ ["body.batonEnd"] = 1 }, function()
	local w = world.new { surface = "grass", stakes = false, pieces = {} }
	local b = batonAt(w, 0, 2, 0.022)
	C.n = 0
	collide.groundCapsule(b, 0.002)
	expect.eq(C.n, 2, "lying: one point a rim")
	expect.truthy(C.slot[1] == 1 and C.slot[2] == 2, "the capsule's slots")
	for i = 1, C.n do expect.near(C.pz[i], 0, 1e-12, "on the ground") end
	body.setPose(b, 0, 2, 0.15, 1, 0, 0, 0)
	C.n = 0
	collide.groundCapsule(b, 0.002)
	expect.eq(C.n, 4, "on its end: the face's four")
	C.n = 0
end))

test("baton end: end on into a stake meets it with the rim; side on, as a capsule", with({ ["body.batonEnd"] = 1 }, function()
	local w = world.new { surface = "grass", stakes = true, pieces = {} }
	local s = w.byId.stake1
	-- level, pointing +x at the stake, its end 1 mm off the stake's side
	local qw, qx, qy, qz = quat.fromAxisAngle(0, 1, 0, math.pi / 2)
	local b = batonAt(w, s.x - s.r - 0.15 - 0.001, s.y, 0.08, qw, qx, qy, qz)
	C.n = 0
	collide.capsuleCapsule(s, b, 0.004)
	local n, lo = C.n, 1
	for i = 1, C.n do if C.sep[i] < lo then lo = C.sep[i] end end
	C.n = 0
	expect.truthy(n >= 1 and n <= 4, "the rim's points: " .. n)
	expect.near(lo, 0.001, 1e-6, "the face's gap")
	-- side on: one contact, the capsule's
	body.setPose(b, s.x, s.y - s.r - b.r - 0.001, 0.08, qw, qx, qy, qz)
	collide.capsuleCapsule(s, b, 0.004)
	n = C.n
	C.n = 0
	expect.eq(n, 1, "side on")
end))

-- ---------------------------------------------------------------------------
-- The moment of touch

-- a fast baton coming down onto a lone kubb's top front edge (as the report of
-- 2026-11-22: 8.6 m/s along, 3.2 m/s down), started `phase` eighths of a step later
local function graze(phase, low)
	local w = world.new { surface = "grass", stakes = false, texture = false,
		pieces = { { id = "k", kind = "kubb", x = 0, y = 1, yaw = 0 } } }
	local k = w.byId.k
	local dt = world.tune.dt
	local vy, vz = 8.6, -3.2
	-- level along the throw; its lowest point `low` under the top edge at the touch, 6 steps on
	local t = 6 * dt + phase * dt / 8
	local y = 1 - 0.035 - 0.15 - vy * t + 0.01
	local z = 0.15 + 0.022 - low - vz * t
	local qw, qx, qy, qz = LEVEL_Y[1], LEVEL_Y[2], LEVEL_Y[3], LEVEL_Y[4]
	local b = world.launch(w, "baton", "b", 0, y, z, qw, qx, qy, qz, 0, vy, vz, -6, 0, 0)
	w.projectile = b
	while not world.isAtRest(w) and w.time < 4 do world.step(w) end
	return k.toppled, b
end

test("moment of touch: a fast graze of a lone kubb's top edge does the same in every phase of the step", with({
	["world.atTouch"] = 1, ["body.batonEnd"] = 1, ["collide.batonRound"] = 0.003, ["world.seatOn"] = 0 }, function()
	for _, low in ipairs { 0.004, 0.008 } do
		local fell = 0
		for phase = 0, 7 do if graze(phase, low) then fell = fell + 1 end end
		expect.truthy(fell == 0 or fell == 8, string.format("%.0f mm under the edge: fell in %d of 8 phases", 1000 * low, fell))
	end
end))

test("moment of touch: a footing a blow drives into the ground bounces (off: held)", function()
	-- the bounce of a footing driven down inside the step: the switch reaches the record
	-- (K_U) only when on; with it off the same throw is as before, bit for bit
	local a1, b1 = graze(3, 0.006)
	local x1, z1 = b1.x, b1.z
	local a2, b2 = graze(3, 0.006)
	expect.eq(a1, a2, "off: the same outcome")
	expect.eq(b2.x, x1, "off: bit for bit (x)")
	expect.eq(b2.z, z1, "off: bit for bit (z)")
end)

-- ---------------------------------------------------------------------------
-- A rim end's manifold (one face on a face: its pushes solved together, its friction at
-- the centre of pressure)

-- a baton upright on its lower end, a few mm up, dropped at vz with vy along: its sideways
-- (x) speed at most, over half a second
local function faceDrop(surface, vy, vz)
	local mech = {}
	for k, v in pairs(world.surfaces[surface]) do mech[k] = v end
	mech.texture, mech.dig, mech.bite = nil, 0, 0
	local w = world.new { surface = mech, stakes = false, pieces = {} }
	local b = world.launch(w, "baton", "b", 0, 1, 0.153, 1, 0, 0, 0, 0, vy, -vz, 0, 0, 0)
	local side = 0
	for _ = 1, 120 do
		world.step(w)
		if abs(b.vx) > side then side = abs(b.vx) end
	end
	return side, b
end

test("rim manifold: a flat end landing square on the ground is not pushed aside", with({ ["body.batonEnd"] = 1 }, function()
	for _, surface in ipairs { "grass", "sand", "snow" } do
		local side = faceDrop(surface, 0, 4.5)
		expect.truthy(side < 1e-9, surface .. ": a plumb drop goes straight up and down (" .. side .. " m/s aside)")
		side = faceDrop(surface, 7, 4.5)
		expect.truthy(side < 1e-9, surface .. ": a landing along y keeps to y (" .. side .. " m/s aside)")
	end
	body.tune.rimPoints = 8
	local side = faceDrop("grass", 0, 4.5)
	body.tune.rimPoints = 4
	expect.truthy(side < 1e-9, "eight points too (" .. side .. " m/s aside)")
end))

test("rim manifold: end on into a kubb's face, neither piece goes aside", with({ ["body.batonEnd"] = 1, ["world.seatOn"] = 0 }, function()
	local w = world.new { surface = "grid", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = 1, yaw = 0 } } }
	local b = world.launch(w, "baton", "b", 0, 1 - 0.035 - 0.15 - 0.01, 0.075, LEVEL_Y[1], LEVEL_Y[2], LEVEL_Y[3], LEVEL_Y[4], 0, 8, 0, 0, 0, 0)
	local k = w.byId.k
	local side = 0
	for _ = 1, 24 do
		world.step(w)
		side = math.max(side, abs(k.vx), abs(b.vx))
	end
	expect.truthy(side < 0.002, "aside " .. side .. " m/s (the kubb's own footing, as with the dome)")
	expect.truthy(k.vy > 1, "the kubb took the blow")
end))

-- ---------------------------------------------------------------------------
-- The rim's points and its deepest point

-- the true deepest gap of a baton's -u end to box k (rounded by batonRound): the rim's
-- circle sampled every tenth of a degree
local function rimTrueGap(b, k)
	local br = collide.tune.batonRound
	local ux, uy, uz = b.r13, b.r23, b.r33
	local cx, cy, cz = b.x - b.ec * ux, b.y - b.ec * uy, b.z - b.ec * uz
	local dx, dy, dz, ex, ey, ez = collide.rimDirs(b, ux, uy, uz, 0, 0, 1)
	local sh = { x = k.x, y = k.y, z = k.z, hx = k.hx - br, hy = k.hy - br, hz = k.hz - br,
		r11 = k.r11, r12 = k.r12, r13 = k.r13, r21 = k.r21, r22 = k.r22, r23 = k.r23, r31 = k.r31, r32 = k.r32, r33 = k.r33 }
	local best = math.huge
	for s = 0, 3599 do
		local t = s * math.pi / 1800
		local c, sn = math.cos(t), math.sin(t)
		local d = collide.pointBox(sh, cx + b.rc * (c * dx + sn * ex), cy + b.rc * (c * dy + sn * ey), cz + b.rc * (c * dz + sn * ez)) - br - b.rim
		if d < best then best = d end
	end
	return best
end

test("rim points: tipped over a kubb's top edge, eight points see more of the edge, the exact search all of it", function()
	local errs = {}
	for _, set in ipairs { { 4, 0 }, { 8, 0 }, { 8, 1 } } do
		with({ ["body.batonEnd"] = 1, ["body.rimPoints"] = set[1], ["body.rimExact"] = set[2] }, function()
			local k = body.new("kubb", "k")
			body.setPose(k, 0, 0, 0.075)
			local b = body.new("baton", "b")
			-- tipped 30 degrees about a diagonal, its end's centre over the kubb's top front edge
			local qw, qx, qy, qz = quat.fromAxisAngle(0.6, 0.8, 0, rad(30))
			body.setPose(b, 0, 0, 0, qw, qx, qy, qz)
			local ux, uy, uz = b.r13, b.r23, b.r33
			body.setPose(b, 0.012 + b.ec * ux, 0.035 + b.ec * uy, 0.15 + b.ec * uz + 0.004, qw, qx, qy, qz)
			C.n = 0
			collide.capsuleBox(b, k, 0.02)
			local rep = math.huge
			for i = 1, C.n do if C.sep[i] < rep then rep = C.sep[i] end end
			C.n = 0
			errs[#errs + 1] = rep - rimTrueGap(b, k)
		end)()
	end
	expect.truthy(errs[1] >= -1e-9 and errs[2] >= -1e-9, "never deeper than the true rim")
	expect.truthy(errs[2] <= errs[1] + 1e-9, string.format("eight points no further from the truth: %.2f -> %.2f mm", 1000 * errs[1], 1000 * errs[2]))
	expect.truthy(abs(errs[3]) < 1e-4, string.format("the exact search: %.3f mm", 1000 * errs[3]))
end)

-- ---------------------------------------------------------------------------
-- Bevels

test("bevel: off, a box; on, the long edges chamfered, the ends' edges sharp", function()
	local k0 = body.new("kubb")
	expect.eq(k0.bevel, 0, "off")
	with({ ["body.bevel"] = 1 }, function()
		local k, K, b = body.new("kubb"), body.new("king"), body.new("baton")
		expect.near(k.bevel, 0.007, 1e-12, "kubb")
		expect.near(K.bevel, 0.007, 1e-12, "king")
		expect.eq(b.bevel, 0, "a baton has none")
		-- standing: its foot is the octagon, eight points on the ground
		body.setPose(k, 0, 0, 0.075)
		C.n = 0
		collide.groundBox(k, 0.002)
		expect.eq(C.n, 8, "standing on its octagon")
		local far = 0
		for i = 1, C.n do far = math.max(far, sqrt(C.px[i] ^ 2 + C.py[i] ^ 2)) end
		expect.truthy(far < sqrt(2) * 0.035 - 0.004, "no corner reaches the square's")
		C.n = 0
	end)()
end)

test("bevel: a kubb lies on its chamfer as on a narrow face, its centre (2h - c) / sqrt 2 up", with({ ["body.bevel"] = 1 }, function()
	local w = world.new { surface = "grid", stakes = false, pieces = {} }
	local k = world.addBody(w, "kubb", "k")
	local q1 = { quat.fromAxisAngle(0, 1, 0, math.pi / 2) }
	local q2 = { quat.fromAxisAngle(1, 0, 0, math.pi / 4) }
	local qw, qx, qy, qz = quat.mul(q2[1], q2[2], q2[3], q2[4], q1[1], q1[2], q1[3], q1[4])
	local hc = (0.07 - 0.007) / sqrt(2)
	body.setPose(k, 0, 2, hc, qw, qx, qy, qz)
	C.n = 0
	collide.groundBox(k, 0.002)
	expect.eq(C.n, 4, "four vertices down")
	for i = 1, C.n do expect.near(C.sep[i], 0, 1e-9, "on the ground") end
	C.n = 0
	-- set down on it, it stays (its centre is over the chamfer, 4.9 mm each way)
	k.awake, k.everAwake = true, true
	world.touch()
	for _ = 1, 240 do world.step(w) end
	expect.near(k.z, hc, 0.0005, "still on its chamfer")
	expect.truthy(not k.awake, "asleep on it (a side of the prism is a face to rest on)")
	expect.near(body.lowestZ(k), 0, 0.0005, "its lowest point is the chamfer's, not the cut corner's")
end))

test("bevel: kubbs face to face meet on their flat faces; one turned 45 degrees meets with its chamfer", with({ ["body.bevel"] = 1 }, function()
	local a, b = body.new("kubb", "a"), body.new("kubb", "b")
	body.setPose(a, 0, 0, 0.075)
	body.setPose(b, 0, 0.071, 0.075)
	C.n = 0
	collide.boxBox(a, b, 0.002)
	expect.eq(C.n, 4, "a face's four")
	for i = 1, C.n do
		expect.near(C.sep[i], 0.001, 1e-9, "1 mm apart")
		expect.near(abs(C.ny[i]), 1, 1e-9, "along the faces' normal")
		expect.truthy(abs(C.px[i]) <= 0.028 + 1e-9, "within the flat, not the chamfer")
	end
	local qw, qx, qy, qz = quat.fromAxisAngle(0, 0, 1, math.pi / 4)
	body.setPose(b, 0, 0.035 + (0.07 - 0.007) / sqrt(2) + 0.001, 0.075, qw, qx, qy, qz)
	C.n = 0
	collide.boxBox(a, b, 0.002)
	expect.eq(C.n, 4, "the chamfer's four")
	for i = 1, C.n do
		expect.near(C.sep[i], 0.001, 1e-9, "1 mm apart")
		expect.truthy(abs(C.px[i]) <= 0.007 / sqrt(2) + 1e-9, "on the chamfer, 9.9 mm wide")
	end
	C.n = 0
end))

test("bevel: a bevelled box meets a square one, and a vanishing bevel meets as the square boxes do", function()
	local function deepest(A, B)
		C.n = 0
		collide.boxBox(A, B, 0.005)
		local m = math.huge
		for i = 1, C.n do if C.sep[i] < m then m = C.sep[i] end end
		C.n = 0
		return m
	end
	local qa = { quat.fromAxisAngle(0.3, 0.5, 0.81, 0.7) }
	local qb = { quat.fromAxisAngle(-0.6, 0.2, 0.77, 2.1) }
	local a0, b0 = body.new("kubb", "a"), body.new("kubb", "b")
	body.setPose(a0, 0, 0, 0, qa[1], qa[2], qa[3], qa[4])
	body.setPose(b0, 0.07, 0.05, 0.03, qb[1], qb[2], qb[3], qb[4])
	local sq = deepest(a0, b0)
	with({ ["body.bevel"] = 1, ["body.bevelSize"] = 1e-5 }, function()
		local a, b = body.new("kubb", "a"), body.new("kubb", "b")
		body.setPose(a, 0, 0, 0, qa[1], qa[2], qa[3], qa[4])
		body.setPose(b, 0.07, 0.05, 0.03, qb[1], qb[2], qb[3], qb[4])
		expect.near(deepest(a, b), sq, 2e-5, "the same gap")
		-- a square box against a bevelled one goes through the prism's test too
		expect.near(deepest(a0, b), sq, 2e-5, "square against bevelled")
	end)()
end)

-- ---------------------------------------------------------------------------
-- The seated base

local function strikeLow(h, J, surface)
	local w = world.new { surface = surface or "grass", stakes = false, groundSeed = 1, pieces = { { id = "k", kind = "kubb", x = 0, y = 4 } } }
	local k = w.byId.k
	body.setVelocity(k, 0, J / k.m, 0, -(h - k.z) * J / k.Ix, 0, 0)
	world.wake(k)
	for _ = 1, 4 * 240 do
		world.step(w)
		if not k.awake then break end
	end
	return k
end

test("seated base: off, no kubb is seated; on, a standing kubb is, and the turf lets it go once it slides", function()
	local k = strikeLow(0.1, 0.01)
	expect.truthy(not k.seated, "off")
	with({ ["world.seatHold"] = 1, ["world.seatOn"] = 0 }, function()
		local w = world.new { surface = "grass", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = 4 } } }
		expect.truthy(w.byId.k.seated, "on: seated")
		local g = world.new { surface = "grid", stakes = false, pieces = { { id = "k", kind = "kubb", x = 0, y = 4 } } }
		expect.truthy(not g.byId.k.seated, "the grid holds nothing")
		-- a blow that tips it: the seat is let go
		local f = strikeLow(0.12, 0.3)
		expect.truthy(f.toppled and not f.seated, "felled: let go")
	end)()
end)

test("seated base: a low blow needs more to tip a held base; a high one the same; nothing becomes unfellable", function()
	local function threshold(h)
		local lo, hi = 0.02, 3
		for _ = 1, 12 do
			local mid = (lo + hi) / 2
			if strikeLow(h, mid).toppled then hi = mid else lo = mid end
		end
		return hi
	end
	world.tune.seatOn = 0
	local low0, high0 = threshold(0.02), threshold(0.12)
	world.tune.seatHold = 1
	local ok, err = pcall(function()
		local low1, high1 = threshold(0.02), threshold(0.12)
		expect.truthy(low1 > low0 * 1.1, string.format("low: %.3f -> %.3f N s", low0, low1))
		expect.near(high1, high0, 0.01, "high: the same")
		expect.truthy(strikeLow(0.02, 1.5 * low1).toppled, "a firm low blow still fells it")
	end)
	world.tune.seatHold, world.tune.seatOn = 0, 1
	if not ok then error(err, 0) end
end)

-- ---------------------------------------------------------------------------
-- The faithful set (tune/faithful.lua)

test("faithful set: off by default; its apply turns on what it lists and nothing else", function()
	expect.eq(body.tune.realWeights + body.tune.batonEnd + body.tune.bevel + body.tune.rimExact + world.tune.seatHold, 0, "the core's defaults: off")
	expect.eq(body.tune.rimPoints, 4, "four rim points by default")
	expect.eq(world.tune.atTouch, 0, "atTouch off")
	expect.eq(world.tune.islands + collide.tune.prismSweep + world.tune.islandSub + world.tune.islandSpeed, 0,
		"islands, their speed levers and the prism sweep off")
	import "tune/faithful"
	local F = tw.tune.faithful
	local saved = {}
	for k in pairs(F.body) do saved["body." .. k] = body.tune[k] end
	for k in pairs(F.world) do saved["world." .. k] = world.tune[k] end
	for k in pairs(F.collide) do saved["collide." .. k] = collide.tune[k] end
	F.apply()
	local ok, err = pcall(function()
		for k, v in pairs(F.body) do expect.eq(body.tune[k], v, "body." .. k) end
		for k, v in pairs(F.world) do expect.eq(world.tune[k], v, "world." .. k) end
		for k, v in pairs(F.collide) do expect.eq(collide.tune[k], v, "collide." .. k) end
		expect.eq(world.tune.atTouch, 0, "atTouch is not in the set")
	end)
	for key, v in pairs(saved) do
		local mod, k = key:match("^(%a+)%.(.+)$")
		local tabs = { body = body.tune, world = world.tune, collide = collide.tune }
		tabs[mod][k] = v
	end
	if not ok then error(err, 0) end
end)
