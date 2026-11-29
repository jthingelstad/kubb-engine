-- The physics step's cost on the desktop for the throws the Playdate's performance check
-- times (playdate-kubb source/perfbench.lua: a person's clean baton into a close cluster of
-- six field kubbs from 5 m and from 1 m, the drive at it from 1.5 m, an 8 m baton at a base
-- kubb; and core/bench's scenario and match throws), so a physics change can be held to the
-- device's budget before it reaches the device (docs/notes/physics.md "The real pieces").
-- Each throw is stepped to rest --reps times; reported per throw: steps, ms per step over
-- the throw (the device's figure), ms per step of the steps with two or more pieces awake,
-- and the most contacts in a step, the worst frame (the dearest four steps in a row: a
-- 60 Hz frame of the 240 Hz step) and the whole throw's time (mean and worst: the clients
-- compute a throw whole at release, core/playback.finish, so that is the stall a throw
-- costs). --jitter n throws each of perfbench's n times, the
-- target moved by up to 3 cm each way (fixed offsets), so a change that alters what a
-- throw does is costed over several outcomes, not one. A measuring tool: it changes nothing in the engine.
--
-- Beside perfbench's: a lone flight (a baton thrown 8 m onto empty grass), a touching
-- column of six struck end on at 9 m/s and a pile of seven struck at 9 m/s (the cases of
-- tests/fixtures/contact/columns.lua, as tools/columnprobe.lua makes them, on grass).
-- tools/impactbench.mjs runs this same file under wasmoon, the web's Lua.
--
--   lua5.4 tools/impactbench.lua [--reps 20] [--jitter 1] [--prof] (each phase of world.step) [--set body.batonEnd=1] [--set world.atTouch=1] ...
--     [--faithful] [--only "cluster 5m,col6 struck"]
--     (--set world|body|collide|plan.name=value, as many as wanted; --faithful applies
--     tune/faithful.lua and tune/faithfulplan.lua first, and --set then overrides it)
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/.."
local imported = {}
-- (loaded by tools/slicebench.lua for its throws, the engine already loaded: its import kept)
if not rawget(_G, "__impactbenchThrows") then
	function import(name)
		if imported[name] then return nil end
		imported[name] = true
		return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
	end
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
local only, sets = nil, {}
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--reps" then reps = tonumber(v)
	elseif a == "--jitter" then jitter = tonumber(v)
	elseif a == "--prof" then prof = true; i = i - 1
	elseif a == "--faithful" then
		import "tune/faithful"
		tw.tune.faithful.apply()
		import "tune/faithfulplan"
		tw.tune.faithfulplan.apply()
		i = i - 1
	elseif a == "--only" then
		only = {}
		for name in v:gmatch("[^,]+") do only[name] = true end
	elseif a == "--set" then sets[#sets + 1] = v
	else error("unknown argument " .. a) end
	i = i + 2
end
for _, v in ipairs(sets) do
	local mod, key, val = v:match("^(%a+)%.([%w_]+)=(.+)$")
	local t = mod == "world" and world.tune or (tw[mod] and tw[mod].tune)
	assert(t and t[key] ~= nil, "--set world|body|collide|plan.name=value: " .. v)
	t[key] = tonumber(val)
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

-- a case of tests/fixtures/contact/columns.lua, made as tools/columnprobe.lua makes it
-- (on grass as the game has it: its texture, dig and bite)
local columnCases
local function columnCase(id)
	if not columnCases then
		local cases = dofile(sourceDir .. "/tools/mjref/cases.lua")
		columnCases = cases.columnFrom(dofile(sourceDir .. "/tests/fixtures/contact/columns.lua"))
	end
	local c
	for _, x in ipairs(columnCases) do if x.id == id then c = x end end
	assert(c, "no case " .. id)
	local w = world.new { surface = "grass", stakes = false, groundSeed = 1 }
	for _, d in ipairs(c.bodies) do
		local p, q, v, a = d.pos, d.quat, d.vel, d.angvel
		if d.projectile then
			world.launch(w, d.kind, d.id, p[1], p[2], p[3], q[1], q[2], q[3], q[4], v[1], v[2], v[3], a[1], a[2], a[3])
		else
			world.addPiece(w, { id = d.id, kind = d.kind, x = p[1], y = p[2], z = p[3], qw = q[1], qx = q[2],
				qy = q[3], qz = q[4] })
		end
	end
	return w
end

local THROWS = {
	{ "lone flight", function()
		local w = world.new { surface = "grass", pieces = {} }
		cleanBaton(w, 0, 8, 0, 0, "base")
		return w
	end },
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
	{ "col6 struck", function() return columnCase("col-col6-0-b0.045-9-0") end },
	{ "pile7 struck", function() return columnCase("col-pile7-x0-9-0") end },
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

-- (tools/slicebench.lua loads this file for its throws: the list, nothing run)
if rawget(_G, "__impactbenchThrows") then return THROWS end

print(fmt("impactbench: %d reps a throw; ms per step on this machine", reps))
local P
if prof then P = world.newProf(clock); world.prof = P end
-- the clock's own cost a call (wasmoon's clock is a call out to JavaScript)
local c0 = clock()
for _ = 1, 1000 do clock() end
local clockCost = (clock() - c0) / 1001
print(fmt("  (a clock call costs %.5f ms here; taken off each step's time)", clockCost * 1000))
print("  throw        | steps | ms/step | multi steps | ms/multi step | contacts max | toppled | worst frame ms | throw ms mean / worst")
local ring = { 0, 0, 0, 0 }
for _, T in ipairs(THROWS) do
	if only and not only[T[1]] then goto continue end
	local steps, busy, ms, mbusy, cmax, topp = 0, 0, 0, 0, 0, 0
	local worstFrame, worstThrow = 0, 0
	local fixed = T[1]:find("^bench") or T[1]:find("^match")   -- (fixed launches: no jitter)
	local nv = fixed and 1 or jitter
	for rep = 1, reps * nv do
		local v = (rep - 1) % nv
		JX, JY = v == 0 and 0 or ((v * 0.6180339887) % 1 - 0.5) * 0.06, v == 0 and 0 or ((v * 0.4142135624) % 1 - 0.5) * 0.06
		local w = T[2]()
		local n = 0
		local thr = 0
		ring[1], ring[2], ring[3], ring[4] = 0, 0, 0, 0
		while not world.isAtRest(w) and n < 4000 do
			local t0 = clock()
			world.step(w)
			local dt = clock() - t0 - clockCost
			if dt < 0 then dt = 0 end
			n = n + 1
			busy = busy + dt
			thr = thr + dt
			ring[n % 4 + 1] = dt
			local f = ring[1] + ring[2] + ring[3] + ring[4]
			if f > worstFrame then worstFrame = f end
			if w.awakeCount >= 2 then ms, mbusy = ms + 1, mbusy + dt end
			if w.contacts > cmax then cmax = w.contacts end
		end
		steps = steps + n
		if thr > worstThrow then worstThrow = thr end
		topp = topp + #world.result(w).toppled
	end
	local runs = reps * nv
	print(fmt("  %-12s | %5d | %7.4f | %11d | %13.4f | %12d | %.2f | %.3f | %.1f / %.1f", T[1], steps // runs,
		busy * 1000 / steps, ms // runs, ms > 0 and mbusy * 1000 / ms or 0, cmax, topp / runs, worstFrame * 1000,
		busy * 1000 / runs, worstThrow * 1000))
	if P then
		local parts = {}
		for _, k in ipairs(world.PHASES) do parts[#parts + 1] = fmt("%s %.4f", k, P[k] * 1000 / steps); P[k] = 0 end
		print("    " .. table.concat(parts, ", ") .. fmt(", narrow pairs %.2f a step", P.narrow / steps))
		P.narrow = 0
	end
	::continue::
end
