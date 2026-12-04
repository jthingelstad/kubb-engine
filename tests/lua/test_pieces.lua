-- core/pieces: each piece one block of wood, the engine's shape, its paint a picture.
import "core/pieces"
import "core/body"
local pieces, body = tw.pieces, tw.body

local function triangles(m)
	local P, I, out = m.positions, m.indices, {}
	for t = 0, #I / 3 - 1 do
		local tri = {}
		for k = 1, 3 do
			local v = I[3 * t + k]
			tri[k] = { P[3 * v + 1], P[3 * v + 2], P[3 * v + 3] }
		end
		out[#out + 1] = tri
	end
	return out
end

local function extent(m)
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i = 1, #m.positions, 3 do
		for k = 1, 3 do
			local x = m.positions[i + k - 1]
			lo[k], hi[k] = math.min(lo[k], x), math.max(hi[k], x)
		end
	end
	return lo, hi
end

-- every triangle faces away from the middle (the shapes are convex) and has area
local function woundOutward(m)
	for _, t in ipairs(triangles(m)) do
		local a, b, c = t[1], t[2], t[3]
		local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local vx, vy, vz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
		local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
		if nx * nx + ny * ny + nz * nz < 1e-20 then return false end
		local cx, cy, cz = (a[1] + b[1] + c[1]) / 3, (a[2] + b[2] + c[2]) / 3, (a[3] + b[3] + c[3]) / 3
		if nx * cx + ny * cy + nz * cz <= 0 then return false end
	end
	return true
end

-- a closed surface: every edge is met the other way round by exactly one other edge (no
-- gap, no crack where an edge meets another's middle, no second solid laid over)
local function closed(m)
	local function key(p)
		return string.format("%d,%d,%d", math.floor(p[1] * 1e6 + 0.5), math.floor(p[2] * 1e6 + 0.5), math.floor(p[3] * 1e6 + 0.5))
	end
	local edges = {}
	for _, t in ipairs(triangles(m)) do
		for k = 1, 3 do
			local a, b = key(t[k]), key(t[k % 3 + 1])
			if a ~= b then edges[a .. " " .. b] = (edges[a .. " " .. b] or 0) + 1 end
		end
	end
	for e, n in pairs(edges) do
		local a, b = e:match("^(%S+) (%S+)$")
		if n ~= 1 or edges[b .. " " .. a] ~= 1 then return false end
	end
	return true
end

test("pieces: a kubb and the king are one closed block, the engine's box with its chamfer", function()
	for _, kind in ipairs { "kubb", "king" } do
		local k, sh = body.kinds[kind], pieces.shape(kind)
		expect.near(sh.width, 2 * k.hx, 1e-12)
		expect.near(sh.height, 2 * k.hz, 1e-12)
		expect.near(sh.chamfer, body.tune.bevelSize, 1e-12)
		local m = pieces.mesh(kind)
		local lo, hi = extent(m)
		expect.near(hi[1], k.hx, 1e-9); expect.near(lo[1], -k.hx, 1e-9)
		expect.near(hi[3], k.hy, 1e-9); expect.near(lo[3], -k.hy, 1e-9)
		expect.near(hi[2], k.hz, 1e-9); expect.near(lo[2], -k.hz, 1e-9)
		expect.truthy(woundOutward(m), kind .. " wound outward")
		expect.truthy(closed(m), kind .. " closed")
		-- the long edges cut: no point past the chamfer's plane
		for i = 1, #m.positions, 3 do
			expect.truthy(math.abs(m.positions[i]) + math.abs(m.positions[i + 2]) <= 2 * k.hx - sh.chamfer + 1e-9)
		end
		-- three parts, the ends flat
		local seen = {}
		for _, p in ipairs(m.parts) do seen[p] = true end
		expect.truthy(seen[0] and seen[1] and seen[2])
		expect.eq(#m.parts, #m.indices / 3)
		expect.eq(#m.uvs / 2, #m.positions / 3)
	end
end)

test("pieces: a baton is one closed turned piece with the engine's rounded rims", function()
	local k, sh = body.kinds.baton, pieces.shape("baton")
	local m = pieces.mesh("baton")
	local lo, hi = extent(m)
	expect.near(hi[2], k.length / 2, 1e-9)
	expect.near(lo[2], -k.length / 2, 1e-9)
	expect.near(hi[1], k.r, 1e-6)
	expect.truthy(woundOutward(m))
	expect.truthy(closed(m))
	-- no sharp end: the flat end's widest point is the rim's radius in from the side
	local widest = 0
	for i = 1, #m.positions, 3 do
		if math.abs(m.positions[i + 1] - k.length / 2) < 1e-12 then
			widest = math.max(widest, math.sqrt(m.positions[i] ^ 2 + m.positions[i + 2] ^ 2))
		end
	end
	expect.near(widest, k.r - sh.rim, 1e-9)
end)

test("pieces: the paint is regions on the one surface; Classic is plain wood", function()
	local usa = pieces.paint("kubb", "usa", "A")
	expect.eq(usa.top.base, "#1f3a7a")
	expect.eq(usa.foot.base, pieces.wood.body)
	-- the team ring first, then the bands in the set's order, then its stars
	expect.eq(usa.side.regions[1].paint, pieces.team.A)
	expect.eq(usa.side.regions[2].paint, "#1f3a7a")
	expect.eq(usa.side.regions[2].rect[2], 0.8)
	local classic = pieces.paint("kubb", "classic")
	expect.eq(#classic.side.regions, 0)
	expect.eq(classic.top.base, pieces.wood.body)
	local unknown = pieces.paint("kubb", "nowhere")
	expect.eq(#unknown.side.regions, 0)
	local baton = pieces.paint("baton", "usa")
	expect.eq(#baton.side.regions, 0)
	-- the king: the crown's notches, the collar, the ring and the diamond in its mark
	local king = pieces.paint("king", "classic")
	local marks = 0
	for _, r in ipairs(king.side.regions) do if r.paint == pieces.king.mark then marks = marks + 1 end end
	expect.eq(marks, 5)
	local kingUSA = pieces.paint("king", "usa")
	expect.eq(kingUSA.top.base, "#1f3a7a")
	-- every region inside its picture, give or take a stroke
	for _, p in ipairs { usa, king, kingUSA, pieces.paint("kubb", "wisconsin"), pieces.paint("kubb", "minnesota"), pieces.paint("king", "sweden") } do
		for _, r in ipairs(p.side.regions) do
			local xs = r.rect or r.poly
			for _, x in ipairs(xs) do expect.truthy(x >= -0.05 and x <= 1.05) end
		end
	end
end)

test("pieces: an unknown piece is refused", function()
	local ok = pcall(pieces.mesh, "stake")
	expect.truthy(not ok)
end)
