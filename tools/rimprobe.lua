-- How well the narrow phase meets a baton's real end (body.tune.batonEnd): random poses of
-- a rim baton's end near a kubb (its faces, edges and corners) and near the ground, the
-- deepest gap core/collide reports for the end against the true one (the rim's circle
-- sampled every tenth of a degree, each sample a ball of the rim's radius, against the box
-- as the baton meets it: rounded by collide.tune.batonRound). The error is how much
-- shallower the reported gap is (a positive error: the end can sink that far unseen).
-- A measuring tool: it changes nothing in the engine.
--   lua5.4 tools/rimprobe.lua [--n 4000] [--points 4,8] [--seed 3]
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(here .. "/../" .. name .. ".lua"))()
end
import "core/world"
local world, body, collide, quat = tw.world, tw.body, tw.collide, tw.quat
local C = collide.C
local fmt, sqrt, abs, pi = string.format, math.sqrt, math.abs, math.pi

local n, seed, points = 4000, 3, { 4, 8 }
local i = 1
while i <= #arg do
	if arg[i] == "--n" then n = tonumber(arg[i + 1]); i = i + 1
	elseif arg[i] == "--seed" then seed = tonumber(arg[i + 1]); i = i + 1
	elseif arg[i] == "--points" then points = {}; for v in arg[i + 1]:gmatch("[^,]+") do points[#points + 1] = tonumber(v) end; i = i + 1
	else error("unknown argument " .. arg[i]) end
	i = i + 1
end

local state = seed
local function rnd() state = (state * 1103515245 + 12345) % 2147483648; return state / 2147483648 end

-- the true gap of the end at -u: the circle sampled, each sample's ball against the rounded box
local function trueGap(b, k)
	local br = collide.tune.batonRound
	local ux, uy, uz = b.r13, b.r23, b.r33
	local cx, cy, cz = b.x - b.ec * ux, b.y - b.ec * uy, b.z - b.ec * uz
	local dx, dy, dz, ex, ey, ez = collide.rimDirs(b, ux, uy, uz, 0, 0, 1)
	local best = math.huge
	local sh = { x = k.x, y = k.y, z = k.z, hx = k.hx - br, hy = k.hy - br, hz = k.hz - br,
		r11 = k.r11, r12 = k.r12, r13 = k.r13, r21 = k.r21, r22 = k.r22, r23 = k.r23, r31 = k.r31, r32 = k.r32, r33 = k.r33 }
	for s = 0, 3599 do
		local t = s * pi / 1800
		local c, sn = math.cos(t), math.sin(t)
		local px, py, pz = cx + b.rc * (c * dx + sn * ex), cy + b.rc * (c * dy + sn * ey), cz + b.rc * (c * dz + sn * ez)
		local d = collide.pointBox(sh, px, py, pz) - br - b.rim
		if d < best then best = d end
		if k.groundToo then
			local g = pz - b.rim
			if g < best then best = g end
		end
	end
	return best
end

print(fmt("rimprobe: %d poses of a rim baton's end near a kubb, rim %.1f mm, batonRound %.1f mm", n,
	1000 * body.tune.batonRim, 1000 * collide.tune.batonRound))
print(" points | where        | poses | error mean | p95    | worst  (mm; a positive error is depth not seen)")
for _, np in ipairs(points) do
	body.tune.batonEnd, body.tune.rimPoints, body.tune.rimExact = 1, np % 100, np >= 100 and 1 or 0
	state = seed
	local by = {}
	for _ = 1, n do
		local w = world.new { surface = "grid", stakes = false, pieces = {} }
		local k = world.addBody(w, "kubb", "k")
		body.setPose(k, 0, 0, 0.075)
		local b = world.addBody(w, "baton", "b")
		-- the end's centre near the kubb's top: on the face, over an edge or a corner
		local where = rnd()
		local ox = (where < 0.34) and (rnd() - 0.5) * 0.03 or (0.035 + (rnd() - 0.5) * 0.02)
		local oy = (where < 0.67) and (rnd() - 0.5) * 0.03 or (0.035 + (rnd() - 0.5) * 0.02)
		local tip = rnd() * 60
		local az = rnd() * 2 * pi
		local q1 = { quat.fromAxisAngle(math.cos(az), math.sin(az), 0, math.rad(tip)) }
		local spin = { quat.fromAxisAngle(0, 0, 1, rnd() * 2 * pi) }
		local qw, qx, qy, qz = quat.mul(q1[1], q1[2], q1[3], q1[4], spin[1], spin[2], spin[3], spin[4])
		body.setPose(b, 0, 0, 0, qw, qx, qy, qz)
		-- put the end's lowest rim point at about the top face
		local ux, uy, uz = b.r13, b.r23, b.r33
		local drop = b.ec * uz + b.rc * sqrt(math.max(0, 1 - uz * uz)) + b.rim
		body.setPose(b, ox + b.ec * ux, oy + b.ec * uy, 0.15 + drop - 0.002 + (rnd() - 0.5) * 0.004, qw, qx, qy, qz)
		local t = trueGap(b, k)
		C.n = 0
		collide.capsuleBox(b, k, 0.02)
		local rep = math.huge
		for j = 1, C.n do if C.sep[j] < rep then rep = C.sep[j] end end
		if rep == math.huge then rep = 0.02 end
		local tag = (where < 0.34) and "face" or ((where < 0.67) and "edge" or "corner")
		if t < 0.005 then
			local e = rep - t
			by[tag] = by[tag] or {}
			local L = by[tag]
			L[#L + 1] = e
		end
	end
	for _, tag in ipairs { "face", "edge", "corner" } do
		local L = by[tag] or {}
		table.sort(L)
		local s = 0
		for _, e in ipairs(L) do s = s + e end
		print(fmt(" %6d | %-12s | %5d | %10.3f | %6.3f | %6.3f", np, tag, #L, #L > 0 and 1000 * s / #L or 0,
			#L > 0 and 1000 * L[math.max(1, math.floor(0.95 * #L))] or 0, #L > 0 and 1000 * L[#L] or 0))
	end
end
