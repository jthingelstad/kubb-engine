-- The pieces as things to draw: each kubb, the king and a baton is one block of wood, its
-- paint a picture on that one surface (Jamie, 2026-12-04: "the king is one piece of wood
-- and it might be painted"; "assume there are other real 3D users in the future so the
-- models themselves should be in the engine"). Every client draws from this: a 3D client
-- builds its mesh from `pieces.mesh` and paints its texture from `pieces.paint`; a client
-- that paints flat shapes reads the same regions (docs/notes/pieces.md).
--
-- Nothing here plays: the physics is core/body's (one box, one capsule) and this module
-- changes no body, tune or draw. Pure Lua like the rest of the core; tables are made on
-- each call, never on a physics step.
--
--   pieces.shape(kind)        -> { kind, width, height, chamfer, ease }        a kubb or the king
--                                { kind, length, radius, rim }                 a baton
--   pieces.mesh(kind)         -> { positions, normals, uvs, indices, parts }   flat arrays
--   pieces.paint(kind, set, team) -> { side = {...}, top = {...}, foot = {...} }
--   pieces.sets[id]           -> a kubb set's paint (bands, detail, crown, emblem)
--   pieces.king, pieces.team  -> the king's marks, a team's foot ring
--
-- Frames. A model stands on its foot, centred on the origin, y up (its long axis), x and z
-- across: the engine's body frame with its long axis (local z) as y. Every length is in
-- metres. A mesh's triangles wind counter-clockwise seen from outside.
--
-- The picture's coordinates. Each of a block's four sides is painted alike, as the web
-- paints them: (s, v), s across the side from its left edge (0) to its right (1) as a
-- person facing it sees it, v up it from the foot (0) to the top (1). A side's s runs to
-- the middle of the chamfer at each long edge, so the four sides together are the whole
-- surface round. An end's picture is (s, v) across it: s along x, v along z, 0 to 1. A
-- baton's is s round it and v along it.
import "core/tw"
import "core/body"

local body = tw.body
local sqrt, sin, cos, pi, min, max = math.sqrt, math.sin, math.cos, math.pi, math.min, math.max

local pieces = {}

-- How much an end's edges are eased (m each way), as a sanded block's are. Drawn only:
-- the engine's box keeps square ends.
pieces.ease = 0.0015

-- The painted kubb sets (the web's src/render/palette.js SETS, the reference, at web
-- 1.41.2): only a kubb's head and the king's crown are painted, the bodies bare wood.
-- bands: { from, to, paint } as fractions of the length from the foot, the first the
-- head; detail: drawn on the head band of each side; crown: the king's head paint;
-- emblem: its mark on the head. Classic is plain wood.
pieces.sets = {
	classic = false,
	nasa = {
		name = "NASA",
		bands = {
			{ from = 0.74, to = 1, paint = "#ede9d8" },
			{ from = 0.87, to = 0.97, paint = "#29425b" },
			{ from = 0.66, to = 0.72, paint = "#cc5237" },
		},
		detail = "stars", detailPaint = "#ffffff",
		crown = "#29425b", emblem = "star", emblemPaint = "#efe4c7",
	},
	usa = {
		name = "USA",
		bands = {
			{ from = 0.8, to = 1, paint = "#1f3a7a" },
			{ from = 0.71, to = 0.75, paint = "#c8102e" },
			{ from = 0.62, to = 0.66, paint = "#c8102e" },
		},
		detail = "stars", detailPaint = "#ffffff",
		crown = "#1f3a7a", emblem = "star", emblemPaint = "#ffffff",
	},
	sweden = {
		name = "Sweden",
		bands = {
			{ from = 0.9, to = 1, paint = "#006aa7" },
			{ from = 0.76, to = 0.86, paint = "#006aa7" },
			{ from = 0.86, to = 0.9, paint = "#fecc02" },
		},
		detail = "cross", detailPaint = "#fecc02",
		crown = "#006aa7", emblem = "cross", emblemPaint = "#fecc02",
	},
	minnesota = {
		name = "Minnesota",
		bands = { { from = 0.76, to = 1, paint = "#0b2a55" } },
		detail = "wave", detailPaint = "#7ec8e3",
		crown = "#0b2a55", emblem = "northstar", emblemPaint = "#ffffff",
	},
	wisconsin = {
		name = "Wisconsin",
		bands = {
			{ from = 0.78, to = 1, paint = "#f7c33b" },
			{ from = 0.73, to = 0.78, paint = "#c5050c" },
		},
		detail = "cheese", detailPaint = "#d9961a",
		crown = "#f7c33b", emblem = "cheese", emblemPaint = "#d9961a",
	},
}

-- The wood (the web's WOOD: its lit side and its grain), and the stakes'.
pieces.wood = { body = "#ecd2a0", grain = "#c79d63", stake = "#c9a06a" }

-- The king (the web's world.js tune and KING_MARK), fractions of its height from the foot:
-- a crown of points (two V notches in the top of each side, `crown` deep), an ink collar,
-- and lower down a ring and a diamond. Painted on the one block: the notches are paint,
-- the king's top flat as the engine's box is.
pieces.king = {
	crown = 0.11, collar = 0.66, collarTop = 0.73, ring = 0.6, ringWidth = 0.006,
	diamond = 0.47, diamondH = 0.07, mark = "#2a2118",
}

-- A team's mark: a painted ring round the foot of its kubbs (the web's teamFrom, teamTo
-- and TEAM fills).
pieces.team = { from = 0.05, to = 0.13, A = "#f2b705", B = "#8e44ad" }

local function kindOf(kind)
	local k = body.kinds[kind]
	if not k or (kind ~= "kubb" and kind ~= "king" and kind ~= "baton") then
		error("pieces: no piece " .. tostring(kind), 0)
	end
	return k
end

function pieces.shape(kind)
	local k, t = kindOf(kind), body.tune
	if kind == "baton" then
		return { kind = kind, length = k.length, radius = k.r, rim = t.batonRim }
	end
	return { kind = kind, width = 2 * k.hx, height = 2 * k.hz, chamfer = t.bevelSize, ease = pieces.ease }
end

-- ---------- meshes ----------

local PART = { side = 0, top = 1, foot = 2 }

local function newMesh()
	return { positions = {}, normals = {}, uvs = {}, indices = {}, parts = {}, n = 0 }
end

local function cross(ax, ay, az, bx, by, bz)
	return ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
end

local function unit(x, y, z)
	local l = sqrt(x * x + y * y + z * z)
	return x / l, y / l, z / l
end

-- A flat convex polygon (corners { x, y, z }, uv { s, v }), wound to face `out`.
local function face(m, corners, uv, ox, oy, oz, part)
	local a, b, c = corners[1], corners[2], corners[3]
	local nx, ny, nz = cross(b[1] - a[1], b[2] - a[2], b[3] - a[3], c[1] - a[1], c[2] - a[2], c[3] - a[3])
	local flip = nx * ox + ny * oy + nz * oz < 0
	nx, ny, nz = unit(ox, oy, oz)
	local base, count = m.n, #corners
	for i = 1, count do
		local j = flip and (count + 1 - i) or i
		local p, t = corners[j], uv[j]
		local P, N, U = m.positions, m.normals, m.uvs
		P[#P + 1], P[#P + 2], P[#P + 3] = p[1], p[2], p[3]
		N[#N + 1], N[#N + 2], N[#N + 3] = nx, ny, nz
		U[#U + 1], U[#U + 2] = t[1], t[2]
	end
	m.n = base + count
	if count <= 4 then
		for i = 1, count - 2 do
			local I = m.indices
			I[#I + 1], I[#I + 2], I[#I + 3] = base, base + i, base + i + 1
			m.parts[#m.parts + 1] = PART[part]
		end
		return
	end
	-- a polygon with corners in a line (an end's chamfer and its middle): a fan round its
	-- centre, so no triangle is a sliver
	local cx, cy, cz, cs, cv = 0, 0, 0, 0, 0
	for i = 1, count do
		local p, t = corners[i], uv[i]
		cx, cy, cz, cs, cv = cx + p[1], cy + p[2], cz + p[3], cs + t[1], cv + t[2]
	end
	local P, N, U = m.positions, m.normals, m.uvs
	P[#P + 1], P[#P + 2], P[#P + 3] = cx / count, cy / count, cz / count
	N[#N + 1], N[#N + 2], N[#N + 3] = nx, ny, nz
	U[#U + 1], U[#U + 2] = cs / count, cv / count
	local centre = m.n
	m.n = m.n + 1
	for i = 0, count - 1 do
		local I = m.indices
		I[#I + 1], I[#I + 2], I[#I + 3] = centre, base + i, base + (i + 1) % count
		m.parts[#m.parts + 1] = PART[part]
	end
end

-- A side's corners as (x, z), its outward direction and its s at each corner: side i
-- faces +x, +z, -x, -z in turn; seen from outside, its left edge is the corner before it
-- going round clockwise from above. Each side runs from the middle of one chamfer to the
-- middle of the next.
local SIDES = {
	{ nx = 1, nz = 0 }, { nx = 0, nz = 1 }, { nx = -1, nz = 0 }, { nx = 0, nz = -1 },
}

local function block(kind)
	local sh = pieces.shape(kind)
	local w, h = sh.width, sh.height
	local a = w / 2
	local e = min(pieces.ease, h / 4)
	local c = max(min(sh.chamfer, a / 2), 0.0005)
	local ci = max(c - e * (2 - sqrt(2)), 0.0002)   -- the chamfer of the end's face, moved in by e
	local m = newMesh()
	local y0, y1 = -h / 2, h / 2
	local v0, v1 = e / h, 1 - e / h
	for i = 1, 4 do
		local S = SIDES[i]
		local nx, nz = S.nx, S.nz
		-- the side's right as a person facing it from outside sees it: (-n) x up
		local rx, rz = nz, -nx
		local function sOf(along) return along / w + 0.5 end
		local function quad(l, r, inl, inr, sL, sR, ox, oz)
			-- l, r: the outer edge's (x, z) at its left and right; inl, inr: the end face's
			face(m, { { l[1], y0 + e, l[2] }, { r[1], y0 + e, r[2] }, { r[1], y1 - e, r[2] }, { l[1], y1 - e, l[2] } },
				{ { sL, v0 }, { sR, v0 }, { sR, v1 }, { sL, v1 } }, ox, 0, oz, "side")
			local ux, uy, uz = unit(ox, 1, oz)
			face(m, { { l[1], y1 - e, l[2] }, { r[1], y1 - e, r[2] }, { inr[1], y1, inr[2] }, { inl[1], y1, inl[2] } },
				{ { sL, v1 }, { sR, v1 }, { sR, 1 }, { sL, 1 } }, ux, uy, uz, "side")
			ux, uy, uz = unit(ox, -1, oz)
			face(m, { { l[1], y0 + e, l[2] }, { r[1], y0 + e, r[2] }, { inr[1], y0, inr[2] }, { inl[1], y0, inl[2] } },
				{ { sL, v0 }, { sR, v0 }, { sR, 0 }, { sL, 0 } }, ux, uy, uz, "side")
		end
		local function xz(half, along) return { nx * half + rx * along, nz * half + rz * along } end
		-- the face: across from -(a - c) to a - c
		quad(xz(a, -(a - c)), xz(a, a - c), xz(a - e, -(a - e - ci)), xz(a - e, a - e - ci),
			sOf(-(a - c)), sOf(a - c), nx, nz)
		-- the half chamfer at each edge: from the face's end to the chamfer's middle
		local mid = a - c / 2
		local im = (a - e) - ci / 2
		local s2 = sqrt(0.5)
		quad(xz(mid, -mid), xz(a, -(a - c)), xz(im, -im), xz(a - e, -(a - e - ci)),
			0, sOf(-(a - c)), (nx - rx) * s2, (nz - rz) * s2)
		quad(xz(a, a - c), xz(mid, mid), xz(a - e, a - e - ci), xz(im, im),
			sOf(a - c), 1, (nx + rx) * s2, (nz + rz) * s2)
	end
	-- the two ends: the octagon moved in by e, with each chamfer's middle (where the sides'
	-- eased edges meet) as a corner too, so no edge meets another's middle
	local ai = a - e
	local oct = { { ai, -ai + ci }, { ai, ai - ci }, { ai - ci, ai }, { -ai + ci, ai },
		{ -ai, ai - ci }, { -ai, -ai + ci }, { -ai + ci, -ai }, { ai - ci, -ai } }
	local o = {}
	for i, p in ipairs(oct) do
		o[#o + 1] = p
		if i % 2 == 0 then
			local q = oct[i % 8 + 1]
			o[#o + 1] = { (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 }
		end
	end
	local top, foot, uv = {}, {}, {}
	for i, p in ipairs(o) do
		top[i] = { p[1], y1, p[2] }
		foot[i] = { p[1], y0, p[2] }
		uv[i] = { p[1] / w + 0.5, p[2] / w + 0.5 }
	end
	face(m, top, uv, 0, 1, 0, "top")
	face(m, foot, uv, 0, -1, 0, "foot")
	m.n = nil
	return m
end

-- A baton along y: a solid cylinder, each end a flat face whose rim is rounded by `rim`,
-- smooth round its side and rims. `segments` round it, `steps` along each rim.
local function baton(segments, steps)
	local sh = pieces.shape("baton")
	local L, r = sh.length, sh.radius
	local rho = max(min(sh.rim, r * 0.9), 0.0005)
	local profile = {}
	for k = 0, steps do
		local t = k / steps * pi / 2   -- 0: the end face, pi/2: the side
		profile[#profile + 1] = { r - rho + rho * sin(t), -L / 2 + rho - rho * cos(t), sin(t), -cos(t) }
	end
	for k = 0, steps do
		local t = k / steps * pi / 2   -- 0: the side, pi/2: the end face
		profile[#profile + 1] = { r - rho + rho * cos(t), L / 2 - rho + rho * sin(t), cos(t), sin(t) }
	end
	local m = newMesh()
	local ring = segments + 1
	local P, N, U, I = m.positions, m.normals, m.uvs, m.indices
	for _, row in ipairs(profile) do
		for s = 0, segments do
			local ang = s / segments * 2 * pi
			local cs, sn = cos(ang), sin(ang)
			P[#P + 1], P[#P + 2], P[#P + 3] = row[1] * cs, row[2], row[1] * sn
			local nx, ny, nz = unit(row[3] * cs, row[4], row[3] * sn)
			N[#N + 1], N[#N + 2], N[#N + 3] = nx, ny, nz
			U[#U + 1], U[#U + 2] = s / segments, row[2] / L + 0.5
		end
	end
	m.n = #profile * ring
	for k = 0, #profile - 2 do
		for s = 0, segments - 1 do
			local a = k * ring + s
			local b, c = a + 1, a + ring
			local d = c + 1
			I[#I + 1], I[#I + 2], I[#I + 3] = a, c, b
			I[#I + 1], I[#I + 2], I[#I + 3] = b, c, d
			m.parts[#m.parts + 1], m.parts[#m.parts + 2] = 0, 0
		end
	end
	for _, e in ipairs { { -L / 2, -1, 0 }, { L / 2, 1, 1 } } do
		local corners, uv = {}, {}
		for s = 0, segments - 1 do
			local ang = s / segments * 2 * pi
			corners[#corners + 1] = { (r - rho) * cos(ang), e[1], (r - rho) * sin(ang) }
			uv[#uv + 1] = { s / segments, e[3] }
		end
		face(m, corners, uv, 0, e[2], 0, "side")
	end
	m.n = nil
	return m
end

-- The mesh of a kubb, the king or a baton, as flat arrays: positions and normals x, y, z
-- per vertex, uvs s, v per vertex, indices three per triangle (0-based), parts one per
-- triangle (0 the sides, 1 the top, 2 the foot; a baton is all sides).
function pieces.mesh(kind, segments, steps)
	kindOf(kind)
	if kind == "baton" then return baton(segments or 32, steps or 4) end
	return block(kind)
end

-- ---------- paint ----------

-- A region: { paint = "#rrggbb", rect = { s0, v0, s1, v1 } } or { paint, poly = { s, v,
-- s, v, ... } } (convex or not, one closed outline), painted in order over `base`.

local function rect(list, paint, s0, v0, s1, v1)
	list[#list + 1] = { paint = paint, rect = { s0, v0, s1, v1 } }
end

local function poly(list, paint, pts)
	list[#list + 1] = { paint = paint, poly = pts }
end

-- A star of `points` (inner radius `inner` of the outer) at (s, v), radius `r` m, on a
-- face `w` wide and `h` tall, so it keeps its shape.
local function star(list, paint, s, v, r, w, h, points, inner)
	points, inner = points or 5, inner or 0.45
	local pts = {}
	for i = 0, 2 * points - 1 do
		local a = pi / 2 + i * pi / points
		local rr = (i % 2 == 1) and r * inner or r
		pts[#pts + 1] = s + rr * cos(a) / w
		pts[#pts + 1] = v + rr * sin(a) / h
	end
	poly(list, paint, pts)
end

local function ellipse(list, paint, s, v, rx, ry, w, h)
	local pts = {}
	for i = 0, 15 do
		local a = i / 16 * 2 * pi
		pts[#pts + 1] = s + rx * cos(a) / w
		pts[#pts + 1] = v + ry * sin(a) / h
	end
	poly(list, paint, pts)
end

-- A line through points (s, v), `width` m thick, as quads between them.
local function line(list, paint, pts, width, w, h)
	for i = 1, #pts - 3, 2 do
		local s0, v0, s1, v1 = pts[i], pts[i + 1], pts[i + 2], pts[i + 3]
		local dx, dy = (s1 - s0) * w, (v1 - v0) * h
		local l = sqrt(dx * dx + dy * dy)
		local px, py = -dy / l * width / 2, dx / l * width / 2
		poly(list, paint, {
			s0 + px / w, v0 + py / h, s1 + px / w, v1 + py / h,
			s1 - px / w, v1 - py / h, s0 - px / w, v0 - py / h,
		})
	end
end

-- A set's detail on a side's head band (the web's setDetail).
local function detail(list, set, w, h)
	local band = set.bands[1]
	local um = (band.from + band.to) / 2
	local hgt = (band.to - band.from) * h
	local p = set.detailPaint
	if set.detail == "stars" then
		for i = 1, 3 do star(list, p, i / 4, um, hgt * 0.32, w, h) end
	elseif set.detail == "cross" then
		rect(list, p, 0.3, set.bands[2].from, 0.4, 1)
	elseif set.detail == "wave" then
		local pts = {}
		for i = 0, 12 do
			pts[#pts + 1] = 0.08 + i / 12 * 0.84
			pts[#pts + 1] = um + sin(i * 1.3) * (band.to - band.from) * 0.18
		end
		line(list, p, pts, hgt * 0.12, w, h)
	elseif set.detail == "cheese" then
		for _, hole in ipairs { { 0.2, 0.3, 0.09 }, { 0.55, 0.62, 0.12 }, { 0.8, 0.25, 0.07 },
			{ 0.35, 0.8, 0.07 }, { 0.72, 0.86, 0.06 } } do
			ellipse(list, p, hole[1], band.from + (band.to - band.from) * hole[2],
				hgt * hole[3] * 1.4, hgt * hole[3] * 1.1, w, h)
		end
	end
end

-- The set's emblem on the king's painted head, between the collar and the crown's notches.
local function emblem(list, set, w, h)
	local K = pieces.king
	local top, floor = K.collarTop, 1 - K.crown
	local mid = (top + floor) / 2
	local hgt = (floor - top) * h
	local p = set.emblemPaint
	if set.emblem == "star" then
		star(list, p, 0.5, mid, hgt * 0.38, w, h)
	elseif set.emblem == "northstar" then
		star(list, p, 0.5, mid, hgt * 0.42, w, h, 4, 0.28)
	elseif set.emblem == "cross" then
		rect(list, p, 0.06, mid - 0.02, 0.94, mid + 0.02)
		rect(list, p, 0.32, top + 0.01, 0.42, floor - 0.01)
	elseif set.emblem == "cheese" then
		for _, c in ipairs { { 0.3, 0.02, 0.16 }, { 0.66, -0.01, 0.22 } } do
			ellipse(list, p, c[1], mid + c[2], hgt * c[3], hgt * c[3] * 0.8, w, h)
		end
	end
end

-- A piece's paint: for each part (`side`, the four sides alike; `top`; `foot`) its `base`
-- colour and the regions over it, in order. `set` is a kubb set's id (an unknown id or
-- "classic" is plain wood); `team` "A" or "B" rings a kubb's foot in its team's colour, as
-- the web marks a team's kubbs (nil leaves it bare). A baton is plain wood in every set
-- (Jamie, 2026-11-20).
function pieces.paint(kind, set, team)
	kindOf(kind)
	local wood = pieces.wood.body
	if kind == "baton" then
		return { side = { base = wood, regions = {} } }
	end
	local S = pieces.sets[set] or nil
	local sh = pieces.shape(kind)
	local w, h = sh.width, sh.height
	local side, top = {}, {}
	local topBase = wood
	if kind == "kubb" then
		if team and pieces.team[team] then rect(side, pieces.team[team], 0, pieces.team.from, 1, pieces.team.to) end
		if S then
			for _, b in ipairs(S.bands) do rect(side, b.paint, 0, b.from, 1, b.to) end
			detail(side, S, w, h)
			if S.bands[1].to >= 1 then topBase = S.bands[1].paint end
		end
	else
		local K = pieces.king
		local floor = 1 - K.crown
		-- the painted head and its crown: a set's crown paint from the collar up
		if S and S.crown then
			rect(side, S.crown, 0, K.collar, 1, 1)
			topBase = S.crown
		end
		-- the crown's two V notches in the top of each side
		poly(side, K.mark, { 0, 1, 0.25, floor, 0.5, 1 })
		poly(side, K.mark, { 0.5, 1, 0.75, floor, 1, 1 })
		-- the collar, the ring and the diamond
		rect(side, K.mark, 0, K.collar, 1, K.collarTop)
		rect(side, K.mark, 0, K.ring - K.ringWidth / h / 2, 1, K.ring + K.ringWidth / h / 2)
		poly(side, K.mark, { 0.5, K.diamond + K.diamondH, 0.72, K.diamond, 0.5, K.diamond - K.diamondH, 0.28, K.diamond })
		if S and S.emblem then emblem(side, S, w, h) end
	end
	return {
		side = { base = wood, regions = side },
		top = { base = topBase, regions = top },
		foot = { base = wood, regions = {} },
	}
end

tw.pieces = pieces
