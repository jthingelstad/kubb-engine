-- The faithful set's two fixes for kubb on kubb (built switched off; docs/notes/physics.md
-- "The real pieces"): bevelled kubbs met on the axis that parts them at the step's end
-- (collide.tune.prismSweep), and the island of touching pieces stepped in substeps with its
-- pair contacts warm started (world.tune.islands). Each test turns its switches on and puts
-- them back; off, nothing changes (the golden hashes and tools/physdump.lua's output).
import "core/world"
import "core/flight"
import "core/drill"
import "core/throwplan"
local world, body, collide = tw.world, tw.body, tw.collide
local C = collide.C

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

-- two bevelled kubbs side by side, 2 mm apart across x, the first moved on along y so its
-- corner has come up beside the second's (their chamfers facing each other 6.9 mm apart),
-- moving on along y at 2 m/s and tipping forward
local function slidePast()
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "a", kind = "kubb", x = 0, y = 0.0083, yaw = 0 },
		{ id = "b", kind = "kubb", x = -0.072, y = 0.072, yaw = 0 } } }
	local a, b = w.byId.a, w.byId.b
	body.setPose(a, 0, 0.0083, a.hz, 1, 0, 0, 0)
	body.setPose(b, -0.072, 0.072, b.hz, 1, 0, 0, 0)
	body.setVelocity(a, 0, 2, 0, -26, 0, 0)
	return a, b
end

test("prism sweep: a kubb sliding past a neighbour's corner is not held at the chamfers' gap", with({
	["body.bevel"] = 1 }, function()
	local a, b = slidePast()
	collide.dt = 1 / 240
	local margin = 0.002 + 4 / 240
	collide.reset()
	collide.boxBox(a, b, margin)
	expect.truthy(C.n > 0, "off: speculative contacts across the chamfers")
	local ny = C.ny[1]
	expect.truthy(ny < -0.5 or ny > 0.5, string.format("off: their normal is the diagonal (ny %.2f)", ny))
	collide.tune.prismSweep = 1
	collide.reset()
	collide.boxBox(a, b, margin)
	collide.tune.prismSweep = 0
	expect.eq(C.n, 0, "on: at the step's end the 2 mm gap across x parts them: nothing to hold")
end))

test("prism sweep: a face coming at a face keeps its contacts", with({
	["body.bevel"] = 1, ["collide.prismSweep"] = 1 }, function()
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "a", kind = "kubb", x = 0, y = 0, yaw = 0 },
		{ id = "b", kind = "kubb", x = 0, y = 0.072, yaw = 0 } } }
	local a, b = w.byId.a, w.byId.b
	body.setPose(a, 0, 0, a.hz, 1, 0, 0, 0)
	body.setPose(b, 0, 0.072, b.hz, 1, 0, 0, 0)
	body.setVelocity(a, 0, 2, 0, 0, 0, 0)
	collide.dt = 1 / 240
	collide.reset()
	collide.boxBox(a, b, 0.002 + 2 / 240)
	expect.truthy(C.n >= 4, "the four points of the facing faces: " .. C.n)
	for i = 1, C.n do expect.near(math.abs(C.ny[i]), 1, 1e-9, "along the throw") end
	-- and at rest 2 mm apart (a column waiting for a blow): kept, so a blow inside the step reaches it
	body.setVelocity(a, 0, 0, 0, 0, 0, 0)
	collide.reset()
	collide.boxBox(a, b, 0.0025)
	expect.truthy(C.n >= 4, "at rest: kept")
end))

test("feature ids: the same contacts find the same features from one step to the next", with({
	["body.bevel"] = 1 }, function()
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "a", kind = "kubb", x = 0, y = 0, yaw = 0 },
		{ id = "b", kind = "kubb", x = 0, y = 0.0705, yaw = 3 } } }
	local a, b = w.byId.a, w.byId.b
	collide.reset()
	collide.boxBox(a, b, 0.003)
	local n = C.n
	expect.truthy(n > 0, "touching")
	local seen = {}
	for i = 1, n do
		expect.truthy(not seen[C.feat[i]], "each feature once")
		seen[C.feat[i]] = true
	end
	body.setPose(a, a.x + 0.0002, a.y, a.z, a.qw, a.qx, a.qy, a.qz)
	collide.reset()
	collide.boxBox(a, b, 0.003)
	expect.eq(C.n, n, "the same count")
	for i = 1, C.n do expect.truthy(seen[C.feat[i]], "the same features") end
end))

-- a kubb pushed to slide alone across the turf, far from anything
local function slideAlone()
	local w = world.new { surface = "grass", stakes = false, groundSeed = 3, pieces = {
		{ id = "k", kind = "kubb", x = 0, y = 2, yaw = 10 },
		{ id = "far", kind = "kubb", x = 2, y = 6, yaw = 0 } } }
	local k = w.byId.k
	body.setVelocity(k, 0.3, 1.5, 0, 0, 0, 0)
	world.wake(k)
	for _ = 1, 240 do world.step(w) end
	return k
end

test("islands: a piece alone (nothing in reach) is stepped once, bit for bit as without", function()
	local k0 = slideAlone()
	local k1
	with({ ["world.islands"] = 8 }, function() k1 = slideAlone() end)()
	expect.eq(k1.x, k0.x, "x")
	expect.eq(k1.y, k0.y, "y")
	expect.eq(k1.qw, k0.qw, "its turn")
end)

test("islands: a lone flight takes the lone step as before", with({ ["world.islands"] = 8 }, function()
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "k", kind = "kubb", x = 0, y = 6, yaw = 0 } } }
	world.launchBaton(w, 0, 0, 0, 30, 9, 8, 0)
	world.step(w)
	expect.eq(w.loneStep, w.steps, "the lone path")
end))

-- (world.tune.islandSub) the island's substeps follow its fastest piece: a column struck
-- hard takes them all; once it is slow, one step
test("islands: islandSub gives a fast island its substeps and a slow one a single step", with({
	["world.islands"] = 8, ["world.islandSub"] = 1 }, function()
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "a", kind = "kubb", x = 0, y = 1, yaw = 0 }, { id = "b", kind = "kubb", x = 0, y = 1.07, yaw = 0 } } }
	local a = w.byId.a
	body.setVelocity(a, 0, 3.5, 0, 0, 0, 0)
	world.wake(a)
	local r0 = w.runs or w.steps
	world.step(w)
	expect.eq(w.runs - r0, 4, "3.5 m/s and the step's fall: four substeps")
	body.setVelocity(a, 0, 0.2, 0, 0, 0, 0)
	body.setVelocity(w.byId.b, 0, 0.2, 0, 0, 0, 0)
	world.wake(w.byId.b)
	r0 = w.runs
	world.step(w)
	expect.eq(w.runs - r0, 1, "slow: one step")
end))

-- a kubb lying across two lying kubbs: it settles and sleeps, warm started
local function stack()
	local quat = tw.quat
	local L = { quat.fromAxisAngle(0, 1, 0, math.pi / 2) }   -- lying, along x
	local w = world.new { surface = "grass", stakes = false, pieces = {
		{ id = "l1", kind = "kubb", x = 0, y = 1, qw = L[1], qx = L[2], qy = L[3], qz = L[4] },
		{ id = "l2", kind = "kubb", x = 0, y = 1.075, qw = L[1], qx = L[2], qy = L[3], qz = L[4] } } }
	local top = world.addBody(w, "kubb", "top")
	local zw, zx, zy, zz = quat.fromAxisAngle(0, 0, 1, math.pi / 2)
	local qw, qx, qy, qz = quat.mul(zw, zx, zy, zz, L[1], L[2], L[3], L[4])   -- lying, along y
	body.setPose(top, 0, 1.0375, 0.07 + 0.035 + 0.001, qw, qx, qy, qz)
	world.wake(top)
	return w, top
end

test("islands: a kubb lying across two settles and sleeps, its contacts warm started", with({
	["world.islands"] = 8 }, function()
	local w, top = stack()
	local slept
	for s = 1, 480 do
		world.step(w)
		if not top.awake and not slept then slept = s end
	end
	expect.truthy(slept and slept < 480, "asleep within 2 s: " .. tostring(slept))
	expect.truthy(top.pw and top.pw.n > 0, "its pair contacts were stored by feature")
end))

-- ---------------------------------------------------------------------------
-- The MuJoCo comparison used the old masses and bevels (tools/mjref
-- `--cases column`, column.py; docs/notes/physics.md "The real pieces").
-- Keep that setup for the comparison and exercise the rounded pieces
-- separately. Both use the same flat, rigid plane and initial velocities.
local cases = dofile("tools/mjref/cases.lua")
local COLS = dofile("tests/fixtures/contact/columns.lua")
local LIST = cases.columnFrom(COLS)
local LEGACY = {
	["body.realWeights"] = 1, ["body.batonEnd"] = 1, ["body.rimPoints"] = 8,
	["body.rimExact"] = 1, ["body.bevel"] = 1, ["collide.prismSweep"] = 1,
	["world.ground"] = 1, ["world.deadLanding"] = 0, ["world.seatHold"] = 1,
	["world.islands"] = 8, ["world.islandSub"] = 0.5,
}
-- the faithful set as tune/faithful.lua lists it (its apply is not called: each test sets it
-- and puts it back)
import "tune/faithful"
local FAITHFUL = {}
for _, mod in ipairs { "body", "world", "collide" } do
	for k, v in pairs(tw.tune.faithful[mod]) do FAITHFUL[mod .. "." .. k] = v end
end
local function but(sets, changes)
	local s = {}
	for k, v in pairs(sets) do s[k] = v end
	for k, v in pairs(changes) do s[k] = v end
	return s
end

local function flat()
	local s = {}
	for k, v in pairs(world.surfaces.grass) do s[k] = v end
	s.texture, s.dig, s.bite = nil, 0, 0
	return s
end

local function toppled(layout, kind, list, onFall)
	local down, of = 0, 0
	for _, c in ipairs(list or LIST) do
		if c.extra.layout == layout and c.extra.kind == kind then
			local w = world.new { surface = flat(), stakes = false, groundSeed = 1, ground = false }
			for _, d in ipairs(c.bodies) do
				local p, q, v, a = d.pos, d.quat, d.vel, d.angvel
				if d.projectile then
					world.launch(w, d.kind, d.id, p[1], p[2], p[3], q[1], q[2], q[3], q[4], v[1], v[2], v[3], a[1], a[2], a[3])
				else
					local b = world.addPiece(w, { id = d.id, kind = d.kind, x = p[1], y = p[2], z = p[3],
						qw = q[1], qx = q[2], qy = q[3], qz = q[4] })
					if not d.resting then
						body.setVelocity(b, v[1], v[2], v[3], a[1], a[2], a[3])
						world.wake(b)
					end
				end
			end
			local n = math.floor(c.duration / world.tune.dt + 0.5)
			for _ = 1, n do
				world.step(w)
				if world.isAtRest(w) then break end
			end
			local set = {}
			for _, id in ipairs(world.result(w).toppled) do set[id] = true end
			for _, id in ipairs(c.extra.field) do
				of = of + 1
				if set[id] then
					down = down + 1
					if onFall then onFall(c.params, id) end
				end
			end
		end
	end
	return down, of
end

local function within(name, down, of, lo, hi, band)
	expect.truthy(down >= lo and down <= hi, string.format("%s: %d of %d toppled, pinned %d to %d%s",
		name, down, of, lo, hi, band and " (MuJoCo " .. band .. ")" or ""))
end

test("legacy set: the piles stand as MuJoCo's with the same bevels, the sweep's work", with(LEGACY, function()
	local d, of = toppled("block2x3", "pile")
	expect.eq(of, 72)
	-- ours 43 (60%); MuJoCo 38 to 45 (53 to 62%); the sweep off 55 (76%)
	within("block2x3", d, of, 37, 47, "38 to 45")
	d, of = toppled("pile7", "pile")
	-- ours 40 (48%); MuJoCo 44 to 52 (52 to 62%); the sweep off 66 (79%)
	within("pile7", d, of, 34, 50, "44 to 52")
end))

test("legacy set: without the sweep the bevels over-fell the piles (the defect it fixes)", with(but(LEGACY, {
	["collide.prismSweep"] = 0, ["world.islands"] = 0 }), function()
	local d = toppled("block2x3", "pile")
	expect.truthy(d >= 50, "block2x3 without the sweep: " .. d .. " of 72 (55 measured)")
end))

test("legacy set: a touching column of six struck by a baton, the islands' work", with(LEGACY, function()
	local d, of = toppled("col6-0", "baton")
	expect.eq(of, 108)
	-- ours 50 (46%); MuJoCo 54 to 67 (50 to 62%); without the islands 28 (26%)
	within("col6-0 baton", d, of, 42, 62, "54 to 67")
	-- and the same column pushed by its front kubb, kubb on kubb alone: no more than MuJoCo's
	d, of = toppled("col6-0", "push")
	expect.eq(of, 54)
	-- ours 6 of 54 (11%); MuJoCo 5 to 7 (9 to 13%); without the islands 10 (19%)
	within("col6-0 push", d, of, 2, 9, "5 to 7")
end))

-- A baton tipped 45 degrees, lower end first, into a touching column of five at 8 m/s
-- (tools/arrivalprobe.lua's sweep, attitude 135; tools/mjref `--cases tipped`, 12 phases):
-- its lower end meets the front kubb's face low and is thrown up over the column (it
-- leaves at 1.3 m/s along the throw and 3.2 up in ours, 1.25 to 1.29 and 3.4 to 3.5 in
-- MuJoCo), so the column is pushed, not felled. MuJoCo with the same pieces fells 0 to 16
-- of 60 (0 to 1.3 a throw); ours 12. Without the islands the column took the blow as one
-- block (every kubb 0.66 to 0.78 m/s in the step of the touch) and fell: 41 of 60.
test("legacy set: a baton tipped lower end first fells as few of a touching column as MuJoCo's", with(LEGACY,
	function()
		local list = cases.tipped({ speeds = { 8 }, attitudes = { 135 }, phases = 12 })
		local d, of = toppled("col5", "tipped", list)
		expect.eq(of, 60)
		within("tipped 135 at 8 m/s", d, of, 0, 24, "0 to 16")
	end))

-- 3.2, on the same rigid plane. The stock and musl Lua runs differ by a
-- few falls in the baton cases. These are regression checks for the
-- rounded pieces, independent of the MuJoCo figures for the old set.
test("rounded pieces: an upright baton reaches into both piles and a touching column", with(FAITHFUL, function()
	local d, of = toppled("block2x3", "pile")
	expect.eq(of, 72)
	within("block2x3", d, of, 37, 47)
	d, of = toppled("pile7", "pile")
	expect.eq(of, 84)
	within("pile7", d, of, 40, 50)
	d, of = toppled("col6-0", "baton")
	expect.eq(of, 108)
	within("col6-0 baton", d, of, 48, 62)
end))

test("rounded pieces: only the highest, strongest push fells the last kubb in a touching column", with(FAITHFUL, function()
	local d, of = toppled("col6-0", "push", LIST, function(p, id)
		expect.eq(p.h, 0.14)
		expect.eq(p.J, 1)
		expect.eq(id, "k6")
	end)
	expect.eq(of, 54)
	expect.eq(d, 1)
end))

test("rounded pieces: a tipped baton skips over the touching column at 8 m/s", with(FAITHFUL, function()
	local list = cases.tipped({ speeds = { 8 }, attitudes = { 135 }, phases = 12 })
	local d, of = toppled("col5", "tipped", list)
	expect.eq(of, 60)
	expect.eq(d, 0)
end))
