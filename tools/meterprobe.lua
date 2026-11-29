-- The person's meter, measured (0.13; docs/notes/throw.md "The person's meter"). Every
-- person throws on one meter (plan.meters, plan.meterLevel), whatever level the computer
-- plays at, so the bars carry the difficulty by distance. For a lone standing kubb d
-- metres from the stance (grass, no stakes, turned 0 to 90 degrees, seeded), planned and
-- launched as the session plans a person's throw (plan.solve with q.meter, plan.launch
-- with the nerves; the field arc and aim height under 6 m, the base kubb's from 6 m):
--   perfect   a perfect swing (back and stop dead on the plan, full flick, no shake):
--             the share that touched and that fell, and that came back PULLED
--   honest    swings drawn evenly across the inside of both bars, a full flick and a
--             shake even in 0..steadyBelow: the share that fell and that came back
--             PULLED; then a dead-centre swing with the same shakes
--   hand      the Gym's fitted human thrower (tools/gym/human-model.json, the --hand
--             part, club by default), its misses about the target centre scaled x2 (a
--             newcomer), x1 (the recorded people) and x0.5 (a master; human.scale): the
--             share that fell, and in brackets the share inside both bars and steady,
--             beside the reference row each should land on (TARGETS)
--   drill     a drilled kubb (the inkast) onto a spot in the far half's corner, one tap
--             of spin, into an empty half: the recorded hand (the --hand drill part)
--             on the person's meter, steady swings drawn evenly inside both bars and a
--             dead-centre steady swing on it, and the computer
--             at club and pro (autothrow's swing at its level, as it drills): the
--             median and rms rest distance from the spot (cm), the share within a
--             kubb's length (0.15 m) and within 0.3 m, the share that landed dead
--             (world.tune deadLanding), that rested out of the pitch, and the mean
--             scatter; the recorded hand at each of --hands' scales
--   corners   (1.3.0, only when named) a steady, full-flick swing at the four corners and
--             four edge midpoints of both bars (0.999 of each half width), at a lone kubb
--             turned 0 to 90 degrees, 3 to 10 m: the misses, each with its range, swing
--             and turn, per meter (--meters). On a meter with no nerves every one must
--             fell (docs/notes/throw.md "The bars' corners")
-- A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/meterprobe.lua [--n 400] [--ranges 4,6,8]
--     [--parts perfect,honest,hand,drill,corners] (corners only when named)
--     [--meters easy,standard,hard,kid] (the corners part's meters) [--corner-ranges 4,8]
--     [--corner-step 0.5] (metres between its ranges, 3 to 10) [--corner-yaw 15] (degrees
--     between the kubb's turns, 0 to 90) [--hand club] [--seed 1]
--     [--meter kid] (a meter of plan.meters; the Kid meter, 0.15.0, also counts a helicopter
--     as thrown, as the Kid rules do) [--hands 2,1,0.5] (the hand scales the hand part draws)
--     [--set plan.meters.standard.powerHalf8=4] (one tune a --set; a surface's number as
--     world.surfaces.grid.mu=0.5) [--surface grass|sand|snow|grid]
--     [--scene day|night|tournament|beach|minnesota|neon] [--pitches 20] (1.8.0: the drill part's
--     throws spread over this many of the scene's pitches, seeds 1000 on; with the ground on)
--     [--king] (the perfect, honest and hand parts throw at a lone king, aimed as the
--     king is, instead of a kubb) [--arc line|shared] (the baton's default arc: 0.16's line, or the line before,
--     plan.sharedArcFor) [--model tools/gym/human-model-0.7.json] (the fitted model the hand and
--     drill parts draw from; the one before the 2026-11-22 refit, for comparison)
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
import "core/drill"
-- The pieces (1.7.0, tools/pieces.lua): by default the web's and the iPhone's, tune/faithful.lua
-- and tune/faithfulplan.lua as tune/pointer.lua applies them; --core the core's defaults (the
-- Playdate's); --pieces the faithful pieces alone (--faithful, the old flag, is the default).
local piecesMode = dofile(here .. "/pieces.lua")(arg, sourceDir)

local world, plan, autothrow, flight, drill = tw.world, tw.plan, tw.autothrow, tw.flight, tw.drill
local fmt, sqrt, abs, min, max = string.format, math.sqrt, math.abs, math.min, math.max
local human = dofile(sourceDir .. "/tools/gym/human.lua")
local modelPath = sourceDir .. "/tools/gym/human-model.json"
for k = 1, #arg - 1 do if arg[k] == "--model" then modelPath = arg[k + 1] end end
local model = human.load(modelPath)

local n, seed, hand = 400, 1, "club"
local meterName, hands = nil, { 2, 1, 0.5 }
local SURFACE = "grass"
local SCENE, PITCHES = nil, 20   -- (1.8.0) the drill part's pitches: the scene's shape, this many seeds
ARC = "line"
local ranges = { 4, 6, 8 }
local parts = { perfect = true, honest = true, hand = true, drill = true }
local cornerMeters, cornerRanges, cornerStep, cornerYaw = nil, nil, 0.5, 15
local function list(s, num)
	local out = {}
	for v in s:gmatch("[^,]+") do out[#out + 1] = num and tonumber(v) or v end
	return out
end
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v); i = i + 1
	elseif a == "--seed" then seed = tonumber(v); i = i + 1
	elseif a == "--ranges" then ranges = list(v, true); i = i + 1
	elseif a == "--hand" then hand = v; i = i + 1
	elseif a == "--surface" then SURFACE = v; i = i + 1
	elseif a == "--scene" then SCENE = v; i = i + 1
	elseif a == "--pitches" then PITCHES = tonumber(v); i = i + 1
	elseif a == "--meter" then meterName = v; i = i + 1
	elseif a == "--hands" then hands = list(v, true); i = i + 1
	elseif a == "--meters" then cornerMeters = list(v); i = i + 1
	elseif a == "--corner-ranges" then cornerRanges = list(v, true); i = i + 1
	elseif a == "--corner-step" then cornerStep = tonumber(v); i = i + 1
	elseif a == "--corner-yaw" then cornerYaw = tonumber(v); i = i + 1
	elseif a == "--arc" then ARC = v; i = i + 1
	elseif a == "--model" then i = i + 1
	elseif a == "--king" then KING = true
	elseif a == "--parts" then
		parts = {}
		for _, p in ipairs(list(v)) do parts[p] = true end
		i = i + 1
	elseif a == "--set" then
		local path, val = v:match("^([^=]+)=(.+)$")
		assert(path, "--set path=value")
		local t, keys = tw, list(path:gsub("%.", ","))
		for k = 1, #keys - 1 do t = assert(t[keys[k]], "no " .. path) end
		local cur = t[keys[#keys]]
		if type(cur) == "boolean" or val == "true" or val == "false" then
			t[keys[#keys]] = val == "true"
		else
			assert(cur == nil or type(cur) == "number", path .. " is not a number")
			t[keys[#keys]] = tonumber(val)
		end
		i = i + 1
	else error("unknown option " .. a) end
	i = i + 1
end

local PY = 1
local METER = plan.meter(meterName)
local KID = meterName == "kid"   -- the Kid rules: a helicopter counts as thrown
local STEADY = plan.tune.steadyBelow

local function throwAt(d, yaw, L)
	local w = world.new { surface = SURFACE, stakes = false,
		pieces = { { id = "k", kind = KING and "king" or "kubb", x = 0, y = PY + d, yaw = yaw } } }
	local h, fwd, _, _, tip = flight.handAt(d)
	-- leaning as the plan's square arrival lets go of it (L.tip), as the session throws
	-- (2026-11-28: until then upright, so from 1.5.0 every square plan arrived a quarter
	-- turn off and this tool's person's figures were too low)
	world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton", h, fwd, L.tip or tip)
	local k = w.byId.k
	local touched = false
	for _ = 1, 8 * 240 do
		world.step(w)
		if k.touchT then touched = true end
		if world.isAtRest(w) then break end
	end
	return touched, k.toppled
end

local function solveAt(d, meter)
	-- the default arc a person's circle on the kubb gets: from 0.16 the lowered line (the
	-- drive close in); --arc shared for the line before
	local kind = KING and "king" or (d >= 6 and "base" or "field")
	local release = ARC == "shared" and plan.sharedArcFor(d) or plan.arcFor("baton", d)
	return plan.solve({ projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d,
		release = release, meter = meter or METER, aimZ = plan.aimZFor(kind) }, {})
end

local function pct(a, b) return b > 0 and 100 * a / b or 0 end


print(fmt("meterprobe: the person's meter (%s), %d throws a cell, seed %d, pieces %s", meterName or plan.tune.meter, n, seed, piecesMode))
print("bars by range (half widths, degrees): power / release, and the release's pull past its bar (deg/deg)")
for _, d in ipairs(ranges) do
	local sol = solveAt(d)
	print(fmt("  %4.1f m  %5.1f / %5.1f  %.3f   (power target %.1f..%.1f, release %.1f..%.1f)", d,
		sol.level.powerHalf, sol.level.releaseHalf, sol.level.pullPerDeg or 0, sol.powerLo, sol.powerHi,
		sol.releaseLo, sol.releaseHi))
end

if parts.perfect then
	print("\nperfect swing")
	print("  range | touched | fell | pulled")
	for _, d in ipairs(ranges) do
		local sol = solveAt(d)
		local sw = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" }
		local r, yr = plan.rng(seed * 1000 + d * 17), plan.rng(seed * 77 + d)
		local T, F, P = 0, 0, 0
		for _ = 1, n do
			local L = plan.launch(sol, sw, { nerves = r }, {})
			local t, f = throwAt(d, yr.next() * math.pi / 2, L)
			if t then T = T + 1 end
			if f then F = F + 1 end
			if L.sideV ~= 0 then P = P + 1 end
		end
		print(fmt("  %3.0f m |  %3.0f%%   | %3.0f%% | %3.0f%%", d, pct(T, n), pct(F, n), pct(P, n)))
	end
end

if parts.honest then
	print("\nhonest bars: inside both bars, steady (shake 0..steadyBelow), full flick")
	print("  range | in the bars: fell | pulled | dead centre: fell | pulled")
	for _, d in ipairs(ranges) do
		local sol = solveAt(d)
		local lv = sol.level
		local r, nr, yr = plan.rng(seed * 500 + d * 13), plan.rng(seed * 900 + d * 7), plan.rng(seed * 77 + d)
		local F, P, C, CP = 0, 0, 0, 0
		for _ = 1, n do
			local shake = r.next() * STEADY * 0.999
			local sw = { back = sol.back + (2 * r.next() - 1) * lv.powerHalf * 0.999,
				releaseAngle = sol.release + (2 * r.next() - 1) * lv.releaseHalf * 0.999,
				flickFrac = 1, shake = shake, smoothness = 1 - shake, pull = r.next() < 0.5 and -1 or 1, how = "stopped" }
			local yaw = yr.next() * math.pi / 2
			local L = plan.launch(sol, sw, { nerves = nr }, {})
			assert(L.powerV == 0 and L.releaseV == 0 and L.steady)
			local _, f = throwAt(d, yaw, L)
			if f then F = F + 1 end
			if L.sideV ~= 0 then P = P + 1 end
			sw.back, sw.releaseAngle = sol.back, sol.release
			L = plan.launch(sol, sw, { nerves = nr }, {})
			_, f = throwAt(d, yaw, L)
			if f then C = C + 1 end
			if L.sideV ~= 0 then CP = CP + 1 end
		end
		print(fmt("  %3.0f m |        %3.0f%%      |  %3.0f%%  |        %3.0f%%        |  %3.0f%%", d,
			pct(F, n), pct(P, n), pct(C, n), pct(CP, n)))
	end
end

local scaled = function(sw, sol, k) return human.scale(sw, sol, k) end

-- What each hand should fell at 4 / 6 / 8 m: the reference's rows (docs/reference
-- PLAY.md, play-levels.json g.baseLine and g.fieldMiss), a newcomer on beginner's, the
-- recorded people on club's, a master on pro's; the recorded hand within about 4 points,
-- the other two as guides (docs/notes/throw.md "The person's meter").
local TARGETS = { [2] = { 45, 22, 10 }, [1] = { 72, 48, 27 }, [0.5] = { 88, 70, 45 } }
local NAMES = { [3] = "a child x3", [2] = "newcomer x2", [1] = "recorded x1", [0.5] = "master x0.5" }

if parts.hand then
	local p = human.part(model, hand, "baton")
	print(fmt("\nthe recorded hand (%s baton part): fell (in both bars and steady)", hand))
	local head = "  hand        |"
	for _, d in ipairs(ranges) do head = head .. fmt("    %2.0f m    |", d) end
	print(head)
	local hks = {}
	for _, k in ipairs(hands) do hks[#hks + 1] = { NAMES[k] or ("x" .. k), k } end
	for _, hk in ipairs(hks) do
		local line = fmt("  %-11s |", hk[1])
		for _, d in ipairs(ranges) do
			local sol = solveAt(d)
			local r, nr, yr = plan.rng(seed * 500 + d * 13), plan.rng(seed * 900 + d * 7), plan.rng(seed * 77 + d)
			local F, I = 0, 0
			for _ = 1, n do
				local sw = scaled(human.swing(sol, p, r, {}), sol, hk[2])
				local L = plan.launch(sol, sw, { nerves = nr }, {})
				if L.powerV == 0 and L.releaseV == 0 and L.steady then I = I + 1 end
				local yaw = yr.next() * math.pi / 2
				if L.legal or KID then
					local _, f = throwAt(d, yaw, L)
					if f then F = F + 1 end
				end
			end
			line = line .. fmt(" %3.0f%% (%2.0f) |", pct(F, n), pct(I, n))
		end
		local tg = not KID and TARGETS[hk[2]]
		if tg then line = line .. fmt("  target at 4 / 6 / 8 m: %d / %d / %d", tg[1], tg[2], tg[3]) end
		print(line)
	end
end

if parts.drill then
	-- the spot: the basket's corner (autothrow.tune.basketX, basketY from the baseline)
	local at = autothrow.tune
	local mx, my = at.basketX, at.basketY
	local taps = 1
	local function drillThrow(L, sol, ws)
		-- (1.8.0, world.tune.ground on) throw j on pitch j mod --pitches of the scene's shape
		local G = nil
		if world.tune.ground > 0 then
			import "core/ground"
			G = tw.ground.get(1000 + ws % PITCHES, SCENE, SURFACE)
		end
		local w = world.new { surface = SURFACE, groundSeed = ws, ground = G }
		local b = world.launchDrill(w, "d", sol.px, 0, L.swivel, L.loft, L.speed, L.noseDown, L.rollLand,
			L.spin, L.wobble, L.scatter)
		local dead = false
		for _ = 1, 10 * 240 do
			world.step(w)
			if b.deadAt then dead = true end
			if world.isAtRest(w) then break end
		end
		-- (1.8.0) stopped: it came to rest within a kubb's length (0.15 m) of where it first
		-- touched, whatever stopped it (the catch rule where it is on, the contact otherwise)
		local fc = w.firstContact
		local stop = fc and sqrt((b.x - fc.x) ^ 2 + (b.y - fc.y) ^ 2) <= 0.15
		return sqrt((b.x - mx) ^ 2 + (b.y - my) ^ 2), dead, world.outside(b.x, b.y), stop, b.x, b.y
	end
	local function row(name, make)
		local ds, near, kubb, dead, out, sc, rr, stops = {}, 0, 0, 0, 0, 0, 0, 0
		local sx, sy, sxx, syy = 0, 0, 0, 0
		local r, nr = plan.rng(seed * 4100 + 3), plan.rng(seed * 5200 + 9)
		for j = 1, n do
			local L, sol = make(r, nr)
			local dist, dd, o, st, bx, by = drillThrow(L, sol, seed * 100000 + j)
			ds[#ds + 1] = dist
			if dist <= 0.3 then near = near + 1 end
			if dist <= 0.15 then kubb = kubb + 1 end
			if dd then dead = dead + 1 end
			if st then stops = stops + 1 end
			if o then out = out + 1 end
			sc = sc + (L.scatter or 1)
			rr = rr + dist * dist
			sx, sy, sxx, syy = sx + bx, sy + by, sxx + bx * bx, syy + by * by
		end
		table.sort(ds)
		-- the group's spread: the rms distance of the rests from their own mean (cm)
		local spread = sqrt(math.max(0, (sxx + syy) / n - (sx / n) ^ 2 - (sy / n) ^ 2))
		print(fmt("  %-26s | %5.0f cm | %5.0f cm | %4.0f%%  | %4.0f%%  | %4.0f%% | %4.0f%% | %4.0f%% | %5.0f cm | %.2f", name,
			100 * ds[1 + #ds // 2], 100 * sqrt(rr / n), pct(kubb, n), pct(near, n), pct(dead, n), pct(stops, n),
			pct(out, n), 100 * spread, sc / n))
	end
	local function personSol()
		local st = plan.stance(mx, my, 0, 0, at.halfWidth, {})
		return plan.solve({ projectile = "kubb", px = st.x, py = 0, tx = mx, ty = my, release = plan.arcFor("drill"),
			meter = METER, surface = SURFACE, spin = taps }, {})
	end
	local p = human.part(model, hand, "drill")
	print(fmt("\na drilled kubb onto the basket's spot (%.2f, %.2f m), one tap of spin", mx, my))
	print("  thrower                    | median   | rms      | <0.15 m | <0.3 m | dead  | stop  | out   | spread   | scatter")
	for _, k in ipairs(hands) do
		row(fmt("person, recorded (%s) x%g", hand, k), function(r, nr)
			local sol = personSol()
			local sw = scaled(human.swing(sol, p, r, {}), sol, k)
			return plan.launch(sol, sw, { projectile = "kubb", tilt = 0, spin = taps, nerves = nr }, {}), sol
		end)
	end
	row("person, in the bars steady", function(r, nr)
		local sol = personSol()
		local lv = sol.level
		local shake = r.next() * STEADY * 0.999
		local sw = { back = sol.back + (2 * r.next() - 1) * lv.powerHalf * 0.999,
			releaseAngle = sol.release + (2 * r.next() - 1) * lv.releaseHalf * 0.999, flickFrac = 1,
			shake = shake, smoothness = 1 - shake, pull = r.next() < 0.5 and -1 or 1, how = "stopped" }
		return plan.launch(sol, sw, { projectile = "kubb", tilt = 0, spin = taps, nerves = nr }, {}), sol
	end)
	row("person, dead centre steady", function(r, nr)
		local sol = personSol()
		local shake = r.next() * STEADY * 0.999
		local sw = { back = sol.back, releaseAngle = sol.release, flickFrac = 1, shake = shake,
			smoothness = 1 - shake, pull = 1, how = "stopped" }
		return plan.launch(sol, sw, { projectile = "kubb", tilt = 0, spin = taps, nerves = nr }, {}), sol
	end)
	for _, lname in ipairs { "club", "pro" } do
		row("computer " .. lname, function(r, nr)
			local lv = autothrow.cpuLevel(lname)
			local st = plan.stance(mx, my, 0, 0, at.halfWidth, {})
			local sol = plan.solve({ projectile = "kubb", px = st.x, py = 0, tx = mx, ty = my,
				release = plan.arcFor("drill"), level = lv, surface = SURFACE, spin = taps }, {})
			local sw = autothrow.swing(sol, r, at.inkast[lname].hand, {})
			return plan.launch(sol, sw, { projectile = "kubb", tilt = 0, spin = taps, level = lv, nerves = nr }, {}), sol
		end)
	end
end

if parts.corners then
	-- the bars' corners and edges (1.3.0): a steady (shake 0), full-flick swing at each of
	-- the four corners of both bars and the four midpoints of their edges, 0.999 of each
	-- half width, at a lone kubb turned 0, 15, .. 90 degrees, every half metre from 3 to
	-- 10 m, on each meter named (--meters; the one --meter names by default). On a meter
	-- with no nerves (easy, standard, hard) each throw is exact: every one must fell. The
	-- Kid meter keeps its nerves, so its row is a draw (seeded)
	local F = 0.999
	local SW = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
	local NAME = { ["-1,-1"] = "short+early", ["-1,1"] = "short+late", ["1,-1"] = "long+early",
		["1,1"] = "long+late", ["-1,0"] = "short", ["1,0"] = "long", ["0,-1"] = "early", ["0,1"] = "late" }
	local rs = cornerRanges or {}
	if #rs == 0 then for k = 0, math.floor(7 / cornerStep + 0.5) do rs[#rs + 1] = 3 + k * cornerStep end end
	local yaws = {}
	for k = 0, math.floor(90 / cornerYaw + 0.5) do yaws[#yaws + 1] = k * cornerYaw end
	print("\ncorners and edges of both bars, steady, full flick: misses / throws (each miss: range, swing, yaw)")
	for _, mn in ipairs(cornerMeters or { meterName or plan.tune.meter }) do
		local m = plan.meter(mn)
		local miss, total, list = 0, 0, {}
		local nr = plan.rng(seed * 900 + 7)
		for _, d in ipairs(rs) do
			local sol = solveAt(d, m)
			local lv = sol.level
			for _, c in ipairs(SW) do
				local sw = { back = sol.back + c[1] * lv.powerHalf * F, releaseAngle = sol.release + c[2] * lv.releaseHalf * F,
					flickFrac = 1, shake = 0, smoothness = 1, pull = 1, how = "stopped" }
				for _, y in ipairs(yaws) do
					local L = plan.launch(sol, sw, { nerves = nr }, {})
					assert(L.powerV == 0 and L.releaseV == 0 and L.steady, "outside a bar")
					local _, f = throwAt(d, math.rad(y), L)
					total = total + 1
					if not f then
						miss = miss + 1
						list[#list + 1] = fmt("%.1f %s %d", d, NAME[c[1] .. "," .. c[2]], y)
					end
				end
			end
		end
		print(fmt("  %-8s %3d / %d missed", mn, miss, total))
		for k = 1, #list, 6 do print("    " .. table.concat(list, "; ", k, math.min(#list, k + 5))) end
	end
end
