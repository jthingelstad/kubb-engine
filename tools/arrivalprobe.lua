-- How a baton arrives at a kubb, and what the arrival passes on (2026-11-28; the owner,
-- owner-2026-11-28#s6 to #s9: "it is ALL about how the baton hits the Kubb"; players
-- time the turn so the baton meets the kubb level and end on). Two parts.
--
-- arrival  batons thrown as the game throws them, at a lone standing kubb d metres from
--          the stance (grass, no stakes, turned 0 to 90 degrees, seeded) and at the two
--          tight groups of tests/fixtures/drive/positions.lua (group1 from the baseline,
--          group2 from an advantage line), by
--            kid, beginner, club, pro  the computer: autothrow.choose's plan and hand
--                     (the level's arc, plan.arcFor where cpu.tune.drive knows it, else
--                     plan.sharedArcFor; plan.solve, autothrow.swing with the level's
--                     swingScale, plan.launch with the level's nerves), at the kubb itself,
--                     without Choose's choice of target and stance
--            centre   a person's dead-centre swing on the standard meter (meterprobe's
--                     perfect swing: plan.solve with q.meter, plan.launch with the nerves)
--            hand     the person's recorded hand (tools/gym/human-model.json, club part),
--                     as meterprobe's hand x1
--          from the hand plan.solve gives (handZ, handFwd, handTip, as autothrow.launch).
--          At the baton's first touch of a standing kubb (its pose the step before the
--          contact, which is the pose the contact was found in):
--            att      its attitude in its turning plane, folded to a line: 0 upright, 90
--                     level and end on along the flight, 180 upright again. Under 90 the
--                     upper end leads, over 90 the lower end does
--            off      degrees from level end on (|att - 90|: 0 level, 90 upright); `near`
--                     is the share within 20
--            lead     which end leads: `top` (the end that was up at release) or `bot`
--            turns    turns made since release (the in-plane angle, unwrapped)
--            h        the contact's height on the kubb (cm from its bottom face)
--            v, w     the baton's speed (m/s) and turning rate (rad/s)
--            part     where on the baton: its side (the cylinder), or its end, split as a
--                     real baton's end is (owner-2026-11-28#s2, #s3: a flat face with a
--                     rounded rim of about 7 mm): `face` within 15 mm of the axis, `rim` beyond.
--                     The engine's end is a dome either way (core/body: a capsule)
--            skip     the share that met the turf first
--          and then, at rest: fell (the struck kubb toppled), kubbs (standing kubbs felled),
--          travel (the struck kubb's move, cm, median), kept (the baton's speed 0.05 s
--          after the touch over its speed at it, median) and on (the share where the
--          baton rested more than 10 cm past the struck kubb's place, along the throw).
--          Each number is the median and, in brackets, the 25th to 75th percentile.
-- sweep    the arrival set directly: the baton launched level (loft 0) a short gap before
--          the kubb's face (0.35 m from its leading point to the face), its tip chosen so
--          the attitude at contact is the one asked (0 to 180 degrees in --step steps), its
--          lowest point above the ground from launch to contact for every attitude, its
--          centre at the kubb's mid-height where that allows (higher where an upright
--          baton needs it), turning at --rate rad/s (default: the pro plan's at 8 m), at
--          each --speeds, into a lone kubb, a touching column of five and a loose group of
--          five, at the engine's weights (kubb 400 g, baton 250 g, core/body) and at a
--          weighed tournament set's (460 g and 320 g, owner-2026-11-28#s1; set here in the
--          tool's copy of body.kinds, never in core). --phases throws a cell, the gap
--          stepped by a millimetre each so the 240 Hz step falls differently. Reported:
--          the attitude met (mean), energy (the most kinetic energy the front kubb holds in
--          the 0.05 s after the touch, a share of the baton's at the touch, mean), kubbs
--          the baton lost in it (one less its kinetic energy 0.05 s after the touch over
--          its energy at the touch, mean), kubbs felled (mean) and the front kubb's travel
--          (cm, mean).
-- A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/arrivalprobe.lua [--parts arrival,sweep] [--n 200] [--seed 11]
--     [--ranges 2,3,4,5,6,8] [--groups group1,group2] [--who kid,beginner,club,pro,centre,hand]
--     [--speeds 6,8,10] [--step 15] [--rate <rad/s>] [--phases 6]
--     [--layouts lone,col5,loose] [--weights engine,real] [--set plan.name=value]
--     [--trace <attitude>:<phase> [--steps 60]] (sweep: that one throw of each layout and
--     speed, step by step: the baton's centre, attitude and speed, each kubb's speed along
--     the throw and turn, and every pair's normal impulse in the step, N s)
--   (--set plan.square=1 or 0: the square arrival at every level and meter, plan.squareFor; on from
--   1.5.0 at club, pro and a person's meters; also --set world.|body.|collide.name=value:
--   body.batonEnd=1 and world.atTouch=1, built switched off. With body.realWeights=1 the
--   core's own weights apply and --weights engine keeps them)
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
import "core/autothrow"
import "core/flight"
import "core/collide"
-- --faithful: the real pieces (tune/faithful.lua) and the plan's values for them
-- (tune/faithfulplan.lua), as the web and the iPhone will have them; --pieces: the pieces alone
for k = #arg, 1, -1 do
	if arg[k] == "--faithful" or arg[k] == "--pieces" then
		local a = table.remove(arg, k)
		import "tune/faithful"
		tw.tune.faithful.apply()
		if a == "--faithful" then
			import "tune/faithfulplan"
			tw.tune.faithfulplan.apply()
		end
	end
end

local world, plan, autothrow, flight, body = tw.world, tw.plan, tw.autothrow, tw.flight, tw.body
local fmt, sqrt, abs, pi, atan, floor = string.format, math.sqrt, math.abs, math.pi, math.atan, math.floor
local deg, rad, sin, cos = math.deg, math.rad, math.sin, math.cos
local POS = dofile(sourceDir .. "/tests/fixtures/drive/positions.lua")
local human = dofile(sourceDir .. "/tools/gym/human.lua")
local model = human.load(sourceDir .. "/tools/gym/human-model.json")

local function list(s, num)
	local out = {}
	for v in s:gmatch("[^,]+") do out[#out + 1] = num and tonumber(v) or v end
	return out
end
local n, seed = 200, 11
local parts = { arrival = true, sweep = true }
local ranges = { 2, 3, 4, 5, 6, 8 }
local groups = { "group1", "group2" }
local who = { "kid", "beginner", "club", "pro", "centre", "hand" }
local speeds, step, rate, phases = { 6, 8, 10 }, 15, nil, 6
local layouts = { "lone", "col5", "loose" }
local weights = { "engine", "real" }
local traceAtt, tracePh, traceSteps = nil, nil, 60
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v)
	elseif a == "--seed" then seed = tonumber(v)
	elseif a == "--parts" then parts = {}; for _, p in ipairs(list(v)) do parts[p] = true end
	elseif a == "--ranges" then ranges = list(v, true)
	elseif a == "--groups" then groups = v == "none" and {} or list(v)
	elseif a == "--who" then who = list(v)
	elseif a == "--speeds" then speeds = list(v, true)
	elseif a == "--step" then step = tonumber(v)
	elseif a == "--rate" then rate = tonumber(v)
	elseif a == "--phases" then phases = tonumber(v)
	elseif a == "--layouts" then layouts = list(v)
	elseif a == "--weights" then weights = list(v)
	elseif a == "--trace" then traceAtt, tracePh = v:match("^([%d%.]+):(%d+)$"); traceAtt, tracePh = tonumber(traceAtt), tonumber(tracePh)
	elseif a == "--steps" then traceSteps = tonumber(v)
	elseif a == "--set" then
		-- --set plan.name=value: a plan tunable for this run (plan.square=0|1: the square
		-- arrival, per level and meter); or world., body., collide. (body.batonEnd=1: the
		-- baton's real end, built switched off)
		local mod, key, val = v:match("^(%a+)%.([%w_]+)=(.+)$")
		if mod == "plan" and key == "square" then
			-- the square arrival's switch is per level and meter (1.5.0): set at every one
			local n = assert(tonumber(val), "--set plan.square=0|1")
			for _, set in ipairs { plan.levels, plan.meters } do for _, lv in pairs(set) do lv.square = n end end
			for _, name in ipairs(plan.LEVELS) do autothrow.cpuLevel(name).square = n end
		else
			local t = mod == "world" and world.tune or (mod and tw[mod] and tw[mod].tune)
			assert(t and t[key] ~= nil, "--set plan|world|body|collide.name=value: " .. v)
			t[key] = tonumber(val)
		end
	else error("unknown argument " .. a) end
	i = i + 2
end

local K, B = body.kinds.kubb, body.kinds.baton
local HL, R = B.hl, B.r
local FACE_R = 0.015 -- m from the axis: a real baton's flat face, inside its ~7 mm rim
local WEIGHTS = { engine = { kubb = K.mass, baton = B.mass }, real = { kubb = 0.46, baton = 0.32 } }
local function setWeights(name)
	local wt = assert(WEIGHTS[name], "no weights " .. name)
	K.mass, B.mass = wt.kubb, wt.baton
end

-- ---------------------------------------------------------------------------
-- Watching a throw

local function speedOf(b) return sqrt(b.vx * b.vx + b.vy * b.vy + b.vz * b.vz) end

local function ke(b)
	local lx = b.r11 * b.wx + b.r21 * b.wy + b.r31 * b.wz
	local ly = b.r12 * b.wx + b.r22 * b.wy + b.r32 * b.wz
	local lz = b.r13 * b.wx + b.r23 * b.wy + b.r33 * b.wz
	return 0.5 * b.m * (b.vx * b.vx + b.vy * b.vy + b.vz * b.vz)
		+ 0.5 * (b.Ix * lx * lx + b.Iy * ly * ly + b.Iz * lz * lz)
end

-- the in-plane angle of the baton's local +z (the end up at release) from upright,
-- toward the flight direction (dx, dy): 0 upright, +90 that end forward
local function planeAngle(b, dx, dy)
	return atan(b.r13 * dx + b.r23 * dy, b.r33)
end

-- Run world w with baton b launched along (dx, dy) until rest. standing: id -> true for
-- the standing kubbs that count. Returns nil when the baton touched no standing kubb
-- first (another piece, or nothing), else the arrival and the outcome.
local snap = {}
local function watch(w, b, dx, dy, standing)
	local a0 = planeAngle(b, dx, dy)
	local prev, unwrapped = a0, a0
	local o, hitStep, v0, ke0, front
	for s = 1, 8 * 240 do
		-- the pose the next step's contacts are found in
		snap.x, snap.y, snap.z = b.x, b.y, b.z
		snap.r13, snap.r23, snap.r33 = b.r13, b.r23, b.r33
		snap.v, snap.w = speedOf(b), sqrt(b.wx * b.wx + b.wy * b.wy + b.wz * b.wz)
		snap.unwrapped, snap.ke = unwrapped, ke(b)
		world.step(w)
		if not hitStep then
			local ang = planeAngle(b, dx, dy)
			local da = ang - prev
			if da > pi then da = da - 2 * pi elseif da < -pi then da = da + 2 * pi end
			unwrapped, prev = unwrapped + da, ang
		end
		if not hitStep and w.firstHit then
			local fh = w.firstHit
			local k = w.byId[fh.with]
			if not (k and standing[fh.with]) then return nil end
			hitStep, front = s, k
			o = { skip = w.firstContact ~= fh, id = fh.with, kx = k.x, ky = k.y }
			-- attitude: the in-plane angle at the snapshot, folded to a line
			local th = snap.unwrapped
			local line = deg(th) % 180
			o.att, o.off = line, abs(line - 90)
			o.turns = (th - a0) / (2 * pi)
			local fwd = snap.r13 * dx + snap.r23 * dy
			o.lead = fwd >= 0 and "top" or "bot"
			o.v, o.w = snap.v, snap.w
			v0, ke0 = snap.v, snap.ke
			-- the contact on the kubb (standing until this step): height from its bottom face
			local px, py, pz = fh.x - k.x, fh.y - k.y, fh.z - k.z
			o.h = k.r13 * px + k.r23 * py + k.r33 * pz + k.hz
			-- on the baton: along its axis from the centre, and off it
			local cx, cy, cz = fh.x - snap.x, fh.y - snap.y, fh.z - snap.z
			local along = cx * snap.r13 + cy * snap.r23 + cz * snap.r33
			if abs(along) <= HL + 1e-4 then o.part = "side"
			else
				local ox, oy, oz = cx - along * snap.r13, cy - along * snap.r23, cz - along * snap.r33
				o.part = sqrt(ox * ox + oy * oy + oz * oz) < FACE_R and "face" or "rim"
			end
			o.energy = 0
		end
		if hitStep then
			local e = ke(front)
			if s <= hitStep + 12 and ke0 > 0 and e / ke0 > o.energy then o.energy = e / ke0 end
			if s == hitStep + 12 then
				o.kept = v0 > 0 and speedOf(b) / v0 or 0
				o.lost = ke0 > 0 and 1 - ke(b) / ke0 or 0
			end
		end
		if world.isAtRest(w) then break end
	end
	if not hitStep then return nil end
	local r = world.result(w)
	o.felled = 0
	for _, id in ipairs(r.toppled) do if standing[id] then o.felled = o.felled + 1 end end
	o.fell = front.toppled
	o.travel = sqrt((front.x - o.kx) ^ 2 + (front.y - o.ky) ^ 2)
	o.on = ((b.x - o.kx) * dx + (b.y - o.ky) * dy) > 0.10
	o.kept, o.lost = o.kept or 0, o.lost or 1
	return o
end

-- ---------------------------------------------------------------------------
-- Statistics

local function quant(t, q)
	if #t == 0 then return 0 / 0 end
	local x = q * (#t - 1)
	local lo = floor(x)
	local f = x - lo
	return t[lo + 1] + ((t[lo + 2] or t[lo + 1]) - t[lo + 1]) * f
end
local function mqs(t, k, f)
	table.sort(t)
	k = k or 1
	f = f or "%.0f"
	return fmt(f .. " (" .. f .. "-" .. f .. ")", k * quant(t, 0.5), k * quant(t, 0.25), k * quant(t, 0.75))
end
local function pct(a, b) return b > 0 and fmt("%3.0f%%", 100 * a / b) or "  - " end

-- ---------------------------------------------------------------------------
-- Part 1: arrivals as the game throws

local PY = 1
local CPU = { kid = true, beginner = true, club = true, pro = true }

-- the plan and launch for thrower `name` from (px, py) to (tx, ty)
local function planFor(name, px, py, tx, ty)
	local dx, dy = tx - px, ty - py
	local d = sqrt(dx * dx + dy * dy)
	local q = { projectile = "baton", px = px, py = py, tx = tx, ty = ty, aimZ = plan.aimZFor("kubb") }
	if CPU[name] then
		q.level = autothrow.cpuLevel(name)
		q.release = tw.cpu.knows("drive", name) and plan.arcFor("baton", d) or plan.sharedArcFor(d)
	else
		q.meter = plan.meter()
		q.release = plan.arcFor("baton", d)
	end
	return plan.solve(q, {})
end
local handPart = human.part(model, "club", "baton")
local function launchFor(name, sol, r)
	local sw
	if CPU[name] then
		sw = autothrow.swing(sol, r, autothrow.tune.swingScale[name] or 1, {})
	elseif name == "centre" then
		sw = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, smoothness = 1, shake = 0,
			pull = 1, how = "stopped" }
	else
		sw = human.swing(sol, handPart, r, {})
	end
	return plan.launch(sol, sw, { nerves = r }, {})
end

local function newCell() return { att = {}, off = {}, turns = {}, h = {}, v = {}, w = {}, travel = {}, kept = {},
	n = 0, hits = 0, near = 0, top = 0, side = 0, face = 0, rim = 0, skip = 0, fell = 0, felled = 0, on = 0 } end
local function add(C, o)
	C.hits = C.hits + 1
	for _, key in ipairs { "att", "off", "turns", "h", "v", "w", "travel", "kept" } do
		local t = C[key]
		t[#t + 1] = o[key]
	end
	if o.off <= 20 then C.near = C.near + 1 end
	if o.lead == "top" then C.top = C.top + 1 end
	C[o.part] = C[o.part] + 1
	if o.skip then C.skip = C.skip + 1 end
	if o.fell then C.fell = C.fell + 1 end
	C.felled = C.felled + o.felled
	if o.on then C.on = C.on + 1 end
end
local function row(label, C)
	local h = C.hits
	print(fmt(" %-15s %4d | %-12s %-12s %s | %s | %-16s | %-12s | %-15s | %-15s | face %s rim %s side %s | %s | %s %4.2f | %-12s | %-15s | %s",
		label, h, mqs(C.att), mqs(C.off), pct(C.near, h), pct(C.top, h), mqs(C.turns, 1, "%.2f"), mqs(C.h, 100),
		mqs(C.v, 1, "%.1f"), mqs(C.w, 1, "%.1f"), pct(C.face, h), pct(C.rim, h), pct(C.side, h), pct(C.skip, h),
		pct(C.fell, h), h > 0 and C.felled / h or 0, mqs(C.travel, 100), mqs(C.kept, 1, "%.2f"), pct(C.on, h)))
end

if parts.arrival then
	print(fmt("arrivalprobe: arrivals as the game throws, %d throws a cell, seed %d (grass)", n, seed))
	print(" thrower, target  hits | att (25-75)  off level    near | top  | turns            | h cm         | v m/s           | w rad/s         | first touch on the baton    | skip | fell kubbs | travel cm    | kept            | on")
	for _, name in ipairs(who) do
		local all = newCell()
		for _, d in ipairs(ranges) do
			local sol = planFor(name, 0, PY, 0, PY + d)
			local r = plan.rng(seed * 1000 + floor(d * 100) + #name)
			local yr = plan.rng(seed * 7 + floor(d * 100))
			local C = newCell()
			for _ = 1, n do
				local L = launchFor(name, sol, r)
				local yaw = yr.next() * pi / 2
				if L.legal then
					local w = world.new { surface = "grass", stakes = false,
						pieces = { { id = "k", kind = "kubb", x = 0, y = PY + d, yaw = yaw } } }
					local b = world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton",
						sol.handZ, sol.handFwd, L.tip or sol.handTip)
					local o = watch(w, b, sin(L.swivel), cos(L.swivel), { k = true })
					if o then add(C, o); add(all, o) end
				end
			end
			row(fmt("%s %g m", name, d), C)
		end
		for _, g in ipairs(groups) do
			local pos = assert(POS[g], "no group " .. g)
			local st, tg = pos.stance, pos.pieces[pos.target]
			local sol = planFor(name, st.x, st.y, tg.x, tg.y)
			local r = plan.rng(seed * 3000 + #g * 31 + #name)
			local standing = {}
			for k, p in ipairs(pos.pieces) do if p.kind == "kubb" and not p.lying then standing["p" .. k] = true end end
			local C = newCell()
			for _ = 1, n do
				local L = launchFor(name, sol, r)
				if L.legal then
					local w = world.new { surface = "grass", pieces = POS.pieces(pos) }
					local b = world.launchBaton(w, st.x, st.y, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton",
						sol.handZ, sol.handFwd, L.tip or sol.handTip)
					local o = watch(w, b, sin(L.swivel), cos(L.swivel), standing)
					if o then add(C, o) end
				end
			end
			row(fmt("%s %s", name, g), C)
		end
		row(fmt("%s lone, all", name), all)
	end
end

-- ---------------------------------------------------------------------------
-- Part 2: the arrival set directly

local LAYOUTS = {
	lone = { { 0, 0 } },
	-- face to face along the throw, touching
	col5 = { { 0, 0 }, { 0, 0.07 }, { 0, 0.14 }, { 0, 0.21 }, { 0, 0.28 } },
	-- five kubbs 7 to 16 cm apart, uneven, a few turned (owner-2026-11-28#s17, a loose group)
	loose = { { 0, 0 }, { -0.09, 0.13, 20 }, { 0.10, 0.12, -10 }, { -0.03, 0.27, 35 }, { 0.12, 0.29, 5 } },
}

-- --trace: one throw step by step (the baton, each kubb, each pair's impulse in the step)
function traceThrow(w, b, nk)
	local P, order = {}, {}
	w.onContact = function(_, a, o, _, lnet)
		if not o then return end
		local ka, kb = a.id, o.id
		if ka > kb then ka, kb = kb, ka end
		local key = ka .. "-" .. kb
		if not P[key] then P[key] = 0; order[#order + 1] = key end
		P[key] = P[key] + lnet
	end
	print(fmt("  trace: attitude %g, phase %d; per step: the baton (y, z, attitude, vy, vz, w), each kubb (vy, wx), pairs (N s)",
		traceAtt, tracePh))
	local hit = false
	for s = 1, traceSteps * 30 do
		for _, k in ipairs(order) do P[k] = 0 end
		world.step(w)
		hit = hit or w.firstHit ~= nil
		if hit then
			local line = { fmt("%4d b %.3f %.3f %5.0f %+5.2f %+5.2f %+6.1f", s, b.y, b.z, math.deg(math.atan(b.r23, b.r33)),
				b.vy, b.vz, b.wx) }
			for k = 1, nk do
				local kb = w.byId["k" .. k]
				line[#line + 1] = fmt("k%d %+5.2f %+5.1f", k, kb.vy, kb.wx)
			end
			for _, key in ipairs(order) do if P[key] ~= 0 then line[#line + 1] = fmt("%s %.3f", key, P[key]) end end
			print(table.concat(line, "  "))
			traceSteps = traceSteps - 1
			if traceSteps <= 0 then break end
		end
	end
	w.onContact = nil
	error("trace done", 0)
end

if parts.sweep then
	if not rate then
		local sol = plan.solve({ projectile = "baton", px = 0, py = 0, tx = 0, ty = 8, release = plan.sharedArcFor(8),
			level = autothrow.cpuLevel("pro"), aimZ = plan.aimZFor("kubb") }, {})
		rate = sol.tumble
	end
	local GAP = 0.35
	local G = 9.81
	print(fmt("\narrivalprobe: the arrival set directly, %d throws a cell (the gap stepped 1 mm each), turning %.2f rad/s (grass)",
		phases, rate))
	for _, wname in ipairs(weights) do
		setWeights(wname)
		print(fmt(" weights %s: kubb %.0f g, baton %.0f g", wname, 1000 * body.massOf("kubb", K), 1000 * body.massOf("baton", B)))
		for _, lname in ipairs(layouts) do
			local lay = assert(LAYOUTS[lname], "no layout " .. lname)
			local head = fmt("  %-6s v  |", lname)
			for a = 0, 180, step do head = head .. fmt(" %6d", a) end
			print(head .. "   (attitude asked)")
			for _, v in ipairs(speeds) do
				local A, E, L, F, T = {}, {}, {}, {}, {}
				local ground = 0
				for a = 0, 180, step do
					local sa, se, sl, sf, st, m = 0, 0, 0, 0, 0, 0
					for ph = 0, phases - 1 do
						local th = rad(a)
						-- the baton's reach ahead of its centre at contact, and the time to it
						local reach = HL * abs(sin(th)) + R
						local gap = GAP + 0.001 * ph
						local tc = gap / v
						local tip = th - rate * tc
						-- the lowest point from launch to contact: the larger |cos| of the two
						-- attitudes (the turn is under 30 degrees here, and monotone)
						local c = math.max(abs(cos(tip)), abs(cos(th)))
						if (tip < 0 and th > 0) or (tip < pi and th > pi) then c = 1 end
						local drop = 0.5 * G * tc * tc
						local zc = math.max(K.hz, HL * c + R + 0.005)
						local z0 = zc + drop
						local pieces = {}
						for k, p in ipairs(lay) do
							pieces[k] = { id = "k" .. k, kind = "kubb", x = p[1], y = p[2], yaw = rad(p[3] or 0) }
						end
						local w = world.new { surface = "grass", stakes = false, groundSeed = 1, pieces = pieces }
						local standing = {}
						for k = 1, #lay do standing["k" .. k] = true end
						local y0 = -K.hy - gap - reach
						local b = world.launchBaton(w, 0, y0, 0, 0, v, rate, 0, "baton", z0, 0, tip)
						if traceAtt and a == traceAtt and ph == tracePh then traceThrow(w, b, #lay) end
						local o = watch(w, b, 0, 1, standing)
						if o then
							if o.skip then ground = ground + 1 end
							-- the attitude met, as a difference from the one asked (a line: within 90)
							local da = (o.att - a + 90) % 180 - 90
							sa, se, sl, sf, st, m = sa + da, se + o.energy, sl + o.lost, sf + o.felled, st + 100 * o.travel, m + 1
						end
					end
					A[#A + 1], E[#E + 1], L[#L + 1], F[#F + 1], T[#T + 1] = m > 0 and a + sa / m or 0 / 0,
						m > 0 and se / m or 0 / 0, m > 0 and sl / m or 0 / 0, m > 0 and sf / m or 0 / 0, m > 0 and st / m or 0 / 0
				end
				local function line(label, t, f)
					local s = fmt("  %5s %2d |", label, v)
					for _, x in ipairs(t) do s = s .. fmt(f, x) end
					return s
				end
				print(line("att", A, " %6.0f"))
				print(line("energy", E, " %6.2f"))
				print(line("lost", L, " %6.2f"))
				print(line("felled", F, " %6.2f"))
				print(line("travel", T, " %6.0f"))
				if ground > 0 then print(fmt("  (%d throws met the ground first)", ground)) end
			end
		end
	end
	setWeights("engine")
end
