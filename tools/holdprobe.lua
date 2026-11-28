-- The seated base (world.tune.seatHold, docs/notes/physics.md "The real pieces"): a lone
-- plumb kubb struck level in +y at height h by an impulse J (a velocity and a spin at its
-- centre, as tools/seatprobe.lua and tools/mjref's tip cases strike it), with the seat's
-- hold off and on. Per surface and height: the smallest J that tips it (bisection), and
-- for a firm blow (--firm times the hold-off threshold) whether it fell, which way (on:
-- forward, away from the blow; back: toward it) and how far its base slid (cm). A
-- measuring tool: it changes nothing in the engine.
--   lua5.4 tools/holdprobe.lua [--surfaces grass,sand,snow] [--heights 0.02,...] [--firm 1.5] [--set world.seatMu=...]
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(here .. "/../" .. name .. ".lua"))()
end
import "core/world"
local world, body = tw.world, tw.body
local fmt = string.format

local surfaces, heights, firm = { "grass", "sand", "snow" }, { 0.02, 0.04, 0.07, 0.10, 0.14 }, 1.5
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--surfaces" then surfaces = {}; for x in v:gmatch("[^,]+") do surfaces[#surfaces + 1] = x end
	elseif a == "--heights" then heights = {}; for x in v:gmatch("[^,]+") do heights[#heights + 1] = tonumber(x) end
	elseif a == "--firm" then firm = tonumber(v)
	elseif a == "--set" then
		local mod, key, val = v:match("^(%w+)%.([%w_]+)=(.+)$")
		local t = tw[mod].tune
		assert(t[key] ~= nil, v)
		t[key] = tonumber(val)
	else error("unknown option " .. a) end
	i = i + 2
end
world.tune.seatOn = 0

local function strike(surf, h, J)
	local w = world.new { surface = surf, stakes = false, groundSeed = 1, pieces = { { id = "k", kind = "kubb", x = 0, y = 4 } } }
	local b = w.byId.k
	local Ix = b.Ix
	local rz = h - b.z
	body.setVelocity(b, 0, J / b.m, 0, -rz * J / Ix, 0, 0)
	world.wake(b)
	local by0 = b.y
	for _ = 1, 4 * 240 do
		world.step(w)
		if not b.awake then break end
	end
	-- the base: the end that was down
	local baseY = b.y - b.hz * b.r23
	local way = b.toppled and ((b.y > by0) and "on" or "back") or "-"
	return b.toppled, way, 100 * ((b.toppled and (b.y - by0)) or (baseY - (by0 - b.hz * 0)))
end

local function threshold(surf, h)
	local lo, hi = 0.02, 3
	for _ = 1, 14 do
		local mid = (lo + hi) / 2
		if strike(surf, h, mid) then hi = mid else lo = mid end
	end
	return (lo + hi) / 2
end

print(fmt("holdprobe: a lone plumb kubb struck level at h; seatMu grass %.2f sand %.2f snow %.2f; a firm blow is %.2f x the threshold without the hold",
	world.surfaces.grass.seatMu, world.surfaces.sand.seatMu, world.surfaces.snow.seatMu, firm))
print("  surface  height | threshold J off / on | firm blow off: fell way moved(cm) | on: fell way moved(cm)")
for _, surf in ipairs(surfaces) do
	for _, h in ipairs(heights) do
		world.tune.seatHold = 0
		local t0 = threshold(surf, h)
		local f0, w0, m0 = strike(surf, h, firm * t0)
		world.tune.seatHold = 1
		local t1 = threshold(surf, h)
		local f1, w1, m1 = strike(surf, h, firm * t0)
		world.tune.seatHold = 0
		print(fmt("  %-7s %5.2f m | %.3f / %.3f          | %-4s %-4s %6.1f                  | %-4s %-4s %6.1f", surf, h, t0, t1,
			tostring(f0), w0, m0, tostring(f1), w1, m1))
	end
end
