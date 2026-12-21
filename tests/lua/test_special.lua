-- core/world's opts.special (4.0.0): one throw's own gravity, boxes, long baton, shield and
-- blast. Each is general physics a game mode asks for; without it a world is what it was
-- (tools/physdump.lua holds that bit for bit).
import "core/world"

local world, body = tw.world, tw.body
local STAND = { qw = 1, qx = 0, qy = 0, qz = 0 }

local function kubb(id, x, y, kind)
	return { id = id, kind = kind or "kubb", x = x, y = y, qw = STAND.qw, qx = 0, qy = 0, qz = 0 }
end

-- a flat baton throw up the pitch from (0, 0)
local function thrown(special, pieces, speed, loft)
	local w = world.new { surface = "grass", pieces = pieces, special = special }
	world.launchBaton(w, 0, 0, 0, loft or 20, speed or 8, 3, 0)
	return w, world.result(world.run(w))
end

local function has(list, id)
	for _, x in ipairs(list) do if x == id then return true end end
	return false
end

test("special: an empty one is the ordinary world", function()
	local _, a = thrown(nil, { kubb("k", 0, 5) })
	local _, b = thrown({}, { kubb("k", 0, 5) })
	for _, f in ipairs { "x", "y", "z", "qw", "qx", "qy", "qz" } do
		expect.eq(b.bodies.baton[f], a.bodies.baton[f], f)
	end
	expect.eq(a.blast, nil)
	expect.eq(a.shieldHit, nil)
end)

test("special.law: at half gravity the same throw flies about twice as far", function()
	local g = tw.flight.tune.g
	local _, a = thrown(nil, {})
	local _, b = thrown({ law = { g = g / 2, drag = 1 } }, {})
	local ratio = b.firstContact.y / a.firstContact.y
	expect.truthy(ratio > 1.5 and ratio < 2.1, "carry ratio " .. ratio)
	expect.eq(b.completion, "rest")
end)

test("special.baton: twice as long, twice the mass, and only the one thrown", function()
	local w = world.new { surface = "grass", special = { baton = 2 },
		pieces = { { id = "baton1", kind = "baton", x = 2, y = 2 } } }
	local b = world.launchBaton(w, 0, 0, 0, 20, 8, 3, 0, "baton2")
	local old = w.byId.baton1
	expect.near(b.hl + b.r, 2 * (old.hl + old.r), 1e-9, "length")
	expect.near(b.m, 2 * old.m, 1e-9, "mass")
	world.run(w)
	expect.eq(world.completion(w), "rest")
	expect.truthy(b.z > 0 and b.z < 0.1, "it lies on the ground")
end)

test("special.boxes: a box stands in the way, in both frames", function()
	local box = { id = "boulder", kind = "rock", x = 0.4, y = 3, z = 0.7, hx = 0.6, hy = 0.2, hz = 0.7 }
	local _, open = thrown(nil, {})
	local w, r = thrown({ boxes = { box } }, {})
	expect.eq(r.firstHit and r.firstHit.with, "boulder")
	expect.truthy(r.bodies.baton.y < open.bodies.baton.y - 0.5, "it stopped the baton: " .. r.bodies.baton.y .. " " .. open.bodies.baton.y)
	expect.eq(w.byId.boulder.static, true)
	local far = world.new { surface = "grass", side = "B", special = { boxes = { box } } }
	expect.near(far.byId.boulder.x, -0.4, 1e-12)
	expect.near(far.byId.boulder.y, 5, 1e-12)
end)

test("special.shield: the baton stops dead, the kubb stands where it was", function()
	local at = { kubb("k", 0, 5), kubb("far", 0, 5.4) }
	local _, plain = thrown(nil, at, 8.2, 12)
	expect.truthy(has(plain.toppled, "k"), "the throw topples it unshielded")
	local _, r = thrown({ shield = "k" }, at, 8.2, 12)
	expect.truthy(r.shieldHit, "the shield was hit")
	expect.eq(r.shieldHit.id, "k")
	expect.eq(#r.toppled, 0)
	expect.near(r.bodies.k.x, 0, 1e-9)
	expect.near(r.bodies.k.y, 5, 1e-9)
	expect.truthy(r.bodies.baton.y > 4.5 and r.bodies.baton.y < 5, "it dropped in front: " .. r.bodies.baton.y)
	expect.eq(r.completion, "rest")
end)

test("special.shield: a throw that misses leaves it", function()
	local _, r = thrown({ shield = "k" }, { kubb("k", 2, 5) })
	expect.eq(r.shieldHit, nil)
end)

test("special.blast: near kubbs go over away from it, far ones stand", function()
	local _, bare = thrown(nil, {})
	local x, y = bare.bodies.baton.x, bare.bodies.baton.y
	local pieces = { kubb("near", x + 0.3, y), kubb("far", x - 0.9, y), kubb("king", x, y + 0.75, "king") }
	local _, r = thrown({ blast = { r = 0.5, push = 2 } }, pieces)
	expect.truthy(r.blast, "it went off")
	expect.near(r.blast.x, x, 0.02)
	expect.near(r.blast.y, y, 0.02)
	expect.truthy(has(r.toppled, "near"), "near")
	expect.truthy(r.bodies.near.x > x + 0.3, "away from it")
	expect.eq(has(r.toppled, "far"), false)
	expect.eq(r.kingToppled, false)
	expect.eq(r.completion, "rest")
	expect.truthy(r.time > r.blast.t)
end)

test("special.blast: it goes off once, with nothing near it too", function()
	local w, r = thrown({ blast = { r = 0.5, push = 2 } }, {})
	expect.truthy(r.blast)
	expect.eq(world.completion(w), "rest")
	local again = world.result(w)
	expect.eq(again.blast.t, r.blast.t)
end)

test("special.blast: a playback plays the throw through it", function()
	import "core/playback"
	local _, bare = thrown(nil, {})
	local x, y = bare.bodies.baton.x, bare.bodies.baton.y
	local w = world.new { surface = "grass", special = { blast = { r = 0.5, push = 2 } }, pieces = { kubb("near", x, y + 0.3) } }
	world.launchBaton(w, 0, 0, 0, 20, 8, 3, 0)
	local pb = tw.playback.new(w, 0.02)
	tw.playback.advance(pb, 1e9, os.clock)
	expect.eq(pb.completion, "rest")
	expect.truthy(world.result(w).blast)
	expect.truthy(pb.frames * pb.frameDt > w.blast.t)
end)

test("special: the computer goes round a box and leaves a shielded kubb alone", function()
	import "core/match"
	import "core/autothrow"
	local m = tw.match.new { teams = { A = { name = "A", players = { { name = "a", cpu = true, level = "club" } } },
		B = { name = "B", players = { { name = "b" } } } } }
	local s = tw.match.setup(m)
	local r = tw.autothrow.rng(1)
	local plain = tw.cpu.decide(s, r, "club").intent
	local at = m.game.kubbs[plain.on].pose
	s.special = { shield = plain.on }
	expect.truthy(tw.cpu.decide(s, r, "club").intent.on ~= plain.on, "another kubb")
	expect.eq(tw.cpu.decide(s, r, "beginner").intent.on, plain.on)
	s.special = { boxes = { { id = "boulder", kind = "rock", x = at.x, y = at.y - 0.6, z = 0.22, hx = 0.25, hy = 0.25, hz = 0.22 } } }
	local it = tw.cpu.decide(s, r, "club").intent
	local dx, dy = it.tx - it.stance.x, it.ty - it.stance.y
	local u = (at.y - 0.6 - it.stance.y) / dy
	expect.truthy(it.on ~= plain.on or math.abs(it.stance.x + u * dx - at.x) > 0.4, "round it")
end)
