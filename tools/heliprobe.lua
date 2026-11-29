-- The computer's batons at a lone target, thrown as a match throws them (2026-11-28;
-- docs/notes/computer-player.md "Rare helicopters"): autothrow.choose on a setup with
-- the one piece, then the world, n throws a cell, for each level and target:
--   king      the king shot from the baseline (the king at the centre, 4 m)
--   base      a base kubb from the baseline (8 m)
--   field2, field4, field5, field6   a field kubb that far from the baseline
-- Reported a cell:
--   heli      helicopters (launch.legal false: |tilt| over plan.tune.legalTiltDeg), of batons
--   tilt      the mean absolute tilt (degrees)
--   hit       the target toppled, of batons (an illegal throw counts as no hit: it is put back)
--   miss      of the batons thrown, the legal ones that left it standing: short (never
--             touched it and rests short of its line), wide (never touched it, crossed its
--             line more than 0.25 m across from it), long (never touched it, crossed its
--             line within 0.25 m of it in the air: over it), turf (the ground first, then
--             touched it, or crossed its line within 0.25 m on the ground, skipping past),
--             stood (touched it before the ground, it stood)
-- --set path=value (repeatable) sets a number in tw's tune tables by its path
-- (autothrow.tune.tiltApart=1 switches the hand's tilt apart on); --faithful applies
-- tune/faithful.lua and tune/faithfulplan.lua; --json prints the cells as JSON.
-- A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/heliprobe.lua [--n 1000] [--throws 300] [--seed 1]
--     [--levels kid,beginner,club,pro] [--targets king,base,field2,field4,field5,field6]
--     [--set autothrow.tune.tiltApart=1] [--faithful] [--json]
--   --n counts helicopters and tilt from choose alone (no physics); --throws of those are
--   thrown in the world for the hit and the misses.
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

local world, autothrow = tw.world, tw.autothrow
local fmt, abs, sin, cos = string.format, math.abs, math.sin, math.cos

local function list(s)
	local out = {}
	for v in s:gmatch("[^,]+") do out[#out + 1] = v end
	return out
end
local n, throws, seed = 1000, 300, 1
local levels = { "kid", "beginner", "club", "pro" }
local targets = { "king", "base", "field2", "field4", "field6" }
local sets, faithful, asJson = {}, false, false
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v); i = i + 1
	elseif a == "--throws" then throws = tonumber(v); i = i + 1
	elseif a == "--seed" then seed = tonumber(v); i = i + 1
	elseif a == "--levels" then levels = list(v); i = i + 1
	elseif a == "--targets" then targets = list(v); i = i + 1
	elseif a == "--set" then sets[#sets + 1] = v; i = i + 1
	elseif a == "--faithful" then faithful = true
	elseif a == "--json" then asJson = true
	else error("unknown argument " .. a) end
	i = i + 1
end
if faithful then
	import "tune/faithful"
	tw.tune.faithful.apply()
	import "tune/faithfulplan"
	tw.tune.faithfulplan.apply()
end
for _, s in ipairs(sets) do
	local path, val = s:match("^([%w_%.]+)=(.+)$")
	assert(path, "--set path=value, got " .. s)
	local keys = {}
	for k in path:gmatch("[^%.]+") do keys[#keys + 1] = k end
	local t = tw
	for k = 1, #keys - 1 do
		t = t[keys[k]]
		assert(type(t) == "table", "--set: no table at " .. table.concat(keys, ".", 1, k))
	end
	assert(type(t[keys[#keys]]) == "number", "--set: " .. path .. " is not a number")
	t[keys[#keys]] = assert(tonumber(val))
end

-- The setup and the world's pieces for a target name.
local function setupFor(name)
	local p
	local s = { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", surface = "grass" }
	if name == "king" then
		p = { id = "king", kind = "king", role = "king", x = 0, y = 4, toppled = false }
		s.kingShot = true
	elseif name == "base" then
		p = { id = "b1", kind = "kubb", role = "base", half = "B", x = 0, y = 8, toppled = false }
	else
		local d = assert(tonumber(name:match("^field([%d%.]+)$")), "target " .. name)
		p = { id = "f1", kind = "kubb", role = "field", half = "B", x = 0, y = d, toppled = false }
	end
	s.pieces, s.targets = { p }, { p.id }
	return s, p
end

local function throwOne(s, p, a)
	local w = world.new { surface = "grass", stakes = false,
		pieces = { { id = p.id, kind = p.kind, x = p.x, y = p.y } } }
	local b = autothrow.launch(w, s, a)
	local k = w.byId[p.id]
	local dx, dy = sin(a.swivel), cos(a.swivel)
	local o = {}
	local crossX
	for _ = 1, 10 * 240 do
		world.step(w)
		if not o.first and w.firstContact then o.first = w.firstContact.with == p.id and "target" or "turf" end
		if not crossX and b.y >= k.y then crossX = b.x - k.x; o.grounded = o.first == "turf" end
		if world.isAtRest(w) then break end
	end
	o.hit = k.toppled
	o.touched = k.touchT ~= nil
	o.crossX = crossX
	return o
end

local cells = {}
for _, lname in ipairs(levels) do
	for _, tname in ipairs(targets) do
		local s, p = setupFor(tname)
		local C = { level = lname, target = tname, n = 0, heli = 0, tilt = 0, thrown = 0, hit = 0, legal = 0,
			short = 0, long = 0, wide = 0, turf = 0, stood = 0 }
		for j = 1, n do
			local a = autothrow.choose(s, autothrow.rng(seed * 100000 + j), 1, lname)
			C.n = C.n + 1
			C.tilt = C.tilt + abs(a.tilt)
			if a.legal == false then C.heli = C.heli + 1 end
			if j <= throws then
				C.thrown = C.thrown + 1
				if a.legal ~= false then
					C.legal = C.legal + 1
					local o = throwOne(s, p, a)
					if o.hit then C.hit = C.hit + 1
					elseif o.touched then
						if o.first == "turf" then C.turf = C.turf + 1 else C.stood = C.stood + 1 end
					elseif not o.crossX then C.short = C.short + 1
					elseif abs(o.crossX) > 0.25 then C.wide = C.wide + 1
					elseif o.grounded then C.turf = C.turf + 1
					else C.long = C.long + 1 end
				end
			end
		end
		C.tilt = C.tilt / C.n
		cells[#cells + 1] = C
	end
end

local function pc(a, b) return b > 0 and 100 * a / b or 0 end
if asJson then
	local parts = {}
	for _, C in ipairs(cells) do
		parts[#parts + 1] = fmt('{"level":"%s","target":"%s","heli":%.2f,"tilt":%.2f,"hit":%.1f,"short":%.1f,'
			.. '"long":%.1f,"wide":%.1f,"turf":%.1f,"stood":%.1f,"n":%d,"thrown":%d}', C.level, C.target,
			pc(C.heli, C.n), C.tilt, pc(C.hit, C.thrown), pc(C.short, C.thrown), pc(C.long, C.thrown),
			pc(C.wide, C.thrown), pc(C.turf, C.thrown), pc(C.stood, C.thrown), C.n, C.thrown)
	end
	print("[" .. table.concat(parts, ",\n") .. "]")
	return
end
print(fmt("heliprobe: %d batons a cell for the tilt, %d thrown, seed %d, grass, %s pieces%s", n, throws, seed,
	faithful and "the faithful" or "the core's default", #sets > 0 and (", set " .. table.concat(sets, " ")) or ""))
print(" level     target |  heli  tilt |  hit | of batons: short  long  wide  turf stood")
for _, C in ipairs(cells) do
	print(fmt(" %-9s %-6s | %5.1f%% %5.1f | %3.0f%% |          %4.0f%% %4.0f%% %4.0f%% %4.0f%% %4.0f%%", C.level,
		C.target, pc(C.heli, C.n), C.tilt, pc(C.hit, C.thrown), pc(C.short, C.thrown), pc(C.long, C.thrown),
		pc(C.wide, C.thrown), pc(C.turf, C.thrown), pc(C.stood, C.thrown)))
end
