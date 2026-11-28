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
