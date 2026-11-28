-- tools/mjref/export.lua: writes the game's geometry, masses, inertias and
-- contact and material tunables (params.json) and the canonical scenarios
-- (cases.json) for the MuJoCo side (tools/mjref/mjsim.py).
--   lua5.4 tools/mjref/export.lua build/mjref [--cases drive [--per 30]]
local M = dofile((arg[0]:match("^(.*)/[^/]*$") or ".") .. "/common.lua")
local json = M.json
local out = assert(arg[1], "usage: export.lua <outdir>")
local world, body, flight, drill, plan, collide = tw.world, tw.body, tw.flight, tw.drill, tw.plan, tw.collide

local kinds = {}
for _, name in ipairs { "kubb", "king", "baton" } do
	local k = body.kinds[name]
	-- the switches of docs/notes/physics.md "The real pieces" (--set, common.lua): the
	-- weighed masses, and the shapes MuJoCo can give the real pieces: a baton with a flat
	-- end is a cylinder (its rim sharp: MuJoCo has no rounded cylinder), a bevelled kubb or
	-- king a box with its four long edges cut flat (a convex mesh)
	local mass = body.massOf(name, k)
	local Ix, Iy, Iz = body.inertia(k, mass)
	local b = body.new(name)
	local shape = k.shape == 1 and "box" or "capsule"
	if shape == "capsule" and b.rim > 0 then shape = "cylinder" end
	if shape == "box" and (b.bevel or 0) > 0 then shape = "bevelbox" end
	kinds[name] = { shape = shape, hx = k.hx, hy = k.hy, hz = k.hz,
		hl = k.hl, r = k.r, length = k.length, mass = mass, inertia = { Ix, Iy, Iz },
		bevel = (b.bevel or 0) > 0 and b.bevel or nil, rim = b.rim > 0 and b.rim or nil }
end
local surfaces = {}
for _, name in ipairs(world.SURFACES) do
	local s = world.surfaces[name]
	surfaces[name] = { mu = s.mu, e = s.e, roll = s.roll, dig = s.dig, bite = s.bite }
end
local t = world.tune
local params = {
	kinds = kinds, surfaces = surfaces,
	world = { dt = t.dt, g = t.g, pairMu = t.pairMu, pairE = t.pairE, restitutionSpeed = t.restitutionSpeed,
		batonTurnHold = t.batonTurnHold, sleepLin = t.sleepLin, sleepAng = t.sleepAng, sleepTime = t.sleepTime,
		toppleDeg = t.toppleDeg, aeroK = t.aeroK, margin = t.margin, iterations = t.iterations },
	dragK = flight.tune.dragK, handHeight = flight.tune.handHeight,
	batonRound = collide.tune.batonRound,
	drill = { noseDownDeg = drill.tune.noseDownDeg, spiral = drill.tune.spiral, landZ = drill.tune.landZ },
	plan = { spinPerStep = plan.tune.spinPerStep, tumbleTurns = plan.levels.club.tumbleTurns },
}
local function write(name, s)
	local f = assert(io.open(out .. "/" .. name, "w"))
	f:write(s, "\n")
	f:close()
end
write("params.json", json.encode(params))
local list = M.list()
write("cases.json", json.encode(list))
print(string.format("export: %d cases -> %s", #list, out))
