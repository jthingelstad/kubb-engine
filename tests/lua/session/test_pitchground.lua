-- The pitch a match plays on (1.8.0; docs/SESSION.md "The pitch", core/ground): under the
-- pointer tune one pitch a match from the match's seed (session.GROUND_PURPOSE), the same
-- for every throw of it, for a restored or replayed copy and for a client that asks for it
-- (kubbCall "ground", feature "ground"); another seed, other patches. Flat since 1.11.0.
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
	expect.eq(G, tw.ground.get(session.mix(4, session.GROUND_PURPOSE, 0), nil, "grass"),
		"the seeded pitch itself: nothing of the match's is kept on it")
	local worlds, sides = 0, {}
	playOut(s, function(s2, w)
		expect.truthy(w.pitch and w.patches and w.patches.G == G, "the match's pitch")
		worlds = worlds + 1
		sides[w.patches.flip and "B" or "A"] = true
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
	expect.eq(json.encode(tw.ground.describe(r:groundOf())), json.encode(tw.ground.describe(s1:groundOf())))
	expect.eq(r:snapshotTable().wear, nil, "a snapshot carries no ground state")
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
	-- (1.11.0) every pitch is flat: what a 1.10 client reads is all there, as zeros (Camping's
	-- pitch, p, above; Techno's, t, is checked flat by its flag)
	for _, k in ipairs { "h", "slopeX", "slopeY", "hard", "thick" } do expect.eq(#p[k], p.nx * p.ny, k) end
	expect.eq(p.flat, true); expect.eq(p.top, 0); expect.eq(p.bottom, 0)
	for i = 1, #p.h do expect.eq(p.h[i], 0); expect.eq(p.slopeX[i], 0); expect.eq(p.slopeY[i], 0) end
end)

test("the ground at the last throw is the ground at the first, on every scene with patches", function()
	for _, scene in ipairs { "day", "night", "snow", "mars" } do
		local opts = { mode = "match", seed = 77, cpu = "both", start = START, raising = "auto", maxTurns = 3, scene = scene }
		local s = watch(session.sceneOptions(opts))
		local G = s:groundOf()
		local before = json.encode(tw.ground.describe(G, 0.1))
		local sides, throws = {}, 0
		playOut(s, function(_, w)
			expect.eq(w.patches.G, G)
			sides[w.patches.flip and "B" or "A"] = true
			throws = throws + 1
		end)
		expect.truthy(throws > 4 and sides.A and sides.B, scene .. ": throws from both ends")
		expect.eq(json.encode(tw.ground.describe(G, 0.1)), before, scene .. ": what a client draws")
		expect.eq(tw.ground.describe(G).detail, nil)
		-- Evict the cache so restoring derives the geometry from its seed again.
		for i = 1, 8 do tw.ground.get(i, "day", "grass") end
		local restored = session.restore(s:snapshot())
		expect.eq(json.encode(tw.ground.describe(restored:groundOf(), 0.1)), before, scene .. ": restore")
	end
end)

test("a 1.9 match with ground wear is refused cleanly, not restored or migrated", function()
	local s = watch { seed = 9 }
	for _ = 1, 3000 do if s:frame { dt = 1 / 30 }.action then break end end
	local d = json.decode(s:snapshot())
	d.engine.match = "1.9"
	d.wear = "s00a12"
	local ok, why = pcall(session.restore, json.encode(d))
	expect.eq(ok, false)
	expect.truthy(type(why) == "string" and why:find("restore", 1, true), tostring(why))
	d.engine.match = session.engineTag.match
	ok, why = pcall(session.restore, json.encode(d), nil, { strict = true })
	expect.eq(ok, false, "a field this engine never writes")
	expect.truthy(tostring(why):find("wear", 1, true), tostring(why))
end)

test("Beach practice reset keeps the seeded pitch; Black & White is grass alone", function()
	call("new", { mode = "practice", scene = "beach" })
	local pitch = call("ground", { step = 0.5 }).pitch
	expect.eq(pitch.detail, nil)
	expect.eq(pitch.seed, session.mix(0, session.GROUND_PURPOSE, 0))
	call("reset")
	call("setSurface", { surface = "grass" })
	expect.eq(json.encode(call("ground", { step = 0.5 }).pitch), json.encode(pitch))
	local v = call("new", { mode = "practice", scene = "bw", surface = "sand" })
	expect.eq(v.surface, "grass")
	expect.eq(call("ground").pitch.surface, "grass")
end)

test("practice: a new surface's pitch, and the pieces set on it plumb on the flat ground", function()
	local s = session.new { mode = "practice", surface = "grass" }
	s:setSurface("sand")
	expect.eq(throw.onPitch(s.ts), true)
	expect.eq(s.ts.ground.surface, "sand", "sand's own pitch")
	for _, it in ipairs(s.ts.items) do
		local b = tw.body.new(it.kind, it.id)
		tw.body.setPose(b, it.x, it.y, 0, it.qw, it.qx, it.qy, it.qz)
		expect.near(it.z, -tw.body.lowestZ(b), 1e-12, it.id .. " on the ground")
		if it.kind == "kubb" or it.kind == "king" then
			expect.near(it.qx, 0, 1e-15, it.id .. " plumb"); expect.near(it.qy, 0, 1e-15, it.id .. " plumb")
		end
	end
end)

test("a rocking kubb settles on the side of its edge that carries its centre of mass", function()
	local world, quat = tw.world, tw.quat
	-- A pitch with patches of grass, so the material's contact path is active.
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
