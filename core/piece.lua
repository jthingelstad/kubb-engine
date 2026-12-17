-- SI units. I.B, U.S. Championship Rules v4.0. Dimensions are specified;
-- the King uses the largest allowed envelope. Weights are recommendations.
-- Radius estimates are independent of the dimensions and of the legacy cuts.
import "core/tw"
local abs, sqrt = math.abs, math.sqrt
local piece = {}

local function block(w, h, mass, low, high)
	return { shape = 1, hx = w / 2, hy = w / 2, hz = h / 2, mass = mass,
		minMass = low, maxMass = high, sideRadius = 0.006, endRadius = 0.0015 }
end
local function rod(length, diameter, rim, mass)
	local r = diameter / 2
	return { shape = 2, length = length, hl = length / 2 - r, r = r, rim = rim, mass = mass }
end
local k = block(0.070, 0.150, 0.400, 0.300, 0.500)
local king = block(0.090, 0.300, 1.200, 0.800, 1.300)
king.crownCut = 0.073
local baton = rod(0.300, 0.044, 0.007, 0.250)
baton.minMass, baton.maxMass = 0.200, 0.300
local stake = rod(0.150, 0.019, 0.002, 1) -- exposed portion only, fixed
stake.static = true
piece.kinds = { kubb = k, king = king, baton = baton, stake = stake }
-- Existing session settings. These numbers preserve the control and are not
-- attributed to the rulebook or to a scale. The King uses box volume.
local function volume(b) return (2*b.hx) * (2*b.hy) * (2*b.hz) end
piece.legacy = { cut = 0.007, hitRadius = 0.010, weights = {
	kubb = 0.46, king = 0.46 * volume(king) / volume(k), baton = 0.32,
} }

-- Signed distance to a cylinder with a rounded lip, and its outward
-- normal. Work along and across the axis in world space so axial roll
-- cannot affect contact. The flat face includes the whole inner disk.
function piece.rodDistance(b, x, y, z)
	local ux, uy, uz = b.r13, b.r23, b.r33
	x, y, z = x-b.x, y-b.y, z-b.z
	local h = x*ux + y*uy + z*uz
	local px, py, pz = x-h*ux, y-h*uy, z-h*uz
	local r = sqrt(px*px + py*py + pz*pz)
	local side, endGap = r-b.rc, abs(h)-b.ec
	local sign = h < 0 and -1 or 1
	if side > 0 and endGap > 0 then
		local d = sqrt(side*side + endGap*endGap)
		local a, c = side/(d*r), sign*endGap/d
		return d-b.rim, a*px+c*ux, a*py+c*uy, a*pz+c*uz
	end
	if endGap >= side then return endGap-b.rim, sign*ux, sign*uy, sign*uz end
	if r < 1e-12 then
		-- On the shaft axis any perpendicular is a nearest exit.
		if abs(ux) < 0.9 then
			local d = sqrt(uy*uy+uz*uz)
			return side-b.rim, 0, uz/d, -uy/d
		end
		local d = sqrt(ux*ux+uy*uy)
		return side-b.rim, uy/d, -ux/d, 0
	end
	return side-b.rim, px/r, py/r, pz/r
end

-- A box with independent rounding along the shaft (R) and at the ends (e).
-- Sum of a box with half sides (hx-R, hy-R, hz-e), an xy disk of radius
-- R-e and a ball of radius e. The disk is why the end is still broad.
-- All directions in this module are local. No allocations during a step.
function piece.extent(b, x, y, z)
	local r, e = b.sideRadius or 0, b.endRadius or 0
	return (b.hx - r) * abs(x) + (b.hy - r) * abs(y) + (b.hz - e) * abs(z)
		+ (r - e) * sqrt(x*x + y*y) + e * sqrt(x*x + y*y + z*z)
end

-- Support point of a rounded block along a unit direction. On a tie the
-- support is an edge or a face. Its boundary is handled by the rim.
function piece.corner(b,x,y,z)
	if abs(x)<1e-12 or abs(y)<1e-12 or abs(z)<1e-12 then return nil end
	local r,e = b.sideRadius,b.endRadius
	local d = e + (r-e)/sqrt(x*x+y*y)
	return (x<0 and r-b.hx or b.hx-r) + x*d,
		(y<0 and r-b.hy or b.hy-r) + y*d,
		(z<0 and e-b.hz or b.hz-e) + z*e
end

-- Signed gap to the surface and its outward unit normal. On the medial
-- axis choose x, then y, then z. The nearest point is p - gap * normal.
local function distance(x, y, z, hx, hy, hz, dr, e)
	local u, v, w = abs(x) - hx, abs(y) - hy, abs(z) - hz
	local a, c, d = 0, 0, 0
	if u > 0 and v > 0 then
		d = sqrt(u*u + v*v)
		a, c = u/d, v/d
	elseif u >= v then
		d, a = u, 1
	else
		d, c = v, 1
	end
	d = d - dr
	if x < 0 then a = -a end
	if y < 0 then c = -c end
	local s = z < 0 and -1 or 1
	if d > 0 and w > 0 then
		local l = sqrt(d*d + w*w)
		return l - e, a*d/l, c*d/l, s*w/l
	end
	if w > d then return w - e, 0, 0, s end
	return d - e, a, c, 0
end

function piece.distance(b, x, y, z)
	local r, e = b.sideRadius or 0, b.endRadius or 0
	return distance(x, y, z, b.hx-r, b.hy-r, b.hz-e, r-e, e)
end

-- Minimum along p + t*u, t in [lo,hi]. Return t, distance and normal
-- together so contact generation needs no second surface query. Hold the
-- inset dimensions fixed through the search. A convex distance
-- field has monotone directional derivative. For a baton the interval is
-- at most 300 mm, so 17 halvings localise a change in slope within 3 µm.
function piece.nearest(b, x, y, z, ux, uy, uz, lo, hi)
	local r, e = b.sideRadius or 0, b.endRadius or 0
	local hx, hy, hz, dr = b.hx-r, b.hy-r, b.hz-e, r-e
	local d, a, c, f = distance(x+lo*ux, y+lo*uy, z+lo*uz, hx, hy, hz, dr, e)
	if a*ux + c*uy + f*uz >= 0 then return lo,d,a,c,f end
	d, a, c, f = distance(x+hi*ux, y+hi*uy, z+hi*uz, hx, hy, hz, dr, e)
	if a*ux + c*uy + f*uz <= 0 then return hi,d,a,c,f end
	for _ = 1, 17 do
		local t = (lo + hi) / 2
		d, a, c, f = distance(x+t*ux, y+t*uy, z+t*uz, hx, hy, hz, dr, e)
		local slope = a*ux + c*uy + f*uz
		if slope == 0 then return t,d,a,c,f end
		if slope < 0 then lo = t else hi = t end
	end
	local t = (lo + hi) / 2
	return t, distance(x+t*ux, y+t*uy, z+t*uz, hx, hy, hz, dr, e)
end

-- Boundary of the rounded rectangle at a given distance from the end.
-- Start at the first quadrant, then go counterclockwise. Preserve exact
-- flat face tangencies, including under the single-precision core.
piece.segments = 6
function piece.ring(b, inset)
	local r, n = b.sideRadius, piece.segments
	local points = {}
	for q = 0, 3 do
		local x = (q == 0 or q == 3) and (b.hx-r) or -(b.hx-r)
		local y = q < 2 and (b.hy-r) or -(b.hy-r)
		for i = 0, n do
			local t = i * math.pi / (2*n)
			local a, c = i == n and 0 or math.cos(t), i == n and 1 or math.sin(t)
			for _ = 1, q do a, c = -c, a end
			points[#points+1] = { x + (r-inset)*a, y + (r-inset)*c, a, c }
		end
	end
	return points
end

tw.piece = piece
