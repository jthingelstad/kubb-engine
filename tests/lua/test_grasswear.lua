import "core/world"
local ground, world = tw.ground, tw.world

local function withGrass(fn)
	local stiffness, terrain = world.tune.grassStiffness, world.tune.ground
	world.tune.grassStiffness, world.tune.ground = 16.5e6, 1
	local base = ground.build(9, {}, {})
	base.surface = "grass"
	local ok, err = pcall(fn, base)
	world.tune.grassStiffness, world.tune.ground = stiffness, terrain
	if not ok then error(err, 0) end
end

test("grass takes a localized permanent set, in either player's frame", function()
	withGrass(function(base)
		local G = ground.owned(base)
		local A, B = ground.view(G, "A"), ground.view(G, "B")
		local x, y = 0.4, 5.2
		-- 17 psi at 0.28 inches, with 0.20 inches left at unloading.
		ground.press(A, x, y, 0.28 * 0.0254)
		expect.near(ground.at(A, x, y), -0.20 * 0.0254, 0.001)
		expect.near(ground.at(A, x + 0.2, y), 0, 1e-12)
		local px, py = x + 0.027, y + 0.018
		local h, gx, gy = ground.at(A, px, py)
		local hb, bx, by = ground.at(B, -px, 8-py)
		local eq = 1e-6
		expect.near((ground.at(A, px+eq, py)-ground.at(A, px-eq, py))/(2*eq), gx, 1e-8)
		expect.near((ground.at(A, px, py+eq)-ground.at(A, px, py-eq))/(2*eq), gy, 1e-8)
		expect.near(h, hb); expect.near(gx, -bx); expect.near(gy, -by)
		local before = ground.pack(G)
		ground.press(B, -x, 8-y, 0.28 * 0.0254)
		expect.eq(ground.pack(G), before)
		expect.near(ground.at(ground.view(base), x, y), 0)
		local trial = ground.fork(G)
		ground.press(ground.view(trial), x, y, 0.3)
		expect.eq(ground.pack(G), before)
		ground.merge(G, trial)
		expect.near(ground.at(A, x, y), -0.022)
		expect.eq(ground.pack(ground.owned(base, ground.pack(G))), ground.pack(G))
	end)
end)

test("grass wear wire has a canonical bounded form and refuses impossible levels", function()
	withGrass(function(base)
		for _, bad in ipairs { "", "0", "0c", "s", "s00001", "s00011", "s29e21", "s0200c",
				"s0200102001", "szzzz1", "sffff1", string.rep("1", 10722) } do
			expect.eq(ground.validWear(bad), false, bad)
		end
		local full = string.rep("b", 10721)
		expect.eq(ground.pack(ground.owned(base, full)), full)
		expect.eq(ground.owned(ground.get(1, "beach", "sand"), full), nil)
		expect.eq(ground.owned(nil), nil)
	end)
end)

test("a second drop from the other end meets its existing dent and the compacted ground supports a load", function()
	withGrass(function(base)
		local G = ground.owned(base)
		local function drop(G, side, height)
			local w = world.new { scene = "day", surface = "grass", ground = G, side = side, stakes = false }
			local x, y = 0.4, 5.2
			if side == "B" then x, y = -x, 8-y end
			local b = world.launch(w, "kubb", "piece", x, y, height, 1,0,0,0, 0,0,-1, 0,0,0)
			world.run(w)
			expect.eq(b.awake, false)
			return w, b
		end
		drop(G, "A", 0.29)
		expect.truthy(ground.at(ground.view(G, "B"), -0.4, 2.8) < 0)
		local worn, b = drop(G, "B", 0.29)
		local fresh, fb = drop(ground.owned(base), "B", 0.29)
		expect.truthy(worn.steps ~= fresh.steps or b.z ~= fb.z)
		-- Strong load on a fully compacted, level patch. The existing rigid
		-- normal still takes its impulse and supports its weight at rest.
		local compacted = ground.owned(base, string.rep("b", 10721))
		local hit, piece = drop(compacted, "A", 1.5)
		expect.truthy(hit.firstContact)
		expect.near(tw.body.lowestZ(piece), -0.022, 0.002)
		expect.eq(ground.pack(compacted), string.rep("b", 10721))
	end)
end)
