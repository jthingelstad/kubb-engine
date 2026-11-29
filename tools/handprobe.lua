-- How a person's own swing shows in the baton's flight (1.8.0; docs/notes/throw.md "The
-- arm's release"). A person's batons on the standard meter (plan.solve with q.meter and the
-- default arc, plan.launch with the nerves seeded by the swing, as session/throw throws),
-- from three populations of swings:
--   centre  the perfect swing: back and stop dead on the plan, full flick, no shake
--   bars    the Gym's fitted human hand (tools/gym/human-model.json, club part) kept to the
--           swings inside both bars and steady (the first --n such draws)
--   hand    the same hand, every swing as drawn
-- at four targets (grass, no stakes, kubbs turned 0 to 90 degrees, seeded):
--   base8   a lone kubb 8 m out
--   field4  a lone kubb 4 m out
--   col4    a pair 4 m out, the second kubb 15 cm behind the first along the throw
--   off4    a pair 4 m out, the second 12 cm behind and 8 cm to the right of the first
--   lone3, lone5, lone6, lone7   a lone kubb 3, 5, 6 or 7 m out (named only)
-- always aimed at the first kubb's centre. Per cell: the launch (the planned turns over the
-- flight, the lean at release and the cant, degrees: median and 5th to 95th percentile),
-- helicopters (the launch's legal false), and from the flight in the world, at the baton's
-- first touch of a kubb: its attitude off level end on (|att - 90|, 0 level, 90 upright;
-- median, 5th-95th, and the share within 20), the share whose first touch was a kubb, felled
-- (the aimed kubb fell), and for a pair the share where both fell.
-- A measuring tool: it changes nothing in the engine. Run it from a checkout to measure that
-- engine (it reads the core beside it).
--
--   lua5.4 tools/handprobe.lua [--n 400] [--seed 1] [--who centre,bars,hand]
--     [--targets base8,field4,col4,off4] [--cant <deg>] [--core | --pieces]
--   (--cant: every swing given a touch stroke's measured cant of that many degrees, to the side
--   the swing pulls; the recorded hand has no finger paths, so the cant's spread is not drawn)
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
local piecesMode = dofile(here .. "/pieces.lua")(arg, sourceDir)

local world, plan, flight = tw.world, tw.plan, tw.flight
local fmt, sqrt, abs, pi, atan, floor = string.format, math.sqrt, math.abs, math.pi, math.atan, math.floor
local deg, sin, cos = math.deg, math.sin, math.cos
local human = dofile(sourceDir .. "/tools/gym/human.lua")
local model = human.load(sourceDir .. "/tools/gym/human-model.json")
local part = human.part(model, "club", "baton")

local n, seed, CANT = 400, 1, nil
local who = { "centre", "bars", "hand" }
local targets = { "base8", "field4", "col4", "off4" }
local function list(s) local o = {} for v in s:gmatch("[^,]+") do o[#o + 1] = v end return o end
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v); i = i + 1
	elseif a == "--seed" then seed = tonumber(v); i = i + 1
	elseif a == "--who" then who = list(v); i = i + 1
	elseif a == "--targets" then targets = list(v); i = i + 1
	elseif a == "--cant" then CANT = tonumber(v); i = i + 1
	else error("unknown option " .. a) end
	i = i + 1
end

local PY = 1
local LAYOUT = {
	base8 = { d = 8, extra = nil },
	field4 = { d = 4, extra = nil },
	col4 = { d = 4, extra = { 0, 0.15 } },
	off4 = { d = 4, extra = { 0.08, 0.12 } },
	lone3 = { d = 3 }, lone5 = { d = 5 }, lone6 = { d = 6 }, lone7 = { d = 7 },
}

local function solveAt(d)
	local q = { projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d, release = plan.arcFor("baton", d),
		meter = plan.meter(), aimZ = plan.aimZFor("kubb") }
	return plan.solve(q, {})
end

local function planeAngle(b, dx, dy) return atan(b.r13 * dx + b.r23 * dy, b.r33) end

-- the flight to rest: the attitude at the first touch of a kubb (nil when the first thing
-- the baton hit was not one), whether the first kubb fell, and whether the second did
local function fly(L, sol, lay, yaw, yaw2)
	local d = lay.d
	local pieces = { { id = "k", kind = "kubb", x = 0, y = PY + d, yaw = yaw } }
	if lay.extra then pieces[2] = { id = "k2", kind = "kubb", x = lay.extra[1], y = PY + d + lay.extra[2], yaw = yaw2 } end
	local w = world.new { surface = "grass", stakes = false, pieces = pieces }
	local b = world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton",
		sol.handZ, sol.handFwd, L.tip or sol.handTip)
	local dx, dy = sin(L.swivel), cos(L.swivel)
	local prev = planeAngle(b, dx, dy)
	local un, att = prev, nil
	local px, pr13, pr23, pr33 = nil, nil, nil, nil
	for _ = 1, 8 * 240 do
		local before = un
		world.step(w)
		if not att then
			if w.firstHit then
				local fh = w.firstHit
				if fh.with == "k" or fh.with == "k2" then att = deg(before) % 180 else att = false end
			else
				local a = planeAngle(b, dx, dy)
				local da = a - prev
				if da > pi then da = da - 2 * pi elseif da < -pi then da = da + 2 * pi end
				un, prev = un + da, a
			end
		end
		if world.isAtRest(w) then break end
	end
	return att, w.byId.k.toppled, w.byId.k2 and w.byId.k2.toppled
end

local function quant(t, q)
	if #t == 0 then return 0 / 0 end
	table.sort(t)
	local x = q * (#t - 1)
	local lo = floor(x)
	local f = x - lo
	return t[lo + 1] + ((t[lo + 2] or t[lo + 1]) - t[lo + 1]) * f
end
local function mq(t, f)
	f = f or "%.1f"
	return fmt(f .. " [" .. f .. ", " .. f .. "]", quant(t, 0.5), quant(t, 0.05), quant(t, 0.95))
end
local function pct(a, b) return b > 0 and fmt("%5.1f%%", 100 * a / b) or "    -" end

local function swingFor(name, sol, r)
	if name == "centre" then
		return { back = sol.back, releaseAngle = sol.release, flickFrac = 1, smoothness = 1, shake = 0, pull = 1,
			how = "stopped" }
	end
	for _ = 1, 10000 do
		local sw = human.swing(sol, part, r, {})
		if name == "hand" then return sw end
		local lv = sol.level
		if abs(sw.back - sol.back) <= lv.powerHalf and abs(sw.releaseAngle - sol.release) <= lv.releaseHalf
			and (sw.shake or 0) < plan.tune.steadyBelow then return sw end
	end
	error("no swing inside the bars")
end

print(fmt("handprobe: a person's batons, standard meter, %d throws a cell, seed %d, pieces %s%s", n, seed,
	piecesMode, CANT and fmt(", a stroke's cant of %g degrees (the pull's side)", CANT) or ""))
print(" who    target | turns planned         | lean deg              | cant deg              | heli   | first kubb | off level deg         | <=20   | felled | both   | wrist rad/s")
for _, name in ipairs(who) do
	for _, tg in ipairs(targets) do
		local lay = assert(LAYOUT[tg], "no target " .. tg)
		local sol = solveAt(lay.d)
		local r = plan.rng(seed * 1000 + floor(lay.d * 100) + #name)
		local yr = plan.rng(seed * 7 + #tg)
		local turns, lean, cant, off = {}, {}, {}, {}
		local heli, kubbFirst, near, fell, both, thrown = 0, 0, 0, 0, 0, 0
		for _ = 1, n do
			local sw = swingFor(name, sol, r)
			-- (--cant) a touch stroke's swing plane tilt, every swing the same, its side the swing's pull
			if CANT then sw.cantDeg = CANT * (sw.pull or 1) end
			local L = plan.launch(sol, sw, { nerves = true }, {})
			local yaw, yaw2 = yr.next() * 90, yr.next() * 90
			turns[#turns + 1] = L.tumble * (sol.flightT or 0) / (2 * pi)
			lean[#lean + 1] = deg(L.tip or sol.handTip or 0)
			cant[#cant + 1] = L.tilt
			thrown = thrown + 1
			if not L.legal then
				heli = heli + 1
			else
				local att, f1, f2 = fly(L, sol, lay, yaw, yaw2)
				if att then
					kubbFirst = kubbFirst + 1
					local o = abs(att - 90)
					off[#off + 1] = o
					if o <= 20 then near = near + 1 end
				end
				if f1 then fell = fell + 1 end
				if f1 and f2 then both = both + 1 end
			end
		end
		print(fmt(" %-6s %-6s | %-21s | %-21s | %-21s | %s | %s     | %-21s | %s | %s | %s | %s", name, tg,
			mq(turns, "%.2f"), mq(lean), mq(cant), pct(heli, thrown), pct(kubbFirst, thrown), mq(off),
			pct(near, #off), pct(fell, thrown), LAYOUT[tg].extra and pct(both, thrown) or "    -",
			sol.wristRate and fmt("%+.2f", sol.wristRate) or "-"))
	end
end
