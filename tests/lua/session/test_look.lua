-- How the game looks, served (docs/SESSION.md "Look", since 1.13.12): look.doc is the
-- bundled look, look.make lays a part over it and hashes it, look.apply takes a served look
-- strictly or not at all, and wood.palette, wood.sets and wood.piece answer with it.
-- tests/node/look.test.mjs plays golden matches under a served look and finds every hash.
import "session/api"
import "session/json"
import "core/wood"
import "core/palette"
local json = tw.web.json

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end

-- a served look made by the engine itself from a part
local function made(over)
	local r = call("look.make", { over = over })
	expect.truthy(r.ok, r.why)
	return r.look
end

local function back() expect.truthy(call("look.apply", {}).ok) end

test("look.doc: the bundled look, every scene and set, hashed", function()
	local d = call("look.doc")
	expect.eq(d.format, 1)
	expect.truthy(d.hash:match("^%x%x%x%x%x%x%x%x$"), "hash")
	for id in pairs(tw.palette.scenes) do expect.truthy(d.scenes[id], "scene " .. id) end
	for id in pairs(tw.wood.sets) do expect.truthy(d.sets[id], "set " .. id) end
	expect.eq(d.scenes.day.ground.pitch, 0x5fa43c)
	expect.eq(d.sets.usa.head, 0x1f3a7a)
	expect.eq(d.pieces.wood, tw.wood.WOOD)
	expect.eq(d.pieces.neon.team.B, tw.wood.neon.team.B)
	-- the bundled look made from nothing is the same look, hash and all
	expect.eq(json.encode(made({})), json.encode(d))
	-- and it is taken as served, changing nothing
	local r = call("look.apply", { look = json.encode(d) })
	expect.truthy(r.ok, r.why)
	expect.eq(r.hash, d.hash)
	back()
end)

test("look.doc: every bundled detail and emblem is one the renderers draw", function()
	for id, s in pairs(tw.wood.sets) do
		expect.truthy(tw.web.look.DETAILS[s.detail], id .. " detail")
		expect.truthy(tw.web.look.EMBLEMS[s.emblem], id .. " emblem")
	end
end)

test("look.apply: wood.palette, wood.sets and wood.piece answer with the served look", function()
	local before = call("look.doc").hash
	local l = made {
		scenes = { day = { ground = { pitch = 0x123456 } }, neon = { ground = { pitchAlpha = 0.5 } } },
		sets = { usa = { head = 0x00ff00, bands = { { 0.5, 1, 0x00ff00 } }, detail = "wave", emblem = "northstar" } },
		pieces = { wood = 0x111111, crown = 0x222222, neon = { team = { B = 0x333333 } } },
	}
	expect.truthy(l.hash ~= before, "a new hash")
	local r = call("look.apply", { look = l })
	expect.truthy(r.ok, r.why)
	expect.truthy(r.served)
	expect.eq(r.hash, l.hash)
	expect.eq(call("look.doc").hash, l.hash, "look.doc is the look in force")
	expect.eq(call("wood.palette", { scene = "day" }).palette.ground.pitch, 0x123456)
	expect.eq(call("wood.palette", { scene = "day" }).palette.ground.rough, 0x3f7a2a, "the rest kept")
	expect.eq(call("wood.palette", { scene = "neon" }).palette.ground.pitchAlpha, 0.5)
	local s = call("wood.sets")
	expect.eq(s.sets.usa.head, 0x00ff00)
	expect.eq(#s.sets.usa.bands, 1)
	expect.eq(s.sets.usa.detail, "wave")
	expect.eq(s.sets.sweden.head, 0x006aa7, "another set kept")
	local king = call("wood.piece", { kind = "king", set = "classic", look = "day" })
	expect.eq(king.paint.sides.base, 0x111111, "bare wood")
	expect.eq(king.paint.top.base, 0x222222, "the crown")
	local neonB = call("wood.piece", { kind = "kubb", set = "classic", look = "neon", team = "B" })
	expect.eq(neonB.paint.sides.rects[1][5], 0x333333, "Techno's B edge")
	-- back to the bundled look
	local b = call("look.apply", { look = json.null })
	expect.truthy(b.ok)
	expect.eq(b.served, false)
	expect.eq(b.hash, before)
	expect.eq(call("wood.palette", { scene = "day" }).palette.ground.pitch, 0x5fa43c)
	expect.eq(call("wood.sets").sets.usa.head, 0x1f3a7a)
	expect.eq(call("wood.piece", { kind = "king", set = "classic", look = "day" }).paint.sides.base, 0xdcb47e)
end)

test("look.apply: anything invalid keeps the look in force whole", function()
	local good = made { scenes = { day = { ground = { pitch = 0x010203 } } } }
	expect.truthy(call("look.apply", { look = good }).ok)
	local function rehash(l)
		local body = {}
		for k, v in pairs(l) do if k ~= "hash" then body[k] = v end end
		-- the engine's own hash of the look as sent: look.make of the same part would
		-- refuse it, so hash by hand as a server could
		l.hash = tw.web.fnv(json.encode(body))
		return l
	end
	local function with(edit)
		local l = json.decode(json.encode(made {}))
		edit(l)
		return rehash(l)
	end
	local bad = {
		["an unknown scene"] = with(function(l) l.scenes.forest = l.scenes.day end),
		["an unknown set"] = with(function(l) l.sets.classic = l.sets.usa end),
		["an unknown key"] = with(function(l) l.scenes.day.ground.glitter = 0xffffff end),
		["a top-level field"] = with(function(l) l.shapes = {} end),
		["a colour too big"] = with(function(l) l.scenes.day.ground.pitch = 0x1000000 end),
		["a negative colour"] = with(function(l) l.pieces.wood = -1 end),
		["a colour as text"] = with(function(l) l.scenes.day.ink = "#ffffff" end),
		["a float colour"] = with(function(l) l.scenes.day.ink = 0.5 end),
		["an alpha over 1"] = with(function(l) l.scenes.neon.ground.pitchAlpha = 1.5 end),
		["a flag changed"] = with(function(l) l.scenes.bw.ground.mono = false end),
		["gridEvery changed"] = with(function(l) l.scenes.neon.ground.gridEvery = 2 end),
		["a detail no renderer draws"] = with(function(l) l.sets.usa.detail = "stripes" end),
		["an emblem no renderer draws"] = with(function(l) l.sets.usa.emblem = "moon" end),
		["a band out of range"] = with(function(l) l.sets.usa.bands[1] = { 0.5, 1.2, 0xffffff } end),
		["a band backwards"] = with(function(l) l.sets.usa.bands[1] = { 0.9, 0.5, 0xffffff } end),
		["no bands"] = with(function(l) l.sets.usa.bands = {} end),
		["too many bands"] = with(function(l)
			local bs = {}
			for i = 1, 9 do bs[i] = { 0, 1, 0 } end
			l.sets.usa.bands = bs
		end),
		["another format"] = with(function(l) l.format = 2 end),
		["a scene that is a list"] = with(function(l) l.scenes.day = { 1, 2 } end),
	}
	local wrongHash = json.decode(json.encode(made {}))
	wrongHash.scenes.day.ground.pitch = 0x000001
	bad["a hash that does not match"] = wrongHash
	bad["no hash"] = (function() local l = made {}; l.hash = nil; return l end)()
	bad["not JSON"] = "{ nope"
	bad["too long"] = string.rep(" ", tw.web.look.TEXT_MAX + 1) .. "{}"
	for why, l in pairs(bad) do
		local r = call("look.apply", { look = l })
		expect.eq(r.ok, false, why)
		expect.truthy(type(r.why) == "string", why)
		expect.eq(r.hash, good.hash, why .. ": the look in force stays")
		expect.eq(call("look.check", { look = l }).ok, false, why)
	end
	expect.eq(call("wood.palette", { scene = "day" }).palette.ground.pitch, 0x010203)
	back()
end)

test("look.make: refuses what look.apply would, and a part that carries a hash", function()
	for _, over in ipairs {
		{ scenes = { forest = {} } },
		{ sets = { usa = { head = "red" } } },
		{ pieces = { shape = 1 } },
		{ hash = "00000000" },
		{ scenes = { day = { ground = { pitch = 2 ^ 24 } } } },
	} do
		local r = call("look.make", { over = over })
		expect.eq(r.ok, false, json.encode(over))
	end
	-- the look in force is untouched by make
	expect.eq(call("look.doc").scenes.day.ground.pitch, 0x5fa43c)
end)

-- 1.13.13: the web's scene colours are in the look, a list of colours is served whole, and
-- a look that leaves a field line unreadable on its pitch is refused whole.
test("look.apply: the scenes' skies, scenery and lists of colours", function()
	local d = call("look.doc")
	expect.eq(d.scenes.night.sky.mid, 0x081127)
	expect.eq(d.scenes.neon.scenery.arena.ridgeFill, 0x020308)
	expect.truthy(json.isArray(d.scenes.night.scenery.star), "a list stays a list")
	local l = made { scenes = {
		night = { sky = { mid = 0x112233 }, scenery = { star = { 1, 2, 3, 4 } }, baton = { shadeAlpha = 0.5 } },
		neon = { team = { A = { dim = 0x445566 } }, scenery = { arena = { trails = { 5, 6, 7, 8 } } } },
		tournament = { scenery = { tent = { roof = { 0x010101, 0x020202 } } } },
	} }
	local r = call("look.apply", { look = json.encode(l) })
	expect.truthy(r.ok, r.why)
	local night = call("wood.palette", { scene = "night" }).palette
	expect.eq(night.sky.mid, 0x112233)
	expect.eq(night.sky.low, 0x16264a, "a key left out keeps the bundled value")
	expect.eq(night.scenery.star[3], 3)
	expect.eq(night.baton.shadeAlpha, 0.5)
	local neon = call("wood.palette", { scene = "neon" }).palette
	expect.eq(neon.team.A.dim, 0x445566)
	expect.eq(neon.team.A.lit, 0xffc94a)
	expect.eq(neon.scenery.arena.trails[4], 8)
	back()
	expect.eq(call("wood.palette", { scene = "night" }).palette.sky.mid, 0x081127)
	for why, over in pairs {
		["a list too short"] = { scenes = { night = { scenery = { star = { 1, 2, 3 } } } } },
		["a list too long"] = { scenes = { night = { scenery = { dust = { 1, 2, 3, 4, 5 } } } } },
		["a list of text"] = { scenes = { beach = { scenery = { umbrella = { "red", 1, 2, 3 } } } } },
		["a list as an object"] = { scenes = { beach = { scenery = { puff = { a = 1 } } } } },
		["a colour as a list"] = { scenes = { night = { sky = { mid = { 1 } } } } },
		["an alpha over 1"] = { scenes = { day = { scenery = { shadowAlpha = 2 } } } },
		["a scenery key no scene has"] = { scenes = { day = { scenery = { swing = 1 } } } },
		["day's lines on the pitch"] = { scenes = { day = { ground = { line = 0x5fa43c } } } },
		["Tournament's lines on its stripes"] = { scenes = { tournament = { ground = { stripe = 0xf0f0f0 } } } },
		["Mars's lines under its kept 2.8"] = { scenes = { mars = { ground = { line = 0xd08a6a } } } },
		["Techno's lines on its floor"] = { scenes = { neon = { ground = { line = 0x0a1a22 } } } },
		["Snow's lines on the snow"] = { scenes = { snow = { ground = { line = 0xc0d0e0 } } } },
	} do
		expect.eq(call("look.make", { over = over }).ok, false, why)
	end
	-- the line rule is the served look's, whole: a pitch recoloured with lines that still
	-- read is taken, and the same pitch with the lines it had refused
	expect.truthy(call("look.make", { over = { scenes = { day = { ground = { pitch = 0x203020 } } } } }).ok)
	local faint = call("look.make", { over = { scenes = { day = { ground = { pitch = 0xf0f0f0 } } } } })
	expect.eq(faint.ok, false)
	expect.truthy(faint.why:find("day's lines"), faint.why)
	-- and a served look that breaks it (hashed by a server, not made) keeps the look in force
	local before = call("look.doc").hash
	local l2 = json.decode(json.encode(made {}))
	l2.scenes.beach.ground.line = l2.scenes.beach.ground.pitch
	local body = {}
	for k, v in pairs(l2) do if k ~= "hash" then body[k] = v end end
	l2.hash = tw.web.fnv(json.encode(body))
	local r2 = call("look.apply", { look = l2 })
	expect.eq(r2.ok, false)
	expect.truthy(r2.why:find("beach's lines"), r2.why)
	expect.eq(r2.hash, before)
	expect.eq(call("look.check", { look = l2 }).ok, false)
end)

test("look.check: answers without changing the look", function()
	local l = made { pieces = { marsWood = 0x445566 } }
	local r = call("look.check", { look = json.encode(l) })
	expect.truthy(r.ok, r.why)
	expect.eq(r.hash, l.hash)
	expect.eq(call("wood.piece", { kind = "baton", set = "classic", look = "mars" }).paint.sides.base, tw.wood.MARS_WOOD)
	expect.eq(tw.wood.MARS_WOOD, 0xe2c9a0)
end)

test("look.apply: the physics' tables and a scene's surfaces and sets do not change", function()
	local function snap()
		return json.encode { body = tw.body.kinds, tune = tw.body.tune, scenes = tw.scenes.list, surfaces = tw.scenes.SURFACES,
			sets = tw.scenes.SETS }
	end
	local before = snap()
	local l = made {
		scenes = { beach = { ground = { pitch = 0 } }, mars = { wood = { top = 0 } } },
		sets = { nasa = { bands = { { 0, 1, 0 } } } },
		pieces = { night = { baton = 0 } },
	}
	expect.truthy(call("look.apply", { look = l }).ok)
	expect.eq(snap(), before)
	back()
end)

test("engineVersion lists servedLook", function()
	local has = false
	for _, f in ipairs(call("engineVersion").features) do if f == "servedLook" then has = true end end
	expect.truthy(has)
end)
