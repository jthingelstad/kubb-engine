-- The pieces as 3D models (core/wood.lua, docs/SESSION.md "Wood"): each one block of wood
-- in the engine's shape, closed and wound outward, its paint flat areas on that one
-- surface (Jamie, 2026-12-04: the Vision Pro's kubbs and king were a box with painted
-- slabs laid over it, the king's head flickering where two tops met, and the batons cut
-- square; "the models themselves should be in the engine").
import "session/api"
import "session/session"
import "session/json"
import "core/wood"
tw.web.session.useTune("pointer") -- the faithful pieces: rounded edges and the baton rim
local json, wood = tw.web.json, tw.wood

local function call(method, a)
	return json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
end

local function vertex(m, i) return m.positions[3 * i + 1], m.positions[3 * i + 2], m.positions[3 * i + 3] end

local function extent(m)
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i = 0, #m.positions // 3 - 1 do
		local p = { vertex(m, i) }
		for k = 1, 3 do lo[k], hi[k] = math.min(lo[k], p[k]), math.max(hi[k], p[k]) end
	end
	return lo, hi
end

-- Every triangle faces away from the middle (the shapes are convex) and none is degenerate.
local function woundOutward(m)
	for t = 0, #m.indices // 3 - 1 do
		local a = { vertex(m, m.indices[3 * t + 1]) }
		local b = { vertex(m, m.indices[3 * t + 2]) }
		local c = { vertex(m, m.indices[3 * t + 3]) }
		local u = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
		local v = { c[1] - a[1], c[2] - a[2], c[3] - a[3] }
		local n = { u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1] }
		local len = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
		local d = 0
		for k = 1, 3 do d = d + n[k] * (a[k] + b[k] + c[k]) / 3 end
		if len < 1e-12 or d <= 0 then return false end
	end
	return true
end

-- A closed surface: every edge of a triangle is met, the other way round, by exactly one
-- other triangle (no gap, no slab laid over another).
local function closed(m)
	local function key(i)
		local x, y, z = vertex(m, i)
		return string.format("%d,%d,%d", math.floor(x * 1e5 + 0.5), math.floor(y * 1e5 + 0.5), math.floor(z * 1e5 + 0.5))
	end
	local edges = {}
	for t = 0, #m.indices // 3 - 1 do
		local k = { key(m.indices[3 * t + 1]), key(m.indices[3 * t + 2]), key(m.indices[3 * t + 3]) }
		for j = 1, 3 do
			local a, b = k[j], k[j % 3 + 1]
			if a ~= b then edges[a .. " " .. b] = (edges[a .. " " .. b] or 0) + 1 end
		end
	end
	for e, n in pairs(edges) do
		local a, b = e:match("^(%S+) (%S+)$")
		if n ~= 1 or edges[b .. " " .. a] ~= 1 then return false end
	end
	return true
end

-- The paint's colour at (u, v) of a part: the last rect over it, else the base.
local function at(part, u, v)
	local c = part.base
	for _, r in ipairs(part.rects) do
		if u >= r[1] and u <= r[2] and v >= r[3] and v <= r[4] then c = r[5] end
	end
	return c
end

test("wood: a kubb and the king are the engine's boxes, one closed block each", function()
	for _, kind in ipairs { "kubb", "king" } do
		local k = tw.body.kinds[kind]
		local p = wood.piece(kind, "usa", "day")
		local lo, hi = extent(p.mesh)
		expect.near(hi[1], k.hx, 1e-9, kind .. " x")
		expect.near(lo[1], -k.hx, 1e-9, kind .. " -x")
		expect.near(hi[2], k.hy, 1e-9, kind .. " y")
		expect.near(hi[3], k.hz, 1e-9, kind .. " z, the long axis")
		expect.near(lo[3], -k.hz, 1e-9, kind .. " foot")
		expect.truthy(woundOutward(p.mesh), kind .. " wound outward")
		expect.truthy(closed(p.mesh), kind .. " closed")
		local r = k.sideRadius
		expect.eq(tw.body.tune.bevel, 0)
		expect.eq(p.size.sideRadius, r)
		local diagonal = 0
		for i = 0, #p.mesh.positions // 3 - 1 do
			local x, y = vertex(p.mesh, i)
			local dx,dy = math.max(0,math.abs(x)-k.hx+r),math.max(0,math.abs(y)-k.hy+r)
			expect.truthy(dx*dx+dy*dy <= r*r + 1e-12, kind .. " inside the corner arc")
			diagonal = math.max(diagonal, dx+dy)
		end
		expect.near(diagonal, math.sqrt(2)*r, 1e-9, "the diagonal reaches the arc")
		expect.eq(#p.mesh.parts, #p.mesh.indices // 3, kind .. " a part per triangle")
	end
end)

test("wood: the king's crown is carved, points and notches, inside the engine's box", function()
	local k = tw.body.kinds.king
	local m = wood.piece("king", "classic", "day").mesh
	local w, h = 2 * k.hx, 2 * k.hz
	local d = wood.crownCut * h
	-- The middle tooth has a flat tip, inset by the roundover. The two
	-- grooves meet the unrounded side at the bottom of the cuts.
	local tip, groove = w * k.tipFraction, tw.piece.crown(k).groove
	local function topAt(x, y)
		local best = -math.huge
		for i = 0, #m.positions // 3 - 1 do
			local px, py, pz = vertex(m, i)
			if math.abs(px - x) < 1e-9 and math.abs(py - y) < 1e-9 then best = math.max(best, pz) end
		end
		return best
	end
	for _, sign in ipairs { -1, 1 } do
		expect.near(topAt(k.hx - k.endRadius, sign * tip / 2), k.hz, 1e-9, "middle tip")
		expect.near(topAt(k.hx, sign * groove), k.hz - d, 1e-9, "notch")
	end
	-- Nothing stands above the box.
	local _, hi = extent(m)
	expect.near(hi[3], k.hz, 1e-9)
	-- a kubb's top stays flat
	local kubb = wood.piece("kubb", "classic", "day").mesh
	for t = 0, #kubb.parts - 1 do
		if kubb.parts[t + 1] == 1 then
			local _, _, z = vertex(kubb, kubb.indices[3 * t + 1])
			expect.near(z, tw.body.kinds.kubb.hz, 1e-9)
		end
	end
end)

test("wood: a baton is the engine's, its ends' rims rounded", function()
	local k = tw.body.kinds.baton
	local p = wood.piece("baton", "usa", "day")
	local lo, hi = extent(p.mesh)
	expect.near(hi[3] - lo[3], k.length, 1e-9, "its length")
	expect.near(hi[1], k.r, 1e-9, "its radius")
	expect.truthy(woundOutward(p.mesh), "wound outward")
	expect.truthy(closed(p.mesh), "closed")
	expect.eq(p.size.rim, tw.body.tune.batonRim, "the rim the engine plays")
	-- the end face is smaller than the baton: the rim rounds it
	local endR = 0
	for i = 0, #p.mesh.positions // 3 - 1 do
		local x, y, z = vertex(p.mesh, i)
		if math.abs(z - k.length / 2) < 1e-9 then endR = math.max(endR, math.sqrt(x * x + y * y)) end
	end
	expect.near(endR, k.r - p.size.rim, 1e-9, "the flat end inside the rim")
end)

test("wood: a set's bands are painted from the foot up, the head band over the top", function()
	local s = wood.size("kubb")
	local p = wood.paint("kubb", "usa", "day", "A", s)
	expect.eq(p.light, "lit")
	expect.eq(at(p.sides, 0.3, 0.9), 0x1f3a7a, "the blue head at the top")
	expect.eq(at(p.sides, 0.3, 0.73), 0xc8102e, "a red band below it")
	expect.eq(at(p.sides, 0.3, 0.2), wood.WOOD, "wood at the foot")
	expect.eq(at(p.top, 0.5, 0.5), 0x1f3a7a, "the top the head's colour")
	expect.eq(at(p.foot, 0.5, 0.5), wood.WOOD, "the foot bare")
	local plain = wood.paint("kubb", "classic", "day", "A", s)
	expect.eq(#plain.sides.rects, 0, "classic is plain wood")
end)

test("wood: the king's carved crown is painted, points and notches, never its foot", function()
	local s = wood.size("king")
	local L = wood.layout(s.w, s.sideRadius, true)
	local p = wood.paint("king", "usa", "day", nil, s)
	for k = 0, 7 do
		local mid = (L.edges[k + 1] + L.edges[k + 2]) / 2
		expect.eq(at(p.sides, mid, 0.99), wood.CROWN, "side " .. k .. " gold at the top")
		expect.eq(at(p.sides, mid, 1 - wood.crownCut + 0.005), wood.CROWN, "side " .. k .. " gold to the notches' bottom")
		expect.eq(at(p.sides, mid, 0.5), wood.WOOD, "side " .. k .. " wood below")
	end
	expect.eq(at(p.sides, 0.1, 0.85), 0x1f3a7a, "the head below the crown")
	expect.eq(at(p.top, 0.5, 0.5), wood.CROWN, "the carved top")
	expect.eq(#p.foot.rects, 0, "nothing on the foot")
end)

test("wood: Techno and Black & White draw their lines down the rounded edges", function()
	local s = wood.size("kubb")
	local L = wood.layout(s.w, s.sideRadius, true)
	local mid = (L.edges[2] + L.edges[3]) / 2
	local face = (L.edges[1] + L.edges[2]) / 2
	local neon = wood.paint("kubb", "usa", "neon", "B", s)
	expect.eq(neon.light, "unlit")
	expect.eq(at(neon.sides, mid, 0.5), wood.neon.team.B, "B's edge lit")
	expect.eq(at(neon.sides, face, 0.5), wood.neon.body, "the face dark")
	local bw = wood.paint("kubb", "usa", "bw", "A", s)
	expect.eq(at(bw.sides, mid, 0.5), 0x000000, "ink on the edge")
	expect.eq(at(bw.sides, face, 0.5), 0xffffff, "white face")
	local b = wood.paint("baton", nil, "bw", nil, wood.size("baton"))
	expect.eq(at(b.sides, 0.5, wood.ringAt[2] / wood.size("baton").length), 0x000000, "a ring near the end")
	expect.eq(at(b.sides, 0.5, 0.5), 0xffffff, "plain in the middle")
end)

test("wood: kubbCall wood.piece and wood.sets", function()
	local p = call("wood.piece", { kind = "king", set = "usa", look = "day" })
	expect.eq(p.kind, "king")
	expect.eq(#p.mesh.positions, #p.mesh.normals, "a normal per position")
	expect.eq(#p.mesh.uvs // 2, #p.mesh.positions // 3, "a uv per vertex")
	expect.eq(p.paint.top.base, 0xc9a227, "the carved top in the crown's gold")
	local s = call("wood.sets")
	expect.eq(s.sets.usa.head, 0x1f3a7a)
	expect.eq(s.sets.classic, nil, "classic is plain")
	expect.truthy(call("wood.piece", { kind = "plank" }).error, "no model for an unknown kind")
	-- (1.13.8) every set in order, with its name, classic among them
	expect.eq(s.order[1], "classic")
	expect.eq(s.names.nasa, "NASA")
	expect.eq(s.names.classic, "Classic")
	for _, id in ipairs(s.order) do expect.truthy(s.names[id], id .. " has a name") end
end)

-- The stake (1.13.8): one turned post, core/pitch's 3/4 inch radius, as tall as it
-- stands above the ground, painted in the scene's stake tones.
test("the stake is one turned post in the scene's stake tones", function()
	local p = call("wood.piece", { kind = "stake", look = "day" })
	expect.eq(p.kind, "stake")
	expect.near(p.size.r, 0.0095, 1e-9)
	expect.near(p.size.length, 0.15, 1e-9)
	local lo, hi = extent(p.mesh)
	expect.near(hi[3] - lo[3], 0.15, 1e-6)
	expect.near(hi[1], 0.0095, 1e-4)
	woundOutward(p.mesh)
	expect.eq(p.paint.sides.base, tw.palette.scenes.day.stake.light)
	expect.eq(p.paint.light, "lit")
	local night = call("wood.piece", { kind = "stake", look = "night" })
	expect.eq(night.paint.light, "unlit")
	expect.eq(night.paint.sides.base, tw.palette.scenes.night.stake.light)
	-- Black & White: white on a white ground, so half of it is ink
	local bw = call("wood.piece", { kind = "stake", look = "bw" })
	expect.eq(#bw.paint.sides.rects, 1)
	expect.eq(bw.paint.sides.rects[1][5], 0x000000)
end)

-- The pitch's lines and stakes (1.13.8, core/field): the web's lineSegments.
test("field: the lines and stakes a client draws", function()
	local f = call("wood.field")
	expect.eq(f.halfWidth, 2.5)
	expect.eq(f.length, 8)
	expect.eq(f.lineWidth, 0.012)
	expect.eq(#f.stakes, 6)
	expect.eq(f.stakes[6].y, 8)
	-- two sidelines, two baselines, the centre line's 13 dashes (0.24 on, 0.16 off over 5 m)
	expect.eq(#f.lines, 4 + 13)
	expect.eq(f.lines[1][1], -2.5)
	expect.eq(f.lines[1][4], 8)
	local last = f.lines[#f.lines]
	expect.near(last[3], 2.5, 1e-9)
	expect.eq(last[2], 4)
	local adv = call("wood.field", { advantageY = 2 })
	expect.eq(#adv.lines, 17 + 25, "the advantage line, 0.1 on 0.1 off")
	expect.eq(#call("wood.field", { advantageY = 2, kidY = 3 }).lines, #adv.lines, "no Kid line since 2.1.1")
end)

-- The scenes' colours (1.13.7, core/palette.lua): one entry for each scene in the
-- catalogue, every colour an 0xrrggbb integer, the web's values.
test("palette: every scene in the catalogue has its colours", function()
	local scenes, palette = tw.scenes, tw.palette
	for _, sc in ipairs(scenes.list) do
		local p = palette.scenes[sc.id]
		expect.truthy(p, sc.id)
		for _, k in ipairs({ "pitch", "rough", "sky", "line" }) do
			expect.truthy(math.type(p.ground[k]) == "integer", sc.id .. " ground." .. k)
		end
		for _, part in ipairs({ "wood", "stake" }) do
			for _, k in ipairs({ "top", "light", "shade", "end", "endShade" }) do
				expect.truthy(math.type(p[part][k]) == "integer", sc.id .. " " .. part .. "." .. k)
			end
		end
		expect.truthy(math.type(p.ink) == "integer" and math.type(p.kingMark) == "integer", sc.id)
	end
	local n = 0
	for _ in pairs(palette.scenes) do n = n + 1 end
	expect.eq(n, #scenes.list, "no colours for a scene the catalogue does not have")
	local function colours(t, where)
		for k, v in pairs(t) do
			if type(v) == "table" then
				colours(v, where .. "." .. k)
			elseif math.type(v) == "integer" and k ~= "gridEvery" then
				expect.truthy(v >= 0 and v <= 0xffffff, where .. "." .. k)
			elseif type(v) == "number" then
				expect.truthy(v >= 0 and v <= 1 or k == "gridEvery", where .. "." .. k)
			end
		end
	end
	colours(palette.scenes, "palette")
	-- the web's values: Park's grass, Snow's blue lines, Techno's see-through pitch
	expect.eq(palette.scenes.day.ground.pitch, 0x5fa43c)
	expect.eq(palette.scenes.snow.ground.line, 0x3f78bd)
	expect.eq(palette.scenes.neon.ground.pitchAlpha, 0.34)
	-- (1.13.8) Tournament's grass deeper, Beach's lines rope brown
	expect.eq(palette.scenes.tournament.ground.stripe, 0x62a240)
	expect.eq(palette.scenes.beach.ground.line, 0x7a5a2e)
end)

-- Every scene's lines read: at least 3:1 against the pitch and any stripes under them
-- (Jamie, 2026-12-05: brighten the faint lines on Beach and Tournament). Mars keeps the
-- web's pale lines on its red ground, just under (2.85:1), until it is asked for. The rule
-- is palette.linesRead since 1.13.13, which look.apply also holds a served look to.
test("palette: every scene's lines are at least 3:1 on its pitch", function()
	local contrast = tw.palette.contrast
	expect.eq(tw.palette.LINE_CONTRAST, 3)
	expect.eq(tw.palette.LINE_KEPT.mars, 2.8)
	for id, p in pairs(tw.palette.scenes) do
		local g = p.ground
		expect.eq(tw.palette.linesRead(id, g), nil, id)
		if not g.mono and not g.pitchAlpha then
			expect.truthy(contrast(g.line, g.pitch) >= (tw.palette.LINE_KEPT[id] or 3), id .. " lines on the pitch " .. contrast(g.line, g.pitch))
			if g.stripe then
				expect.truthy(contrast(g.line, g.stripe) >= 3, id .. " lines on the stripes")
			end
		end
	end
	-- the measure itself: white on black is 21:1, a colour on itself 1:1
	expect.near(contrast(0xffffff, 0x000000), 21, 1e-9)
	expect.near(contrast(0x5fa43c, 0x5fa43c), 1, 1e-9)
	-- Mars at its kept 2.85:1; Techno's see-through pitch measured over its floor
	expect.truthy(contrast(tw.palette.scenes.mars.ground.line, tw.palette.scenes.mars.ground.pitch) < 3)
	local why = tw.palette.linesRead("neon", { line = 0x02060c, pitch = 0x0a3c50, pitchAlpha = 0.34, floor = 0x02060c })
	expect.truthy(why and why:find("neon"), "a line the colour of Techno's floor")
	expect.eq(tw.palette.linesRead("bw", { mono = true, line = 0xffffff, pitch = 0xffffff }), nil)
end)

-- 1.13.13: the web's own scene colours, at the values it drew them with on 2026-12-08
-- (src/render/palette.js), so a served look reaches them.
test("palette: the web's skies, cones and scenery", function()
	local S = tw.palette.scenes
	expect.eq(S.night.sky.mid, 0x081127)
	expect.eq(S.night.kingWood.halo, 0xffcf5c)
	expect.eq(S.night.baton.shadeAlpha, 0.36)
	expect.eq(S.night.scenery.woods.pine, 0x050b0c)
	expect.eq(#S.night.scenery.star, 4)
	expect.eq(S.neon.team.B.dimDeep, 0x3a2650)
	expect.eq(S.neon.kingDim, 0x7c2d4c)
	expect.eq(S.neon.scenery.arena.trails[4], 0x2be4ff)
	expect.eq(S.day.sky.low, 0xd6ecf4)
	expect.eq(S.day.cone.cone, 0xff7a1f)
	expect.eq(S.beach.scenery.sun.haloAlpha, 0.45)
	expect.eq(S.snow.scenery.pine.snow, 0xf7fafd)
	expect.eq(S.tournament.scenery.tent.roof[2], 0x1f3a7a)
	-- every scene with a sky has a top and a low; every cone all three
	for id, p in pairs(S) do
		if p.sky then expect.truthy(p.sky.top and p.sky.low, id .. " sky") end
		if p.cone then expect.truthy(p.cone.cone and p.cone.band and p.cone.ink, id .. " cone") end
	end
end)

test("palette: kubbCall wood.palette", function()
	local mars = call("wood.palette", { scene = "mars" })
	expect.eq(mars.scene, "mars")
	expect.eq(mars.palette.ground.pitch, 0xbe7151)
	local unknown = call("wood.palette", { scene = "moon" })
	expect.eq(unknown.scene, "day", "an unknown scene is Park's")
	expect.eq(unknown.palette.ground.pitch, 0x5fa43c)
	local all = call("wood.palette")
	expect.eq(all.scenes.night.ground.sky, 0x02040b)
end)

test("the rounded study exports watertight models including the carved crown", function()
	local old = tw.body.tune.rounded
	tw.body.tune.rounded = 1
	local ok, err = pcall(function()
		for _,kind in ipairs{"kubb","king","baton","stake"} do
			local m = wood.piece(kind).mesh
			expect.truthy(closed(m), kind.." isn't watertight")
			if kind ~= "king" then expect.truthy(woundOutward(m),kind) end
		end
	end)
	tw.body.tune.rounded = old
	if not ok then error(err,0) end
end)
