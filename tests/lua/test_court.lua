-- The one floor and four fixed boards, in metres. A low piece can collide with
-- a board past the painted lines; a high piece can clear the same board.
import "core/world"
local world, ground = tw.world, tw.ground

test("Court: drawn fixtures and contact bodies occupy the same place in either frame", function()
	local G = ground.get(41, "court", "foam")
	local d = ground.describe(G, 1)
	expect.eq(d.flat, true)
	expect.eq(#d.obstacles, 4)
	for _, seed in ipairs { 0, 41, 12345 } do
		local g = ground.get(seed, "court", "foam")
		local V = ground.view(g, "A")
		for _, p in ipairs { { -3.5, -3 }, { 0, 4 }, { 2.43, 7.87 } } do
			local z, sx, sy = ground.at(V, p[1], p[2])
			local hard, thick = ground.stuff(V, p[1], p[2])
			expect.eq(z, 0); expect.eq(sx, 0); expect.eq(sy, 0)
			expect.eq(hard, 0); expect.eq(thick, 0)
		end
	end
	for _, side in ipairs { "A", "B" } do
		local w = world.new { surface = "foam", ground = G, side = side }
		expect.eq(w.n, 10, "six pins and four boards")
		for _, f in ipairs(d.obstacles) do
			local b = w.byId[f.id]
			expect.eq(b.kind, f.kind); expect.eq(b.static, true)
			expect.eq(b.hx, f.hx); expect.eq(b.hy, f.hy); expect.eq(b.hz, f.hz)
			expect.eq(b.x, side == "B" and -f.x or f.x)
			expect.eq(b.y, side == "B" and 8 - f.y or f.y)
			expect.eq(b.z, f.z)
		end
	end
end)

test("Court: a low kubb and baton hit the board and a high throw clears it", function()
	for _, kind in ipairs { "kubb", "baton" } do
		for _, high in ipairs { false, true } do
			local w = world.new { surface = "foam", stakes = false }
			local b = world.launch(w, kind, "probe", 3.1, 4, high and 0.8 or 0.17,
				1, 0, 0, 0, 6, 0, 0, 0, 0, 0)
			local board = w.byId.board2
			for _ = 1, 24 do world.step(w) end
			expect.eq(board.touched, not high, kind)
			if high then
				expect.truthy(b.x > board.x + board.hx, "cleared it")
			else
				expect.eq(w.firstHit.with, board.id)
				expect.truthy(b.vx < 0 and b.x < board.x - board.hx, "reflected inwards")
			end
			expect.eq(board.x, 3.525); expect.eq(board.awake, false)
			local res = world.result(w)
			expect.eq(#res.stakesTouched, 0); expect.eq(#res.outNotToppled, 0)
			expect.eq(#res.toppled, 0)
		end
	end
end)

-- The foam mat (1.10.0): the layer's work is spent first, the slab returns e of what is
-- left (the regolith's mechanism), and a slow landing does not bounce at all.
local function drop(vz0, z0)
	local surf = world.surfaces.foam
	local w = world.new { surface = surf }
	local b = world.launch(w, "baton", "probe", 0, 2, z0, 1, 0, 0, 0, 0, 0, vz0, 0, 0, 0)
	local before
	for _ = 1, 120 do
		before = b.vz
		world.step(w)
		if w.firstContact then break end
	end
	expect.truthy(w.firstContact)
	-- The pre-solve approach includes one step's gravity; the solver detects
	-- speculative contacts up to its margin ahead of the geometric touch.
	local v = before - world.tune.g * world.tune.dt
	return b.vz / -v, -v, surf
end

test("Court: a fast landing on the foam keeps e of the energy the mat leaves", function()
	local ratio, v, surf = drop(-4, 0.35)
	local expected = surf.e * math.sqrt(1 - 2 * surf.dustWork / (v * v))
	expect.truthy(expected > 0.05 and expected < surf.e)
	expect.near(ratio, expected, 0.03)
end)

test("Court: a slow landing on the foam does not bounce, and the mat keeps no mark", function()
	local ratio, v, surf = drop(-1, 0.1)
	expect.truthy(v * v < 2 * surf.dustWork, "slower than the mat's work: " .. v)
	expect.near(ratio, 0, 0.01)
	local G = ground.get(41, "court", "foam")
	expect.eq(G.top, 0); expect.eq(G.bottom, 0)
end)
