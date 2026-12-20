-- Kubb Stacking on a shared pitch (3.3.0): the document's top-level `stacking`, its
-- MATCH_OPTIONS row, and the match it starts.
import "session/api"
import "session/json"
local json = tw.web.json
local lobby = tw.shared.lobby
local function wire(doc) return json.decode(json.encode(doc), true) end
local START = { year = 2026, month = 12, day = 20, hour = 14, min = 0 }

local function pitchWith(stacking)
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	doc = wire(lobby.joinTeam(doc, "guest", "B"))
	if stacking then doc = wire(lobby.setOptions(doc, { stacking = stacking }) or doc) end
	return doc
end

local MEMBERS = { { id = "host", me = { name = "Ada" } }, { id = "guest", me = { name = "Bo" } } }
local function lineup(doc) return lobby.lineup(doc, MEMBERS) end

test("stacking is a game option: top-level `stacking` on, absent off, in the options card", function()
	local doc = pitchWith(nil)
	expect.eq(doc.stacking, nil)
	expect.eq(lobby.optionsOf(doc).stacking, "off")
	doc = pitchWith("on")
	expect.eq(doc.stacking, "on")
	expect.eq(doc.settings, nil, "not in settings: a 3.2 engine writes settings back with only its keys")
	expect.eq(lobby.optionsOf(doc).stacking, "on")
	expect.eq(lobby.setOptions(doc, { stacking = "tall" }), nil, "an unknown value changes nothing")
	expect.eq(lobby.setOptions(doc, { stacking = "on" }), nil, "the same value changes nothing")
	local off = wire(lobby.setOptions(doc, { stacking = "off" }))
	expect.eq(off.stacking, nil, "off leaves the key out")
	-- another option set keeps it; a value it does not take reads as off
	local scened = wire(lobby.setOptions(doc, { togo = "on" }))
	expect.eq(scened.stacking, "on")
	expect.eq(lobby.optionsOf { v = 1, teams = { A = {}, B = {} }, stacking = "tall" }.stacking, "off")
	expect.eq(lobby.optionsOf { v = 1, teams = { A = {}, B = {} }, settings = { stacking = "on" } }.stacking, "off",
		"settings.stacking is no one's")
	local row
	for _, r in ipairs(lobby.MATCH_OPTIONS) do if r[1] == "stacking" then row = r end end
	expect.eq(row[2], "Kubb Stacking")
	expect.eq(lobby.optionLabel("stacking", "on"), "On")
end)

test("a pitch with stacking on starts a stacking match; off or absent, the match it always did", function()
	local doc = pitchWith("on")
	local lu = lineup(doc)
	expect.eq(lobby.startCheck(lu.players, MEMBERS, "host", false, doc).why, nil, "nothing about stacking refuses START")
	local o = lobby.matchOptions(doc, lu, 3, START)
	expect.eq(o.stacking, "on")
	o.mode = "match"
	tw.web.session.useTune("pointer")
	expect.eq(tw.web.session.new(o).opts.stacking, true)
	for _, v in ipairs { false, "off" } do
		local plain = pitchWith(v or nil)
		local mo = lobby.matchOptions(plain, lineup(plain), 3, START)
		expect.eq(mo.stacking, nil)
		mo.mode = "match"
		expect.eq(tw.web.session.new(mo).opts.stacking, nil)
	end
end)
