-- The physics step's cost on the desktop for the throws the Playdate's performance check
-- times (playdate-kubb source/perfbench.lua: a person's clean baton into a close cluster of
-- six field kubbs from 5 m and from 1 m, the drive at it from 1.5 m, an 8 m baton at a base
-- kubb; and core/bench's scenario and match throws), so a physics change can be held to the
-- device's budget before it reaches the device (docs/notes/physics.md "The real pieces").
-- Each throw is stepped to rest --reps times; reported per throw: steps, ms per step over
-- the throw (the device's figure), ms per step of the steps with two or more pieces awake,
-- and the most contacts in a step. --jitter n throws each of perfbench's n times, the
-- target moved by up to 3 cm each way (fixed offsets), so a change that alters what a
-- throw does is costed over several outcomes, not one. A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/impactbench.lua [--reps 20] [--jitter 1] [--prof] (each phase of world.step) [--set body.batonEnd=1] [--set world.atTouch=1] ...
--     (--set world|body|collide|plan.name=value, as many as wanted)
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/.."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
end
import "core/tw"
import "core/world"
import "core/throwplan"
import "core/match"
import "core/bench"
import "core/drill"
import "core/quat"
local world, plan, match, bench, quat = tw.world, tw.plan, tw.match, tw.bench, tw.quat
local fmt, clock = string.format, os.clock

local reps, jitter, prof = 20, 1, false
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--reps" then reps = tonumber(v)
	elseif a == "--jitter" then jitter = tonumber(v)
	elseif a == "--prof" then prof = true; i = i - 1
	elseif a == "--set" then
		local mod, key, val = v:match("^(%a+)%.([%w_]+)=(.+)$")
		local t = mod == "world" and world.tune or (tw[mod] and tw[mod].tune)
		assert(t and t[key] ~= nil, "--set world|body|collide|plan.name=value: " .. v)
		t[key] = tonumber(val)
	else error("unknown argument " .. a) end
	i = i + 2
end

-- perfbench's pieces (view frame): the base kubbs, the king, the close cluster
local function standing(id, kind, x, y, yaw)
	local qw, qx, qy, qz = quat.fromAxisAngle(0, 0, 1, yaw or 0)
	return { id = id, kind = kind, x = x, y = y, qw = qw, qx = qx, qy = qy, qz = qz, toppled = false }
end
local function basePieces()
	local p = {}
	for k, x in ipairs { -2, -1, 0, 1, 2 } do p[k] = standing("b" .. k, "kubb", x, 8, 0) end
	p[#p + 1] = standing("king", "king", 0, 4, 0)
	return p
end
local CLUSTER = {
	{ 1.00, 5.00, 0.1 }, { 1.18, 5.12, -0.2 }, { 0.83, 5.10, 0.3 },
	{ 1.05, 5.28, 0.0 }, { 0.80, 5.32, -0.4 }, { 1.24, 5.36, 0.2 },
}
local function cluster()
	local p = basePieces()
	for k, c in ipairs(CLUSTER) do p[#p + 1] = standing("f" .. k, "kubb", c[1], c[2], c[3]) end
	return p
end
local function base8()
	local p = basePieces()
	p[#p + 1] = standing("f1", "kubb", 0.8, 5.0, 0.2)
	p[#p + 1] = standing("f2", "kubb", -0.9, 5.6, -0.3)
	return p
end

-- a person's clean baton (the meter's plan, a perfect swing) from (px, py) at (tx, ty)
local CLEAN = { back = 0, releaseAngle = 0, flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" }
local JX, JY = 0, 0   -- this variant's offset of the target (--jitter)
local function cleanBaton(w, tx, ty, px, py, kind)
	tx, ty = tx + JX, ty + JY
	local d = math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2)
	local sol = plan.solve({ projectile = "baton", px = px, py = py, tx = tx, ty = ty,
		release = plan.arcFor("baton", d), meter = plan.meter(), aimZ = plan.aimZFor(kind) }, {})
	CLEAN.back, CLEAN.releaseAngle = sol.back, sol.release
	local L = plan.launch(sol, CLEAN, { projectile = "baton", tilt = 0, spin = 0, level = sol.level }, {})
	world.launchBaton(w, px, py, L.swivel, L.loft, L.speed, L.tumble, L.tilt or 0, "baton1", sol.handZ, sol.handFwd,
		L.tip or sol.handTip)
end

local THROWS = {
	{ "cluster 5m", function()
		local w = world.new { surface = "grass", pieces = cluster() }
		cleanBaton(w, 1.0, 5.0, 1.0, 0, "field")
		return w
	end },
	{ "cluster 1m", function()
		local w = world.new { surface = "grass", pieces = cluster() }
		cleanBaton(w, 1.0, 5.0, 1.0, 4.0, "field")
		return w
	end },
	{ "drive 1.5m", function()
		local w = world.new { surface = "grass", pieces = cluster() }
		cleanBaton(w, 1.0, 5.0, 1.0, 3.5, "field")
		return w
	end },
	{ "8m base", function()
		local w = world.new { surface = "grass", pieces = base8() }
		cleanBaton(w, 0, 8, 0, 0, "base")
		return w
	end },
	{ "bench", function() return bench.world(false) end },
	{ "bench debris", function() return bench.world(true) end },
}
for _, t in ipairs(bench.matchThrows) do
	THROWS[#THROWS + 1] = { "match " .. t.name, function()
		local s = bench.matchSetup(t.projectile)
		local w = world.new { surface = "grass", pieces = match.worldPieces(s) }
		local a = bench.matchThrow(t)
		if a.drill then
			local sol = tw.drill.solve(a.drill.markerX, a.drill.markerY, 0, {})
			local L = tw.drill.launch(sol, { power = sol.band, smoothness = 1, tilt = 0 }, 0, {})
			world.launchDrill(w, s.kubb, sol.x, 0, L.swivel, L.loft, L.speed, L.noseDown, L.rollLand, L.spin, L.wobble)
		else
			world.launchBaton(w, a.x, a.y, a.swivel, a.loftDeg, a.speed, a.tumbleRate, a.tilt, s.batonId)
		end
		return w
	end }
end

print(fmt("impactbench: %d reps a throw; ms per step on this machine", reps))
local P
if prof then P = world.newProf(clock); world.prof = P end
print("  throw        | steps | ms/step | multi steps | ms/multi step | contacts max | toppled")
for _, T in ipairs(THROWS) do
	local steps, busy, ms, mbusy, cmax, topp = 0, 0, 0, 0, 0, 0
	local fixed = T[1]:find("^bench") or T[1]:find("^match")   -- (fixed launches: no jitter)
	local nv = fixed and 1 or jitter
	for rep = 1, reps * nv do
		local v = (rep - 1) % nv
		JX, JY = v == 0 and 0 or ((v * 0.6180339887) % 1 - 0.5) * 0.06, v == 0 and 0 or ((v * 0.4142135624) % 1 - 0.5) * 0.06
		local w = T[2]()
		local n = 0
		while not world.isAtRest(w) and n < 4000 do
			local t0 = clock()
			world.step(w)
			local dt = clock() - t0
			n = n + 1
			busy = busy + dt
			if w.awakeCount >= 2 then ms, mbusy = ms + 1, mbusy + dt end
			if w.contacts > cmax then cmax = w.contacts end
		end
		steps = steps + n
		topp = topp + #world.result(w).toppled
	end
	local runs = reps * nv
	print(fmt("  %-12s | %5d | %7.4f | %11d | %13.4f | %12d | %.2f", T[1], steps // runs, busy * 1000 / steps, ms // runs,
		ms > 0 and mbusy * 1000 / ms or 0, cmax, topp / runs))
	if P then
		local parts = {}
		for _, k in ipairs(world.PHASES) do parts[#parts + 1] = fmt("%s %.4f", k, P[k] * 1000 / steps); P[k] = 0 end
		print("    " .. table.concat(parts, ", ") .. fmt(", narrow pairs %.2f a step", P.narrow / steps))
		P.narrow = 0
	end
end
