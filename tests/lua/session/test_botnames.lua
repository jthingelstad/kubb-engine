-- Bot names (3.0.3, docs/NAMES.md section 15): core/botnames, names.botName, names.botRules,
-- names.valid's `bot`, and the check at every boundary: a bot name passes only where the name
-- belongs to a computer (a pitch's seat, a match's computer player, a side the computer plays
-- whole), never as a person's.
import "session/api"
import "session/json"
import "core/botnames"
import "pitch/lobby"
tw.web.session.useTune("pointer")
local json, B, lobby, session = tw.web.json, tw.botnames, tw.shared.lobby, tw.web.session

local START = { year = 2026, month = 12, day = 10, hour = 10, min = 0 }

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""), true)
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end
local function refused(method, a)
	local out = json.decode(_G.kubbCall(method, json.encode(a)), true)
	return type(out) == "table" and out.error or nil
end
local function deep(v) return json.decode(json.encode(v), true) end
local function why(rep)
	local out = {}
	for _, r in ipairs(rep.refused) do out[#out + 1] = r.from .. " " .. tostring(r.text) .. ": " .. r.why end
	for _, m in ipairs(rep.mismatches) do out[#out + 1] = m.from .. " differs" end
	return table.concat(out, "; ")
end
local function refusedAt(rep, from)
	for _, r in ipairs(rep.refused) do if r.from == from then return r end end
	return nil
end
local function nameAt(rep, from)
	for _, n in ipairs(rep.names) do if n.from == from then return n end end
	return nil
end

test("core/botnames: the names, and nothing else", function()
	expect.eq(B.name("beginner"), "Beginner Bot")
	expect.eq(B.name("club", 1), "Club Bot")
	expect.eq(B.name("pro", 2), "Pro Bot 2")
	expect.eq(B.name("club", 6), "Club Bot 6")
	expect.eq(B.name("club", 7), "Club Bot 7", "a race's seventh computer (4.0.8)")
	expect.eq(B.name("club", 11), "Club Bot 11", "a race's eleventh (4.3.0)")
	expect.eq(B.name("club", 12), nil, "past a race's most")
	expect.eq(B.parse("Beginner Bot 7"), "beginner")
	expect.eq(B.parse("Beginner Bot 12"), nil)
	expect.eq(B.name("club", 0), nil)
	expect.eq(B.name("club", 1.5), nil)
	expect.eq(B.name("kid"), nil, "no Kid computer since 2.1.1")
	expect.truthy(B.MAX >= lobby.TEAM_MAX, "a side's most players are named")
	expect.eq(B.MAX, tw.speedRace.MAX_LANES - 1, "numbered up to a race's most computers")
	for i, l in ipairs(B.LEVELS) do expect.eq(lobby.SEAT_LEVELS[i], l, "the seat levels, in order") end
	local all = B.all()
	expect.eq(#all, 33)
	for _, t in ipairs(all) do
		local level, n = B.parse(t)
		expect.eq(B.name(level, n), t, t)
	end
	for _, bad in ipairs {
		"Club Bot 1", "club bot", "Club bot", "CLUB BOT", "Club  Bot", " Club Bot", "Club Bot ", "Club Bot 12",
		"Club Bot 20", "Club Bot 111", "Club Bot 02", "Kid Bot", "Expert Bot", "Bot", "Club", "Club Bots", "Club Robot", "Pro Bot 2!",
	} do
		expect.eq(B.parse(bad), nil, bad)
	end
	expect.eq(B.parse(nil), nil)
	expect.eq(B.parse(7), nil)
end)

test("names.botName, names.botRules, names.valid's bot; a typed name never is one", function()
	expect.eq(call("names.botName", { level = "club" }).name, "Club Bot")
	expect.eq(call("names.botName", { level = "pro", n = 3 }).name, "Pro Bot 3")
	expect.truthy(refused("names.botName", { level = "kid" }))
	expect.eq(call("names.botName", { level = "club", n = 7 }).name, "Club Bot 7")
	expect.truthy(refused("names.botName", { level = "club", n = 12 }))
	expect.truthy(refused("names.botName", { level = "club", n = 1.5 }))
	local r = call("names.botRules")
	expect.eq(r.word, "Bot")
	expect.eq(r.max, 11)
	expect.eq(#r.levels, 3)
	expect.eq(r.levels[2].word, "Club")
	expect.eq(#r.names, 33)
	local v = call("names.valid", { kind = "player", text = "Club Bot 2" })
	expect.eq(v.ok, false, "not a generated name")
	expect.eq(v.bot, true)
	expect.eq(call("names.valid", { kind = "player", text = "Mighty Maple" }).bot, false)
	for _, t in ipairs(B.all()) do
		local typed = call("names.typed", { kind = "player", text = t })
		expect.eq(typed.ok, false, t)
		expect.eq(typed.why, "bot", t)
	end
	local features = call("engineVersion").features
	local has = false
	for _, f in ipairs(features) do has = has or f == "botNames" end
	expect.truthy(has, "feature botNames")
end)

-- Jamie and two club seats against Tyler and a pro seat, through the pitch's own calls.
local function pitchMatch()
	local members = {
		{ id = "jamie001", connected = true, me = { name = "Mighty Maple", engine = tw.engine.version, features = { "botNames" } } },
		{ id = "tyler001", connected = true, me = { name = "Quiet Juniper", engine = tw.engine.version, features = { "botNames" } } },
	}
	local doc = lobby.joinTeam(nil, "jamie001", "A")
	doc = lobby.addComputer(doc, "A", "club")
	doc = lobby.addComputer(doc, "A", "club")
	doc = lobby.joinTeam(doc, "tyler001", "B")
	doc = lobby.addComputer(doc, "B", "pro")
	local lu = lobby.lineup(doc, members)
	local setup = deep(lobby.matchOptions(doc, lu, 31, START))
	local o = deep(setup)
	o.mode = "match"
	o.maxTurns = 4
	local s = session.new(o)
	local started = lobby.startMatch(doc, { snap = s:snapshot(), hash = s:hash(), players = lu.players, cpu = lu.cpu,
		host = "jamie001", setup = setup, members = members })
	return deep(started), s, members, lu
end

test("a pitch's match names its seats by level, and every boundary takes them", function()
	local doc, s, members, lu = pitchMatch()
	expect.eq(lu.players.A[2].name, "Club Bot")
	expect.eq(lu.players.A[3].name, "Club Bot 2")
	expect.eq(lu.players.B[2].name, "Pro Bot")
	expect.eq(doc.match.players.A[3].name, "Club Bot 2")
	-- the snapshot: both copies of each seat's name
	local snap = s:snapshot()
	local rep = call("names.check", { snap = snap })
	expect.eq(rep.allowed, true, why(rep))
	local n = nameAt(rep, "save.game.teams.A.players[2].name")
	expect.truthy(n and n.bot, "marked a bot name")
	expect.truthy(nameAt(rep, "opts.teams.B.players[1].name").bot)
	expect.eq(nameAt(rep, "opts.teams.A.players[0].name").bot, nil, "a person's is not")
	-- the strict restore
	expect.truthy(call("restore", { snap = snap, names = "check" }))
	-- the document: the match's header, its setup and snapshot, the members
	local d = call("names.check", { document = doc, members = members })
	expect.eq(d.allowed, true, why(d))
	expect.truthy(nameAt(d, "match.players.B[1].name").bot)
	-- the replay with its setup, and replayLoad with names = "check"
	local rp = call("names.check", { replay = { setup = doc.match.setup, snap = snap, players = doc.match.players } })
	expect.eq(rp.allowed, true, why(rp))
	expect.truthy(call("replayLoad", { setup = doc.match.setup, log = {}, names = "check" }).replay)
	call("replayEnd")
	-- the seat's record may carry one too (the engine keeps none; another client's might)
	local kept = deep(doc)
	kept.computers["cpu:1"].name = "Club Bot"
	expect.eq(call("names.check", { document = kept }).allowed, true)
end)

test("a person never carries a bot name: members, the header, the snapshot, the team names", function()
	local doc, s, members = pitchMatch()
	-- a member's own name
	local m = deep(members)
	m[1].me.name = "Pro Bot"
	local r1 = call("names.check", { document = doc, members = m })
	expect.truthy(refusedAt(r1, "members[0].me.name"), why(r1))
	-- the header's person entry
	local h = deep(doc)
	h.match.players.A[1].name = "Club Bot"
	expect.truthy(refusedAt(call("names.check", { document = h }), "match.players.A[0].name"))
	-- an entry that is no computer, though named like one: cpu false and a member's id
	local h2 = deep(doc)
	h2.match.players.B[1] = { id = "tyler001", name = "Pro Bot" }
	expect.truthy(refusedAt(call("names.check", { document = h2 }), "match.players.B[0].name"))
	-- the host's team names
	local t = deep(doc)
	t.teamNames = { A = "Club Bot" }
	expect.truthy(refusedAt(call("names.check", { document = t }), "teamNames.A"))
	-- the snapshot: a person's name in both copies
	local d = json.decode(s:snapshot())
	d.opts.teams.A.players[1].name = "Pro Bot"
	d.save.game.teams.A.players[1].name = "Pro Bot"
	local r2 = call("names.check", { snap = json.encode(d) })
	expect.eq(r2.allowed, false)
	expect.truthy(refusedAt(r2, "opts.teams.A.players[0].name"), why(r2))
	expect.truthy(refusedAt(r2, "save.game.teams.A.players[0].name"), why(r2))
	expect.truthy(refused("restore", { snap = json.encode(d), names = "check" }))
	-- a seat's place that is a person's in the options (no cpu): refused in both copies,
	-- even with a seat id as its key
	for _, key in ipairs { "anna0001", "cpu:1" } do
		local d2 = json.decode(s:snapshot())
		d2.opts.teams.A.players[2].cpu = nil
		d2.opts.teams.A.players[2].key = key
		local r3 = call("names.check", { snap = json.encode(d2) })
		expect.truthy(refusedAt(r3, "opts.teams.A.players[1].name"), key .. ": " .. why(r3))
		expect.truthy(refusedAt(r3, "save.game.teams.A.players[1].name"), key .. ": " .. why(r3))
	end
end)

test("the solo card: a side the computer plays whole may be named by its level", function()
	local o = { mode = "match", seed = 41, start = START, cpu = "B", computer = "pro", maxTurns = 2,
		teams = { A = { name = "Mighty Maple" }, B = { name = "Pro Bot" } } }
	local s = session.new(o)
	expect.eq(s:need().teams.B, "Pro Bot")
	local rep = call("names.check", { snap = s:snapshot() })
	expect.eq(rep.allowed, true, why(rep))
	expect.truthy(nameAt(rep, "save.game.teams.B.name").bot)
	-- the person's side may not
	local p = session.new { mode = "match", seed = 41, start = START, cpu = "B", maxTurns = 2,
		teams = { A = { name = "Club Bot" }, B = { name = "Club Bot 2" } } }
	local r2 = call("names.check", { snap = p:snapshot() })
	expect.truthy(refusedAt(r2, "save.game.teams.A.name"), why(r2))
	expect.eq(refusedAt(r2, "save.game.teams.B.name"), nil)
	-- and a match of computers alone
	local c = session.new { mode = "match", seed = 42, start = START, cpu = "both", maxTurns = 2,
		teams = { A = { name = "Beginner Bot" }, B = { name = "Club Bot" } } }
	local r3 = call("names.check", { snap = c:snapshot() })
	expect.eq(r3.allowed, true, why(r3))
end)

test("an older document's seats with generated names still pass", function()
	local doc = { teams = { A = { "jamie001" }, B = { "cpu:1", "cpu:2" } },
		computers = { ["cpu:1"] = { level = "pro", name = "Proud Plum" }, ["cpu:2"] = { level = "club", name = "Bold Birch" } } }
	local members = { { id = "jamie001", connected = true, me = { name = "Mighty Maple", engine = tw.engine.version, features = { "botNames" } } } }
	expect.eq(call("names.check", { document = doc, members = members }).allowed, true)
	local lu = lobby.lineup(doc, members)
	expect.eq(lu.players.B[1].name, "Proud Plum")
	expect.eq(lu.players.B[2].name, "Bold Birch")
end)
