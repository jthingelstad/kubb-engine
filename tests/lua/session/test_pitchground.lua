-- The pitch a match plays on (1.8.0; docs/SESSION.md "The pitch", core/ground): under the
-- pointer tune one pitch a match from the match's seed (session.GROUND_PURPOSE), the same
-- for every throw of it, for a restored or replayed copy and for a client that asks for it
-- (kubbCall "ground", feature "ground"); another seed, another pitch.
import "session/session"
import "session/json"
import "session/api"
import "session/throw"
tw.web.session.useTune("pointer")
local session, json, throw = tw.web.session, tw.web.json, tw.web.throw

local START = { year = 2026, month = 11, day = 20, hour = 12, min = 0 }

local function watch(o)
	local m = { mode = "match", seed = 4, cpu = "both", start = START, raising = "auto", maxTurns = 3 }
	for k, v in pairs(o or {}) do m[k] = v end
	return session.new(m)
end

-- Plays a computer-only match on, calling each(s, w) with every world a throw builds.
local function playOut(s, each)
	local hashes = {}
	local new = tw.world.new
	if each then
		tw.world.new = function(o)
			local w = new(o)
			if o.pieces and #o.pieces > 0 and o.ground ~= false then each(s, w) end
			return w
		end
	end
	local ok, err = pcall(function()
		for _ = 1, 200 do
			if s:need().kind == "over" then break end
			for _ = 1, 3000 do
				if s:frame { dt = 1 / 30 }.action then break end
			end
			hashes[#hashes + 1] = s:hash()
		end
	end)
	tw.world.new = new
	if not ok then error(err, 0) end
	return hashes
end

local function call(name, args)
	local out = json.decode(kubbCall(name, args and json.encode(args) or nil))
	if out.error then error(name .. ": " .. out.error, 2) end
	return out
end

test("one pitch a match: every throw's world stands on the match's pitch, in its side's frame", function()
	local s = watch()
	local G = s:groundOf()
	expect.truthy(G, "on under the pointer tune")
	expect.eq(G.base, tw.ground.get(session.mix(4, session.GROUND_PURPOSE, 0), nil, "grass"),
		"the session owns the wear and shares the seeded base")
	local worlds, sides = 0, {}
	playOut(s, function(s2, w)
		expect.truthy(w.gv and w.gv.G == G, "the match's pitch")
		worlds = worlds + 1
		sides[w.gv.flip and "B" or "A"] = true
	end)
	expect.truthy(worlds > 0, "throws watched: " .. worlds)
	expect.truthy(sides.A and sides.B, "both sides' frames")
	expect.eq(s.m.ground, G, "the settle's too")
end)

test("the same seed gives the same pitch and the same match; another seed another pitch", function()
	local a, b, c = watch(), watch(), watch { seed = 5 }
	expect.eq(json.encode(tw.ground.describe(a:groundOf())), json.encode(tw.ground.describe(b:groundOf())))
	expect.truthy(json.encode(tw.ground.describe(a:groundOf())) ~= json.encode(tw.ground.describe(c:groundOf())))
	local ha, hb = playOut(a), playOut(b)
	expect.eq(#ha, #hb)
	for i = 1, #ha do expect.eq(ha[i], hb[i], "hash " .. i) end
end)

test("a restored match plays on the same pitch: hash for hash with the one it came from", function()
	local s = watch { seed = 9 }
	local hs = playOut(s)
	-- the same match restored after its first throw, then played on
	local s1 = watch { seed = 9 }
	for _ = 1, 3000 do if s1:frame { dt = 1 / 30 }.action then break end end
	local r = session.restore(s1:snapshot())
	expect.eq(r:groundOf().base, s1:groundOf().base)
	expect.eq(tw.ground.pack(r:groundOf()), tw.ground.pack(s1:groundOf()))
	expect.truthy(r:groundOf() ~= s1:groundOf(), "independent wear after restore")
	expect.eq(r.m.ground, r:groundOf(), "a restored match's settle too")
	local hr = playOut(r)
	expect.eq(hr[#hr], hs[#hs], "the same end")
end)

test("a client draws it: the feature and the ground call", function()
	local ev = call("engineVersion")
	local has = false
	for _, f in ipairs(ev.features) do if f == "ground" then has = true end end
	expect.truthy(has, "feature ground")
	call("new", { mode = "match", seed = 12, cpu = "both", start = START, raising = "auto", scene = "night" })
	local g = call("ground", { step = 0.5 })
	expect.eq(g.on, true)
	local p = g.pitch
	expect.eq(p.scene, "night")
	expect.eq(p.surface, "grass")
	expect.eq(#p.h, p.nx * p.ny)
	expect.eq(p.step, 0.5)
	expect.eq(json.encode(call("ground", { step = 0.5 })), json.encode(g), "fixed for the match")
	call("new", { mode = "match", seed = 12, cpu = "both", start = START, raising = "auto", scene = "neon" })
	local t = call("ground")
	expect.eq(t.pitch.flat, true, "Techno's floor is flat")
end)

test("Beach wear and footprint detail survive a cold rebuild and restore", function()
	local opts = { mode = "match", seed = 77, cpu = "both", start = START, raising = "auto", maxTurns = 3, scene = "beach" }
	call("new", opts)
	local d = call("ground").pitch
	expect.eq(d.seed, session.mix(77, session.GROUND_PURPOSE, 0))
	expect.eq(#d.detail, 6)
	local s = watch(session.sceneOptions(opts))
	local G = s:groundOf()
	local sides = {}
	playOut(s, function(_, w)
		expect.eq(w.gv.G, G)
		sides[w.gv.flip and "B" or "A"] = true
	end)
	expect.truthy(sides.A and sides.B)
	local worn = tw.ground.describe(G)
	expect.truthy(#worn.detail > #d.detail, "impacts add sand detail after the footprint grids")
	for i, pristine in ipairs(d.detail) do
		local print = worn.detail[i]
		expect.eq(print.step, pristine.step)
		expect.eq(print.x0, pristine.x0)
		expect.eq(print.y0, pristine.y0)
	end
	-- Evict this pitch so restoring has to derive the geometry from its seed again.
	for i = 1, 8 do tw.ground.get(i, "day", "grass") end
	local restored = session.restore(s:snapshot())
	expect.truthy(restored:groundOf() ~= G)
	expect.eq(json.encode(tw.ground.describe(restored:groundOf())), json.encode(worn), "restore derives the same geometry")
end)

test("Beach practice reset retains the pristine seed and geometry", function()
	call("new", { mode = "practice", scene = "beach" })
	local pitch = call("ground", { step = 0.5 }).pitch
	expect.eq(#pitch.detail, 6)
	expect.eq(pitch.seed, session.mix(0, session.GROUND_PURPOSE, 0))
	call("reset")
	call("setSurface", { surface = "grass" })
	expect.eq(json.encode(call("ground", { step = 0.5 }).pitch), json.encode(pitch))
	call("new", { mode = "practice", scene = "bw", surface = "sand" })
	expect.eq(call("ground").pitch.detail, nil)
end)

test("practice: a new surface's pitch, and the pieces set on it", function()
	local s = session.new { mode = "practice", surface = "grass" }
	s:setSurface("sand")
	local gv = throw.groundView(s.ts)
	expect.truthy(gv and gv.G.surface == "sand", "sand's own pitch")
	for _, it in ipairs(s.ts.items) do
		local b = tw.body.new(it.kind, it.id)
		tw.body.setPose(b, it.x, it.y, 0, it.qw, it.qx, it.qy, it.qz)
		expect.near(it.z, tw.world.restZ(b, gv), 1e-9, it.id .. " on the new ground")
	end
end)

test("a rocking kubb settles on the side of its edge that carries its centre of mass", function()
	local world, quat = tw.world, tw.quat
	-- Level geometry with a patch of grass, so the height-field contact path is active.
	local G = tw.ground.build(7, { patch = 0.1 }, world.surfaces.grass.field)
	local ow, ox, oy, oz = quat.fromAxisAngle(0, 1, 0, math.pi / 2)
	for _, side in ipairs { "A", "B" } do
		-- The long edge between the broad face and the chamfer is under the
		-- centre at atan((35 - 7) / 35) = 38.66 degrees. Release either side.
		for _, angle in ipairs { 38.6, 38.8 } do
			local w = world.new { surface = "grass", side = side, ground = G, stakes = false }
			local rw, rx, ry, rz = quat.fromAxisAngle(1, 0, 0, math.rad(angle))
			local qw, qx, qy, qz = quat.mul(rw, rx, ry, rz, ow, ox, oy, oz)
			local x, y = tw.frame.point(side, 0.1, 4.2)
			qw, qx, qy, qz = tw.frame.quat(side, qw, qx, qy, qz)
			local b = world.addPiece(w, { kind = "kubb", id = "edge", x = x, y = y,
				qw = qw, qx = qx, qy = qy, qz = qz })
			world.wake(b)
			world.run(w)
			expect.truthy(not b.awake, "comes to rest before the time limit")
			local a, e = math.abs(b.r31), math.abs(b.r32)
			local roll = math.deg(math.atan(math.min(a, e), math.max(a, e)))
			expect.near(roll, angle < 38.66 and 0 or 45, 0.6, "settled on the supporting face")
		end
	end
end)
