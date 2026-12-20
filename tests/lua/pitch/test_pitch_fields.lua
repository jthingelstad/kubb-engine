-- The pitch and the game (3.0; docs/PITCH.md "The pitch and the game"): a pitch's scene,
-- who can join and its name are set when it is made (setPitch) and read with pitchOf;
-- setOptions takes the game's options only. The fields stay where engine 1.13 reads them.
import "session/api"
import "session/json"
local json, NULL = tw.web.json, tw.web.json.null
local lobby = tw.shared.lobby

local function wire(doc) return json.decode(json.encode(doc), true) end

local function pitch(name, args)
	local out = json.decode(kubbCall("pitch." .. name, json.encode(args)), true)
	local v = out.value
	if rawequal(v, NULL) then return nil end
	return v
end

local NAME = tw.shared.api.calls.name { scene = "snow", seed = 7 }.name

test("setOptions no longer takes a scene; the document's scene is kept", function()
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	expect.eq(lobby.setOptions(doc, { scene = "night" }), nil, "a scene alone changes nothing")
	doc = wire(lobby.setPitch(doc, { scene = "night" }))
	doc = wire(lobby.setOptions(doc, { scene = "beach", wind = "light", togo = "on" }))
	expect.eq(doc.settings.scene, "night", "the pitch's scene stays")
	expect.eq(doc.settings.togo, "on")
	expect.eq(doc.options.wind, "light")
	expect.eq(lobby.optionsOf(doc).scene, "night", "optionsOf still reads it")
end)

test("setPitch writes the pitch's fields where 1.13 reads them", function()
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	doc.house = { level = "club" }
	doc.extra = { kept = true }
	doc = wire(pitch("setPitch", { doc = doc, pitch = { scene = "snow", open = true, name = NAME } }))
	expect.eq(doc.settings.scene, "snow")
	expect.eq(doc.open, true)
	expect.eq(doc.pitchName, NAME)
	expect.eq(doc.extra.kept, true, "unknown top-level keys survive")
	-- the scene holds the surface and the set to its own, as a scene always has
	local all = lobby.optionsOf(doc)
	expect.eq(doc.options.surface, all.surface)
	expect.eq(doc.options.set, all.set)
	local p = pitch("pitchOf", { doc = doc })
	expect.eq(p.scene, "snow"); expect.eq(p.open, true); expect.eq(p.name, NAME); expect.eq(p.house, "club")
	-- nothing changes: null
	expect.eq(pitch("setPitch", { doc = doc, pitch = { scene = "snow", open = true, name = NAME } }), nil)
	-- invalid values are ignored, valid ones in the same call taken
	expect.eq(pitch("setPitch", { doc = doc, pitch = { scene = "moon", open = "yes", name = "Typed Name!" } }), nil)
	local d2 = wire(pitch("setPitch", { doc = doc, pitch = { scene = "moon", open = false } }))
	expect.eq(d2.open, false); expect.eq(d2.settings.scene, "snow")
	expect.eq(pitch("setPitch", { doc = doc, pitch = { scene = "minnesota" } }), nil, "a retired scene")
end)

test("pitchOf: defaults, a typed name and a fresh pitch", function()
	local p = pitch("pitchOf", { doc = NULL })
	expect.eq(p.scene, "day"); expect.eq(p.open, false); expect.eq(p.name, NULL); expect.eq(p.house, NULL)
	local typed = { v = 1, teams = { A = {}, B = {} }, pitchName = "Anything I Like!", settings = { scene = "dusk" } }
	p = pitch("pitchOf", { doc = typed })
	expect.eq(p.name, NULL, "a name the engine does not take is not shown")
	typed.pitchName = "Anything I Like"
	expect.eq(pitch("pitchOf", { doc = typed }).name, "Anything I Like", "a typed name (3.0.1) is shown")
	expect.eq(p.scene, "dusk", "a well formed id a newer engine wrote, as written")
end)

test("the lobby's other writes keep what setPitch wrote", function()
	-- (an older engine's keep it too: test_settings proves `settings` and unknown
	-- top-level keys survive 0.8.2's own reducers)
	local doc = wire(lobby.setPitch(lobby.joinTeam(nil, "host", "A"), { scene = "beach", open = true, name = NAME }))
	doc = wire(lobby.joinTeam(doc, "guest", "B"))
	doc = wire(lobby.setOptions(doc, { raising = "auto" }))
	expect.eq(doc.settings.scene, "beach"); expect.eq(doc.open, true); expect.eq(doc.pitchName, NAME)
end)

test("constants name the pitch's fields and the game's options", function()
	local c = pitch("constants", {})
	local at = {}
	for _, f in ipairs(c.PITCH_FIELDS) do at[f.key] = f.at end
	expect.eq(at.scene, "settings.scene"); expect.eq(at.open, "open"); expect.eq(at.name, "pitchName")
	expect.eq(at.pin, NULL, "the PIN is not in the document")
	expect.eq(json.encode(c.GAME_OPTIONS), '["opening","raising","togo","stacking","computer","wind","surface","set"]')
	expect.eq(pitch("features", {}).pitchFixed, true)
end)
