-- A pitch's tag (3.0.2; docs/PITCH.md "The pitch and the game", docs/NAMES.md section 14):
-- setPitch writes it once to the top-level `pitchTag`, pitchOf reads it, setOptions never
-- touches it, a bad one is dropped, and a 2.0 app's own reducers (engine 1.13.10's lobby,
-- tests/fixtures/lobby-1.13.10/lobby.lua, `git show v1.13.10:pitch/lobby.lua` unedited) keep
-- it. A player's tag never enters the document, the lineup or a match.
import "session/api"
import "session/json"
local json, NULL = tw.web.json, tw.web.json.null
local lobby = tw.shared.lobby

-- 1.13.10's lobby, loaded beside this engine's. It stores itself on tw.shared.lobby, so the
-- current one is put back after.
local function oldLobby()
	local now = tw.shared.lobby
	local chunk = assert(loadfile("tests/fixtures/lobby-1.13.10/lobby.lua"))
	local ok, err = pcall(chunk)
	assert(ok, err)
	local old = tw.shared.lobby
	tw.shared.lobby = now
	assert(old ~= now)
	return old
end
local old = oldLobby()

local function wire(doc) return json.decode(json.encode(doc), true) end

local function pitch(name, args)
	local out = json.decode(kubbCall("pitch." .. name, json.encode(args)), true)
	if out.error then error("pitch." .. name .. ": " .. out.error, 2) end
	local v = out.value
	if rawequal(v, NULL) then return nil end
	return v
end

local TAG = "#K7QM3RXT"

test("setPitch writes a tag in its one form; pitchOf reads it", function()
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	expect.eq(pitch("pitchOf", { doc = doc }).tag, NULL, "none yet")
	doc = wire(pitch("setPitch", { doc = doc, pitch = { tag = "k7qm3rxt" } }))
	expect.eq(doc.pitchTag, TAG, "without the # and in lower case: kept as #K7QM3RXT")
	expect.eq(pitch("pitchOf", { doc = doc }).tag, TAG)
	expect.eq(pitch("setPitch", { doc = doc, pitch = { tag = TAG } }), nil, "the same tag: nothing")
end)

test("a tag never changes once written", function()
	local doc = wire(lobby.setPitch(lobby.joinTeam(nil, "host", "A"), { tag = TAG }))
	expect.eq(pitch("setPitch", { doc = doc, pitch = { tag = "#23456789" } }), nil, "another tag is ignored")
	local d2 = wire(pitch("setPitch", { doc = doc, pitch = { tag = "#23456789", open = true } }))
	expect.eq(d2.pitchTag, TAG, "the rest of the call is taken, the tag kept")
	expect.eq(d2.open, true)
end)

test("a bad tag is dropped, not kept", function()
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	for _, bad in ipairs { "#K7QM3RX", "#K7QM3RXTT", "#K7QM3RX0", "#K7QM3RXI", "#K7QM3RXO", "#K7QM3RXU",
		"#K7QM3RXL", "#K7QM3RX1", " #K7QM3RXT", "##K7QM3RXT", "#K7QM 3RX", "#K7QM3RXÉ", "", 12345678, true } do
		expect.eq(pitch("setPitch", { doc = doc, pitch = { tag = bad } }), nil, tostring(bad))
	end
	-- a bad one beside good fields: the fields taken, the tag not
	local d2 = wire(pitch("setPitch", { doc = doc, pitch = { tag = "#BADTAG!!", scene = "snow" } }))
	expect.eq(d2.pitchTag, nil)
	expect.eq(d2.settings.scene, "snow")
	-- a bad one already in a document (anyone may write one) reads as none, and a good one
	-- replaces it
	d2.pitchTag = "#NOT-A-TAG"
	expect.eq(pitch("pitchOf", { doc = d2 }).tag, NULL)
	expect.eq(wire(pitch("setPitch", { doc = d2, pitch = { tag = TAG } })).pitchTag, TAG)
end)

test("only setPitch writes it: setOptions and the other reducers keep it", function()
	local doc = wire(lobby.setPitch(lobby.joinTeam(nil, "host", "A"), { tag = TAG, name = "Our Back Yard" }))
	expect.eq(lobby.setOptions(doc, { tag = "#23456789", pitchTag = "#23456789" }), nil, "setOptions takes no tag")
	doc = wire(lobby.setOptions(doc, { raising = "auto", pitchTag = "#23456789" }))
	expect.eq(doc.pitchTag, TAG)
	doc = wire(lobby.joinTeam(doc, "guest", "B"))
	doc = wire(lobby.addComputer(doc, "B", "club", 3))
	expect.eq(doc.pitchTag, TAG)
	expect.eq(pitch("pitchOf", { doc = doc }).tag, TAG)
end)

test("a 2.0 app's engine 1.13.10 keeps a 3.0 pitch's tag", function()
	local doc = wire(lobby.setPitch(lobby.joinTeam(nil, "host", "A"),
		{ scene = "night", open = true, name = "Our Back Yard", tag = TAG }))
	-- the 2.0 app joins, switches who can join and sets its options with its own reducers
	doc = wire(old.joinTeam(doc, "guest", "B"))
	expect.eq(doc.teams.B[1], "guest")
	doc = wire(old.setAccess(doc, false))
	doc = wire(old.setOptions(doc, { raising = "auto", wind = "light" }))
	expect.eq(doc.pitchTag, TAG, "kept through 1.13's writes")
	expect.eq(old.lobbyOf(doc).pitchTag, TAG, "and its lobbyOf")
	expect.eq(pitch("pitchOf", { doc = doc }).tag, TAG)
	expect.eq(pitch("pitchOf", { doc = doc }).name, "Our Back Yard")
end)

test("a player's tag stays out of the lineup and the match", function()
	local doc = wire(lobby.joinTeam(lobby.joinTeam(nil, "host", "A"), "guest", "B"))
	local plain = { { id = "host", me = { name = "Ada" } }, { id = "guest", me = { name = "Bo" } } }
	local tagged = { { id = "host", me = { name = "Ada", tag = TAG } }, { id = "guest", me = { name = "Bo" } } }
	local a, b = lobby.lineup(doc, plain), lobby.lineup(doc, tagged)
	expect.eq(json.encode(b), json.encode(a), "the lineup is the same with a card's tag in `me`")
	local start = { year = 2026, month = 12, day = 10, hour = 12, min = 0 }
	expect.eq(json.encode(lobby.matchOptions(doc, b, 5, start)), json.encode(lobby.matchOptions(doc, a, 5, start)))
end)

test("constants name the tag's place", function()
	local at = {}
	for _, f in ipairs(pitch("constants", {}).PITCH_FIELDS) do at[f.key] = f.at end
	expect.eq(at.tag, "pitchTag")
	expect.eq(at.name, "pitchName")
end)
