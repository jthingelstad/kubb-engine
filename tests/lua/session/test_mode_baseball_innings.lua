-- Baseball Kubb's innings, six to nine, as a match option (4.0.10; core/modes `choices`): what
-- `modes` says of it, what is refused, that six is the game it always was, and that nobody plays
-- a longer one with an engine that lacks it. The rules at each length are test_mode_baseball_rules';
-- a whole nine-inning match on a shared pitch is test_mode_shared's.
import "session/api"
import "pitch/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, lobby, save = tw.web.session, tw.web.json, tw.shared.lobby, tw.save
local START = { year = 2026, month = 12, day = 22, hour = 12, min = 0 }

local function new(vo, o)
	local out = { mode = "match", seed = 21, start = START, variant = "baseball", raising = "auto", variantOptions = vo }
	for k, v in pairs(o or {}) do out[k] = v end
	return session.new(out)
end
local function refused(fn, words)
	local ok, why = pcall(fn)
	expect.eq(ok, false, words)
	expect.truthy(tostring(why):find(words, 1, true), tostring(why))
end

test("baseball: modes describes the innings, for a client to draw", function()
	local d
	for _, m in ipairs(tw.modes.offered()) do if m.id == "baseball" then d = m end end
	expect.eq(d.rev, 3)
	expect.eq(#d.options, 1)
	local o = d.options[1]
	expect.eq(o.id, "innings"); expect.eq(o.name, "Innings"); expect.eq(o.default, 6); expect.eq(#o.choices, 4)
	for i, c in ipairs(o.choices) do
		expect.eq(c.value, i + 5); expect.eq(c.label, tostring(i + 5)); expect.eq(c.text, (i + 5) .. " innings")
	end
	o.choices[1].value = 1
	expect.eq(tw.modes.get("baseball").choices[1].choices[1].value, 6, "a copy")
end)

test("baseball: six innings, said or not, is the game it always was", function()
	local a = new()
	for _, vo in ipairs { {}, { innings = 6 }, { innings = 6.0 } } do
		local b = new(vo)
		expect.eq(b:snapshot(), a:snapshot()); expect.eq(b:hash(), a:hash())
	end
	expect.eq(a.opts.variantOptions, nil); expect.eq(a.m.game.variant.length, nil)
end)

test("baseball: seven to nine are kept through the throw to go, the choice and a restore", function()
	for n = 7, 9 do
		local s = new({ innings = n }, { cpu = "both" })
		for _ = 1, 8 do
			expect.eq(s:need().variant.innings, n); expect.eq(#s:need().variant.line.A.innings, n)
			local b = session.restore(s:snapshot(), nil, { strict = true, names = "check" })
			expect.eq(b:hash(), s:hash()); expect.eq(b.opts.variantOptions.innings, n)
			local a = s:cpuAction()
			expect.truthy(s:apply(a).ok); b:apply(a)
			expect.eq(b:hash(), s:hash())
		end
		expect.eq(session.newFromSetup(session.setupOf(new({ innings = n }):snapshot())):hash(), new({ innings = n }):hash())
	end
end)

test("baseball: any other number, or an option it has not, is refused in words", function()
	for _, n in ipairs { 5, 10, 6.5, "9", true, -1 } do
		refused(function() new { innings = n } end, "Baseball Kubb's innings: one of 6, 7, 8, 9")
	end
	refused(function() new { inning = 9 } end, "Baseball Kubb has no option inning")
end)

test("baseball: a snapshot whose innings and options disagree is refused", function()
	local function bad(fn)
		local d = json.decode(new({ innings = 9 }):snapshot())
		fn(d)
		refused(function() session.restore(json.encode(d), nil, { strict = true }) end, "restore: ")
	end
	bad(function(d) d.opts.variantOptions = nil end)
	bad(function(d) d.opts.variantOptions.innings = 8 end)
	bad(function(d) d.opts.variantOptions.innings = 12 end)
	bad(function(d) d.opts.variantOptions.other = 1 end)
	bad(function(d) d.save.game.variant.length = nil end)
	bad(function(d) d.save.game.variant.length = "twelve" end)
	bad(function(d) d.save.game.variant.length = 9 end)
	bad(function(d) d.opts.variantOptions, d.save.game.variant.length = { innings = 6 }, "six" end)
end)

-- ---------- a shared pitch ----------

local function me(name, features)
	return { name = name, level = "pro", engine = tw.engine.version, features = features or lobby.features() }
end
-- A peer with the current hand but without the innings option.
local SIX = { "botNames", "variant:baseball:3" }

local function pitchDoc()
	return lobby.joinTeam(lobby.joinTeam(lobby.setPitch(nil, { variant = "baseball" }), "m1", "A"), "m2", "B")
end

test("baseball: the host picks the innings, and six leaves no mark in the document", function()
	local d = pitchDoc()
	expect.eq(lobby.setOptions(d, { variantOptions = { innings = 6 } }), nil, "as it is")
	for _, n in ipairs { 5, 10, 7.5, "9" } do expect.eq(lobby.setOptions(d, { variantOptions = { innings = n } }), nil) end
	local e = lobby.setOptions(d, { variantOptions = { innings = 8 } })
	expect.eq(lobby.optionsOf(e).variantOptions.innings, 8)
	expect.eq(json.encode(lobby.setOptions(e, { variantOptions = { innings = 6 } })), json.encode(d))
end)

test("baseball: nobody plays a longer game with an engine that lacks it", function()
	local members = { { id = "m1", me = me("Alex") }, { id = "m2", me = me("Sam", SIX) } }
	local six = pitchDoc()
	local nine = lobby.setOptions(six, { variantOptions = { innings = 9 } })
	local lu = lobby.lineup(six, members)
	expect.eq(lobby.startCheck(lu.players, members, "m1", false, six).ok, true, "six is a game both have")
	local r = lobby.startCheck(lu.players, members, "m1", false, nine)
	expect.eq(r.ok, false); expect.eq(r.why, "variant"); expect.eq(r.differ[1], "m2")
	expect.truthy(r.text:find("Baseball Kubb", 1, true), r.text)
	members[2].me = me("Sam")
	expect.eq(lobby.startCheck(lu.players, members, "m1", false, nine).ok, true)
	-- a watcher, or a player, whose engine lacks what a newer one wrote
	local match = { engine = lobby.ENGINE, setup = { variant = "baseball", variantRev = 3, variantOptions = { innings = 9 } } }
	expect.eq(lobby.mayPlay(tw.engine.version, match).ok, true)
	for _, vo in ipairs { { innings = 12 }, { innings = 9, more = true } } do
		match.setup.variantOptions = vo
		local p = lobby.mayPlay(tw.engine.version, match)
		expect.eq(p.why, "variant"); expect.truthy(p.text:find("options this version does not have", 1, true))
		nine.variantOptions = vo
		expect.eq(lobby.startCheck(lu.players, members, "m1", false, nine).why, "variant")
	end
	-- 4.0.9 and before know none of this: what stops them is a word their name check refuses
	expect.eq(new({ innings = 9 }).m.game.variant.length, "nine")
end)
