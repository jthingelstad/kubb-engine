-- Where the plan's batons meet a lone kubb, and what a miss looks like (2026-11-28; the
-- aim checked with the real pieces, docs/notes/throw.md "The aim with the real pieces").
-- For a lone standing kubb d metres from the stance (grass, no stakes, turned 0 to 90
-- degrees, the ground's texture seeded per throw), n throws at each range by
--   clean     the computer's plan with a clean swing (autothrow.swing at scale 0, no nerves):
--             club's level (every square level plans the same throw), its arc
--   kid, beginner, club, pro   the computer: its level's arc (plan.arcFor where
--             cpu.tune.drive knows it, else plan.sharedArcFor), autothrow.swing with the
--             level's swingScale, plan.launch with the level's nerves
--   centre    a person's dead-centre swing on the standard meter
--   hand      the person's recorded hand (tools/gym/human-model.json, club part, x1)
-- from the hand plan.solve gives, leaning as plan.launch says (L.tip), as the session
-- throws. Reported a cell:
--   hit       the kubb toppled
--   first     the baton's first touch: `kubb` (the kubb before anything), `turf` (the
--             ground first); then where: on the kubb the touch's height (cm from its
--             bottom), on the turf how far short of the kubb's near face (cm, + short)
--   off       degrees off level end on at the first touch of anything (0 level, 90 upright)
--   miss      of the throws that left it standing: short (never touched it, rests short),
--             over (never touched it, rests past it), bounced (touched the turf first, then
--             passed over or by), stood (touched it, it stood)
-- --faithful applies tune/faithful.lua (the real pieces) and tune/faithfulplan.lua (the
-- plan's values for them: the drag read from the pieces' masses), as the web and iPhone
-- will have them; --pieces the pieces alone.
-- A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/aimprobe.lua [--n 100] [--seed 11] [--ranges 1,2,3,4,5,5.27,6,7,8]
--     [--who clean,kid,beginner,club,pro,centre,hand] [--faithful | --pieces] [--release <deg>]
--     [--set plan.name=value] [--trace] (--trace: the clean throw's path, a line every 10 ms)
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
import "core/body"

local world, plan, autothrow, body = tw.world, tw.plan, tw.autothrow, tw.body
local fmt, sqrt, abs, pi, atan, floor = string.format, math.sqrt, math.abs, math.pi, math.atan, math.floor
local deg, sin, cos = math.deg, math.sin, math.cos
local human = dofile(sourceDir .. "/tools/gym/human.lua")
local model = human.load(sourceDir .. "/tools/gym/human-model.json")

local function list(s, num)
	local out = {}
	for v in s:gmatch("[^,]+") do out[#out + 1] = num and tonumber(v) or v end
	return out
end
local n, seed = 100, 11
local ranges = { 1, 2, 3, 4, 5, 5.27, 6, 7, 8 }
local who = { "clean", "kid", "beginner", "club", "pro", "centre", "hand" }
local faithful, release, trace, planTune = false, nil, false, false
local sets = {}
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v); i = i + 1
	elseif a == "--seed" then seed = tonumber(v); i = i + 1
	elseif a == "--ranges" then ranges = list(v, true); i = i + 1
	elseif a == "--who" then who = list(v); i = i + 1
	elseif a == "--release" then release = tonumber(v); i = i + 1
	elseif a == "--faithful" then faithful, planTune = true, true
	elseif a == "--pieces" then faithful = true
	elseif a == "--trace" then trace = true
	elseif a == "--set" then sets[#sets + 1] = v; i = i + 1
	else error("unknown argument " .. a) end
	i = i + 1
end
if faithful then
	import "tune/faithful"
	tw.tune.faithful.apply()
end
if planTune then
	import "tune/faithfulplan"
	tw.tune.faithfulplan.apply()
end
for _, kv in ipairs(sets) do
	local mod, key, val = kv:match("^(%a+)%.([%w_]+)=(.+)$")
	local t = mod == "world" and world.tune or (mod and tw[mod] and tw[mod].tune)
	assert(t and t[key] ~= nil, "--set plan|world|body|flight.name=value: " .. kv)
	t[key] = tonumber(val)
end

local K = body.kinds.kubb
local PY = 1
local CPU = { kid = true, beginner = true, club = true, pro = true }
local handPart = human.part(model, "club", "baton")

local function planFor(name, d)
	local q = { projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d, aimZ = plan.aimZFor("kubb") }
	local lname = name == "clean" and "club" or name
	if CPU[lname] then
		q.level = autothrow.cpuLevel(lname)
		q.release = release or (tw.cpu.knows("drive", lname) and plan.arcFor("baton", d) or plan.sharedArcFor(d))
	else
		q.meter = plan.meter()
		q.release = release or plan.arcFor("baton", d)
	end
	return plan.solve(q, {})
end

local function launchFor(name, sol, r)
	local sw
	if name == "clean" then
		sw = autothrow.swing(sol, r, 0, {})
		return plan.launch(sol, sw, {}, {})
	elseif CPU[name] then
		sw = autothrow.swing(sol, r, autothrow.tune.swingScale[name] or 1, {})
	elseif name == "centre" then
		sw = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, smoothness = 1, shake = 0,
			pull = 1, how = "stopped" }
	else
		sw = human.swing(sol, handPart, r, {})
	end
	return plan.launch(sol, sw, { nerves = r }, {})
end

-- the in-plane angle of the baton's local +z from upright toward (dx, dy)
local function planeAngle(b, dx, dy) return atan(b.r13 * dx + b.r23 * dy, b.r33) end

local function throw(sol, L, d, yaw, gseed, tr)
	local w = world.new { surface = "grass", stakes = false, groundSeed = gseed,
		pieces = { { id = "k", kind = "kubb", x = 0, y = PY + d, yaw = yaw } } }
	local b = world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton",
		sol.handZ, sol.handFwd, L.tip or sol.handTip)
	local dx, dy = sin(L.swivel), cos(L.swivel)
	local k = w.byId.k
	local o = {}
	local pr = { r13 = 0, r23 = 0, r33 = 1 }
	for s = 1, 10 * 240 do
		pr.r13, pr.r23, pr.r33 = b.r13, b.r23, b.r33
		world.step(w)
		if tr and s % 2 == 0 and not o.first then
			print(fmt("   t %.3f  x %.3f y %.3f z %.3f  v %.2f,%.2f  att %5.1f", w.time, b.x, b.y - PY, b.z,
				b.vy, b.vz, (deg(planeAngle(b, dx, dy)) % 180)))
		end
		if not o.first and w.firstContact then
			local fc = w.firstContact
			o.first = fc.with == "k" and "kubb" or "turf"
			o.off = abs((deg(planeAngle(pr, dx, dy)) % 180) - 90)
			if o.first == "kubb" then
				local px, py, pz = fc.x - k.x, fc.y - k.y, fc.z - k.z
				o.where = 100 * (k.r13 * px + k.r23 * py + k.r33 * pz + K.hz)
			else
				-- along the throw, how far short of the kubb's near face (its centre less K.hx)
				local along = (fc.x - 0) * dx + (fc.y - PY) * dy
				o.where = 100 * (d - K.hx - along)
			end
			if tr then print(fmt("   first touch: %s at %.1f cm, %.0f off level", o.first, o.where, o.off)) end
		end
		if world.isAtRest(w) then break end
	end
	o.hit = k.toppled
	o.touched = k.touchT ~= nil
	o.past = ((b.x - k.x) * dx + (b.y - k.y) * dy) > 0
	return o
end

local function quant(t, q)
	if #t == 0 then return 0 / 0 end
	table.sort(t)
	local x = q * (#t - 1)
	local lo = floor(x)
	return t[lo + 1] + ((t[lo + 2] or t[lo + 1]) - t[lo + 1]) * (x - lo)
end
local function pct(a, b) return b > 0 and fmt("%3.0f%%", 100 * a / b) or "  - " end

print(fmt("aimprobe: a lone kubb, %d throws a cell, seed %d, grass, %s pieces%s (baton drag %.5f)", n, seed,
	faithful and "the faithful" or "the core's default", planTune and ", the plan's values for them" or "",
	tw.flight.tune.dragK.baton))
print(" thrower  range |  hit | first kubb (h cm) | turf (short cm) | off level | miss: short over bounced stood")
for _, name in ipairs(who) do
	local T = { n = 0, hit = 0 }
	for _, d in ipairs(ranges) do
		local sol = planFor(name, d)
		local r = plan.rng(seed * 1000 + floor(d * 100) + #name)
		local yr = plan.rng(seed * 7 + floor(d * 100))
		local C = { n = 0, hit = 0, kubb = 0, turf = 0, kh = {}, ts = {}, off = {}, short = 0, over = 0, bounced = 0,
			stood = 0 }
		if trace and name == "clean" then
			print(fmt("  clean at %.2f m: release %.1f loft %.2f speed %.3f aimZ %.3f tumble %.3f tip %s turn %s T %.3f",
				d, sol.release, sol.loft, sol.speed, sol.aimZ, sol.tumble, tostring(sol.squareTip),
				tostring(sol.squareTurn), sol.flightT))
		end
		for j = 1, n do
			local L = launchFor(name, sol, r)
			local yaw = yr.next() * pi / 2
			local gseed = floor(1 + yr.next() * 1e6)
			if L.legal then
				local o = throw(sol, L, d, yaw, gseed, trace and name == "clean" and j == 1)
				C.n = C.n + 1
				if o.hit then C.hit = C.hit + 1 end
				if o.first == "kubb" then C.kubb = C.kubb + 1; C.kh[#C.kh + 1] = o.where
				elseif o.first == "turf" then C.turf = C.turf + 1; C.ts[#C.ts + 1] = o.where end
				if o.off then C.off[#C.off + 1] = o.off end
				if not o.hit then
					if o.touched then
						if o.first == "turf" then C.bounced = C.bounced + 1 else C.stood = C.stood + 1 end
					elseif o.first == "turf" and o.past then C.bounced = C.bounced + 1
					elseif o.past then C.over = C.over + 1
					else C.short = C.short + 1 end
				end
			end
		end
		print(fmt(" %-8s %5.2f | %s | %s (%5.1f)      | %s (%5.1f)    | %5.1f     | %5d %4d %7d %5d",
			name, d, pct(C.hit, C.n), pct(C.kubb, C.n), quant(C.kh, 0.5), pct(C.turf, C.n), quant(C.ts, 0.5),
			quant(C.off, 0.5), C.short, C.over, C.bounced, C.stood))
		T.n, T.hit = T.n + C.n, T.hit + C.hit
	end
	print(fmt(" %-8s  all  | %s", name, pct(T.hit, T.n)))
end
