-- Typed names (3.0.1, docs/NAMES.md section 13): core/typednames, names.typed,
-- names.typedRules, names.fallback's typed branch, pitch.checkName's typed, and the checks
-- that now take a typed player's or pitch's name (namecheck, the lobby's pitch name).
import "session/api"
import "session/json"
import "core/typednames"
import "core/namegen"
import "core/pitchnames"
local json, T = tw.web.json, tw.typednames

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end
local function refused(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	return type(out) == "table" and out.error
end

test("typed names: what passes", function()
	for _, s in ipairs {
		"Ann", "Zoë", "Jo Ann", "O'Brien", "Mary-Kate", "Sam & Max", "J.R. Smith", "Bob Jr.", "St. Paul Kubb",
		"Team 2026", "Kubb Queen", "Lars Ølstad", "Nguyễn Văn An", "Ægir", "Łukasz", "Ññññ", "Abc",
		"Mighty Maple", "Twenty Four Characters!!", -- the last is refused below: "!"
	} do
		if not s:find("!") then
			local ok, why = T.check("player", s)
			expect.truthy(ok, s .. ": " .. tostring(why))
			expect.truthy(T.check("pitch", s), s)
		end
	end
	expect.truthy(T.check("player", ("a"):rep(24)), "24 is the most")
	expect.truthy(T.check("player", ("é"):rep(24)), "24 characters, not bytes")
end)

test("typed names: what is refused, and why", function()
	for _, c in ipairs {
		{ 5, "text" }, { "a\xffb", "text" },
		{ " Ann", "clean" }, { "Ann ", "clean" }, { "Jo  Ann", "clean" }, { "O\u{2019}Brien", "clean" }, { "Jo\tAnn", "clean" },
		{ "Al", "short" }, { "", "short" }, { ("a"):rep(25), "long" },
		{ "ann@home", "handle" }, { "@ann", "handle" }, { "me@x.com", "handle" },
		{ "http kubb", "link" }, { "www kubb", "link" }, { "kubb.com", "link" }, { "x.co", "link" }, { "St.Paul", "link" }, { "café.fr", "link" }, { "Zoë.Ån", "link" }, { "9.éé", "link" },
		{ "Ann!", "character" }, { "A_B_C", "character" }, { "Ann\u{1F642}", "character" }, { "\u{410}dmin", "character" },
		{ "Ann\u{0301}", "character" }, { "Bob, Ann", "character" }, { "Ann (pro)", "character" }, { "Ann:Bob", "character" },
		{ "A\u{01C3}B", "character" }, { "Ann\u{200B}", "character" },
		{ "123", "letter" }, { "1 - 2", "letter" },
		{ "Ann 12345", "digits" }, { "6125551234 Ann", "digits" },
		{ "-Ann", "punctuation" }, { "Ann-", "punctuation" }, { "Ann--Bo", "punctuation" }, { "Ann'.", "punctuation" },
		{ "& Ann", "punctuation" }, { "Ann &", "punctuation" },
		{ "Computer", "default" }, { "team a", "default" }, { "Team B", "default" }, { "Player 7", "default" }, { "Player 69", "default" },
		{ "Pro Bot", "bot" }, { "Club Bot", "bot" }, { "Robot Ann", "bot" }, { "the computer", "bot" }, { "CPU 2", "bot" },
		{ "Admin", "staff" }, { "Official Ann", "staff" }, { "Game Moderator", "staff" },
		{ "Throwing Wood", "game" }, { "throwingwood fan", "game" }, { "Throwing-Wood", "game" }, { "Pitchside", "game" },
		{ "Planet Kubb", "game" }, { "Kubb Engine", "game" },
		{ "Chalk Lane", "never" }, { "royal oak", "never" }, { "Holly Rollers", "never" },
	} do
		local ok, why = T.check("player", c[1])
		expect.eq(ok, false, tostring(c[1]))
		expect.eq(why, c[2], tostring(c[1]))
	end
	-- a house pitch's name is a player's to type, never a pitch's
	expect.truthy(T.check("player", "Sapling Meadow"))
	local ok, why = T.check("pitch", "clubhouse green")
	expect.eq(ok, false)
	expect.eq(why, "house")
	-- every code is one WHY lists
	local codes = {}
	for _, w in ipairs(T.WHY) do codes[w] = true end
	for _, w in ipairs { "text", "clean", "short", "long", "handle", "link", "character", "letter", "digits",
		"punctuation", "default", "bot", "staff", "game", "house", "never" } do
		expect.truthy(codes[w], w)
	end
end)

test("names.typed: the clean form, checked; generated names marked", function()
	local r = call("names.typed", { kind = "player", text = "  O\u{2019}Brien \u{2013} Jr.  " })
	expect.eq(r.text, "O'Brien - Jr.")
	expect.eq(r.ok, true)
	expect.eq(r.why, nil)
	expect.eq(r.generated, false)
	r = call("names.typed", { kind = "player", text = "Jo   Ann" })
	expect.eq(r.text, "Jo Ann")
	expect.eq(r.ok, true)
	r = call("names.typed", { kind = "player", text = "Pro Bot" })
	expect.eq(r.ok, false)
	expect.eq(r.why, "bot")
	r = call("names.typed", { kind = "player", text = 7 })
	expect.eq(r.ok, false)
	expect.eq(r.text, nil)
	expect.eq(r.why, "text")
	local gen = tw.namegen.all("player")[1]
	r = call("names.typed", { kind = "player", text = gen })
	expect.eq(r.generated, true, gen)
	local pn = tw.pitchnames.all("day")[1]
	expect.eq(call("names.typed", { kind = "pitch", text = pn }).generated, true, pn)
	expect.eq(call("names.typed", { kind = "pitch", text = "Clubhouse Green" }).generated, true, "a house pitch's")
	expect.eq(call("names.typed", { kind = "pitch", text = "Clubhouse Green" }).ok, false, "but not a maker's to type")
	expect.truthy(refused("names.typed", { kind = "team", text = "Ann" }), "a team's name is never typed")
	-- clean() is idempotent and check() takes only its output
	for _, s in ipairs { "  a  b ", "x\u{2018}y", "\u{3000}Zoë\u{00a0}Ann" } do
		local c = T.clean(s)
		expect.eq(T.clean(c), c, s)
	end
end)

test("names.typedRules: the rules as data, the same as the module's", function()
	local r = call("names.typedRules")
	expect.eq(r.rules, T.RULES)
	expect.eq(r.min, 3)
	expect.eq(r.max, 24)
	expect.eq(r.maxDigits, 4)
	expect.eq(r.punctuation, "'-.&")
	expect.eq(#r.letters, #T.LETTERS)
	expect.eq(#r.why, #T.WHY)
	expect.eq(r.house.club, "Clubhouse Green")
	expect.eq(r.defaults[1], "Computer")
	expect.eq(#r.fold, 8)
	expect.eq(r.fold[1][1], 0x2BC)
	local never = {}
	for _, n in ipairs(r.never) do never[n] = true end
	expect.truthy(never["chalk lane"] and never["royal oak"], "both generators' never names, lower case")
end)

test("names.fallback: a typed player's and a typed pitch's name for an older engine", function()
	local f = call("names.fallback", { kind = "player", text = "Zoë Ångström" })
	expect.eq(f.typed, true)
	expect.truthy(tw.namegen.valid("player", f.text), f.text)
	expect.eq(call("names.fallback", { kind = "player", text = "Zoë Ångström" }).text, f.text, "the same each time")
	expect.eq(call("names.fallback", { kind = "player", text = "Pro Bot" }).text, nil, "a name no one may type")
	local p = call("names.fallback", { kind = "pitch", text = "Our Back Yard", scene = "beach" })
	expect.eq(p.typed, true)
	expect.eq(tw.pitchnames.parse(p.text).scene, "beach")
	local any = call("names.fallback", { kind = "pitch", text = "Our Back Yard" })
	expect.truthy(tw.pitchnames.parse(any.text), any.text)
	local made = tw.pitchnames.all("day")[3]
	local same = call("names.fallback", { kind = "pitch", text = made })
	expect.eq(same.text, made)
	expect.eq(same.changed, false)
	expect.eq(call("names.fallback", { kind = "pitch", text = "Clubhouse Green" }).text, "Clubhouse Green")
	expect.eq(call("names.fallback", { kind = "pitch", text = "x" }).text, nil)
end)

test("pitch.checkName and the lobby take a typed pitch name", function()
	local c = call("pitch.checkName", { name = "Our Back Yard" }).value
	expect.eq(c.ok, true)
	expect.eq(c.typed, true)
	expect.eq(c.scene, nil)
	local made = call("pitch.checkName", { name = tw.pitchnames.all("day")[1] }).value
	expect.eq(made.ok, true)
	expect.eq(made.typed, false)
	local bad = call("pitch.checkName", { name = "Pro Bot Park" }).value
	expect.eq(bad.ok, false)
	expect.eq(bad.typed, false)
	local lobby = tw.shared.lobby
	local l = lobby.setPitch(nil, { name = "Our Back Yard" })
	expect.eq(l[lobby.PITCH_NAME_KEY], "Our Back Yard")
	expect.eq(lobby.pitchOf(l).name, "Our Back Yard")
	expect.eq(lobby.setPitch(l, { name = "Visit x.co" }), nil, "a name in no shape is not taken")
	l.pitchName = "Visit x.co"
	expect.truthy(json.isNull(lobby.pitchOf(l).name), "and is not read back")
	-- a member's name is no longer cut short of a typed name's longest
	expect.eq(lobby.NAME_MAX, T.MAX)
	expect.eq(lobby.cleanName(("a"):rep(24)), ("a"):rep(24))
	expect.eq(#lobby.cleanName(("a"):rep(30)), 24)
end)

test("names.check: a typed player's name passes where a player's is shown; a bot's and a team's do not", function()
	local nc = tw.web.namecheck
	local ok, def, typed = nc.judge("player", "Zoë Ångström")
	expect.eq(ok, true)
	expect.eq(def, false)
	expect.eq(typed, true)
	expect.eq(select(1, nc.judge("player", "Zoë Ångström", true)), false, "a bot's seat is generated only")
	expect.eq(select(1, nc.judge("team", "Zoë Ångström")), false, "a team's name is generated only")
	expect.eq(select(1, nc.judge("player", "Pro Bot")), false)
	local doc = {
		v = 1, teams = { A = { "m1" }, B = { "cpu:1" } }, open = false, started = false, n = 0,
		teamNames = { A = "Zoë Ångström" },
		computers = { ["cpu:1"] = { level = "pro", name = "Zoë Ångström" } },
	}
	local rep = call("names.check", { document = doc, members = { { id = "m1", me = { name = "Zoë Ångström" } } } })
	expect.eq(rep.allowed, false)
	local refusedAt = {}
	for _, r in ipairs(rep.refused) do refusedAt[r.from] = true end
	expect.truthy(refusedAt["computers.cpu:1.name"], "the bot's typed name")
	expect.truthy(not refusedAt["teamNames.A"], "a side of one is named after its player")
	expect.truthy(not refusedAt["members[0].me.name"], "a member's typed name")
	local typedSeen = false
	for _, n in ipairs(rep.names) do typedSeen = typedSeen or (n.from == "members[0].me.name" and n.typed == true) end
	expect.truthy(typedSeen, "the report marks a typed name")
end)
