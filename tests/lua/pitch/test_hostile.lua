-- Hostile names (1.4.2): a member's `me.name` comes from another player. cleanName (and so
-- lineup) treats a string that is not UTF-8 as no name (it raised an error before), and
-- leaves out the control, bidirectional and zero-width characters no one types as a name.
-- Everything else is as the JavaScript wrote it: the frozen vectors (typed names such as
-- "Hanna" and "  Jo   Ann  ") still pass unchanged, so a typed name is still a name here.
import "session/api"
import "session/json"
import "pitch/lobby"
local json, NULL, object = tw.web.json, tw.web.json.null, tw.web.json.object
local lobby = tw.shared.lobby

local function pitch(name, text)
	local out = json.decode(kubbCall("pitch." .. name, text), true)
	if out.error then error("pitch." .. name .. ": " .. out.error, 2) end
	return out.value
end

test("hostile names: a string that is not UTF-8 is no name, never an error", function()
	for _, s in ipairs { "\xff", "Ann\xc3", "\xed\xa0\x80", "\xf4\x90\x80\x80", "\xc0\xaf", "ok\x80ok" } do
		expect.eq(lobby.cleanName(s), "", "no name")
		expect.eq(pitch("cleanName", '{"name":"' .. s .. '"}'), "", "through kubbCall")
	end
	-- a lone surrogate from JSON's escape is not UTF-8 either
	expect.eq(pitch("cleanName", '{"name":"a\\ud800b"}'), "", "a lone surrogate")
	-- a pair is a character
	expect.eq(pitch("cleanName", '{"name":"\\ud83d\\ude42"}'), "\u{1F642}", "a pair")
end)

test("hostile names: control, bidirectional and zero-width characters are left out", function()
	expect.eq(lobby.cleanName("\u{202E}nimda"), "nimda", "a right-to-left override")
	expect.eq(lobby.cleanName("A\u{2066}B\u{2069}C"), "ABC", "isolates")
	expect.eq(lobby.cleanName("Z\u{200B}o\u{2060}e\u{200E}\u{200F}"), "Zoe", "zero-width space, word joiner, marks")
	expect.eq(lobby.cleanName("a\0b\1c\x7f\u{85}d"), "abcd", "C0 and C1 controls")
	expect.eq(lobby.cleanName("\tTab\nName"), "Tab Name", "white space as before")
	expect.eq(lobby.cleanName("\u{1F469}\u{200D}\u{1F4BB}"), "\u{1F469}\u{200D}\u{1F4BB}", "the zero-width joiner stays")
	expect.eq(lobby.cleanName("<b>Ann</b>"), "<b>Ann</b>", "markup is text: a client escapes it")
	expect.eq(lobby.cleanName("\u{202E}\u{202E}"), "", "nothing left")
end)

test("hostile names: lineup gives a member whose name is nothing the default", function()
	local doc = lobby.joinTeam(lobby.lobbyOf(object {}), "m1", "A")
	doc = lobby.joinTeam(doc, "m2", "A")
	local lu = lobby.lineup(doc, {
		object { id = "m1", me = object { name = "\xff\xfe", level = "club" } },
		object { id = "m2", me = object { name = "\u{202E}", level = "club" } },
	})
	expect.eq(lu.players.A[1].name, "Player 1", "invalid UTF-8")
	expect.eq(lu.players.A[2].name, "Player 2", "only an override")
end)
