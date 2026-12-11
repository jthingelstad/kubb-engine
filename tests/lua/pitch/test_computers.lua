-- Computer seats on a shared pitch (0.17.0, docs/PITCH.md "Computer seats"): the
-- document's `computers`, the host's reducers, the lineup and START checks, and who acts
-- for a mixed team (a person never for a computer partner, nor the computer for a
-- person), including a host change mid-match.
import "session/api"
import "session/json"
import "core/namegen"
local json, namegen = tw.web.json, tw.namegen
kubbCall("useTune", json.encode { name = "pointer" })
local NULL = json.null

local function pitch(name, args)
	local out = json.decode(kubbCall("pitch." .. name, json.encode(args)), true)
	if out.error then error("pitch." .. name .. ": " .. out.error, 2) end
	local v = out.value
	if rawequal(v, NULL) then return nil end
	return v
end

-- Members on this engine: each announces "botNames" (3.0.3), as pitch.announce gives.
-- `old`: those that do not (a 3.0.0 to 3.0.2 client).
local function members(list, old)
	local out = {}
	for _, id in ipairs(list) do
		local me = { name = "Mighty Maple", level = "club", engine = tw.engine.version, features = { "botNames" } }
		if old and old[id] then me.features = nil end
		out[#out + 1] = { id = id, connected = true, me = me }
	end
	return out
end

-- Jamie and Tyler with a pro computer partner each (the owner's second example).
local function twoByTwo()
	local d = pitch("joinTeam", { doc = NULL, id = "jamie001", side = "A" })
	d = pitch("joinTeam", { doc = d, id = "tyler001", side = "B" })
	d = pitch("addComputer", { doc = d, side = "A", level = "pro", seed = 11 })
	d = pitch("addComputer", { doc = d, side = "B", level = "pro", seed = 12 })
	return d
end

test("addComputer: a seat with a level and no name; the lineup names it by its level", function()
	local d = twoByTwo()
	expect.eq(d.teams.A[2], "cpu:1")
	expect.eq(d.teams.B[2], "cpu:2")
	expect.eq(d.computers["cpu:1"].level, "pro")
	expect.eq(d.computers["cpu:1"].name, nil, "3.0.3: no name is rolled, the seed is ignored")
	local lu = pitch("lineup", { doc = d, members = members { "jamie001", "tyler001" } })
	expect.eq(lu.players.A[2].name, "Pro Bot")
	expect.eq(lu.players.B[2].name, "Pro Bot", "unique on its side, not across the two")
	-- no seed is needed now
	local s = pitch("addComputer", { doc = NULL, side = "B", level = "club" })
	expect.eq(s.computers["cpu:1"].level, "club")
	-- a generated name given is kept (as before 3.0.3); anything else is not kept
	local n = pitch("addComputer", { doc = NULL, side = "B", level = "club", name = "Proud Plum" })
	expect.eq(n.computers["cpu:1"].name, "Proud Plum")
	local t = pitch("addComputer", { doc = NULL, side = "B", level = "club", name = "Typed Name", seed = 2.5 })
	expect.eq(t.computers["cpu:1"].name, nil, "a typed name is not kept")
	local b = pitch("addComputer", { doc = NULL, side = "B", level = "club", name = "Club Bot" })
	expect.eq(b.computers["cpu:1"].name, nil, "nor a bot name: the lineup gives it")
	expect.eq(pitch("addComputer", { doc = d, side = "A", level = "kid", seed = 1 }), nil, "no Kid seat")
	expect.eq(pitch("addComputer", { doc = d, side = "A", level = "expert", seed = 1 }), nil)
	expect.eq(pitch("addComputer", { doc = d, side = "C", level = "club", seed = 1 }), nil)
	-- six a team, people and computers together
	local f = d
	for k = 1, 4 do f = pitch("addComputer", { doc = f, side = "A", level = "club", seed = k }) end
	expect.eq(#f.teams.A, 6)
	expect.eq(pitch("addComputer", { doc = f, side = "A", level = "club", seed = 9 }), nil, "a full side")
	expect.eq(pitch("joinTeam", { doc = f, id = "other001", side = "A" }), nil, "a seat is a place")
	local full = pitch("lineup", { doc = f, members = members { "jamie001", "tyler001" } })
	local want = { "Mighty Maple", "Pro Bot", "Club Bot", "Club Bot 2", "Club Bot 3", "Club Bot 4" }
	for i, w in ipairs(want) do expect.eq(full.players.A[i].name, w) end
	-- a team of computers only is allowed
	local t3 = pitch("addComputer", { doc = d, side = "B", level = "club", seed = 3 })
	expect.truthy(t3)
end)

test("a seat's bot name follows its level and its place; a kept name stays", function()
	local d = pitch("joinTeam", { doc = NULL, id = "jamie001", side = "A" })
	d = pitch("addComputer", { doc = d, side = "B", level = "club" })
	d = pitch("addComputer", { doc = d, side = "B", level = "club" })
	d = pitch("addComputer", { doc = d, side = "B", level = "pro", name = "Proud Plum" })
	local mm = members { "jamie001" }
	local function names(doc, engine)
		local lu = pitch("lineup", { doc = doc, members = mm, engine = engine })
		local out = {}
		for i, p in ipairs(lu.players.B) do out[i] = p.name end
		return table.concat(out, ", ")
	end
	expect.eq(names(d), "Club Bot, Club Bot 2, Proud Plum")
	-- re-levelled: renamed, the other renumbered
	local l = pitch("setComputerLevel", { doc = d, id = "cpu:1", level = "beginner" })
	expect.eq(names(l), "Beginner Bot, Club Bot, Proud Plum")
	-- a kept generated name is not a default: re-levelling keeps it
	local k = pitch("setComputerLevel", { doc = d, id = "cpu:3", level = "club" })
	expect.eq(names(k), "Club Bot, Club Bot 2, Proud Plum")
	-- moved: numbered in throwing order
	local m = pitch("moveComputer", { doc = d, id = "cpu:2", side = "B", index = 0 })
	expect.eq(names(m), "Club Bot, Club Bot 2, Proud Plum")
	expect.eq(m.teams.B[1], "cpu:2")
	-- removed: the next takes the plain name
	local r = pitch("removeComputer", { doc = d, id = "cpu:1" })
	expect.eq(names(r), "Club Bot, Proud Plum")
	-- a match on an engine before 3.0 takes no bot name: such a seat is "Computer" there
	expect.eq(names(d, "2.1"), "Computer, Computer, Proud Plum")
	expect.eq(names(d, "1.13+engines"), "Computer, Computer, Proud Plum")
	expect.eq(names(d, "3.0"), "Club Bot, Club Bot 2, Proud Plum")
	-- a document that stored a bot name (another client's) is read as no name: the lineup's
	local stored = pitch("lobbyOf", { doc = { teams = { A = { "jamie001" }, B = { "cpu:1" } },
		computers = { ["cpu:1"] = { level = "pro", name = "Club Bot" } } } })
	expect.eq(stored.computers["cpu:1"].name, nil)
	expect.eq(names(stored), "Pro Bot")
end)

test("bot names only when every member announces them; else a generated name from the seat", function()
	local d = pitch("joinTeam", { doc = NULL, id = "jamie001", side = "A" })
	d = pitch("addComputer", { doc = d, side = "B", level = "club" })
	d = pitch("addComputer", { doc = d, side = "B", level = "club" })
	d = pitch("addComputer", { doc = d, side = "B", level = "pro", name = "Proud Plum" })
	d = pitch("addComputer", { doc = d, side = "A", level = "pro" })
	local function names(mm, botNames)
		local lu = pitch("lineup", { doc = d, members = mm, engine = "3.0", botNames = botNames })
		return lu.players.B[1].name, lu.players.B[2].name, lu.players.B[3].name, lu.players.A[2].name
	end
	-- everyone on 3.0.3: bot names
	local a, b, c, e = names(members { "jamie001", "watch001" })
	expect.eq(a .. "|" .. b .. "|" .. c .. "|" .. e, "Club Bot|Club Bot 2|Proud Plum|Pro Bot")
	-- a 3.0.2 watcher (a watcher restores the match too): generated names, the kept one kept
	local old = members({ "jamie001", "watch001" }, { watch001 = true })
	local g1, g2, g3, g4 = names(old)
	expect.eq(g3, "Proud Plum")
	for _, g in ipairs { g1, g2, g4 } do
		expect.truthy(namegen.valid("player", g), g .. " is a generated player name")
		expect.eq(g:find("Bot"), nil, g)
	end
	expect.truthy(g1 ~= g2 and g1 ~= g4 and g2 ~= g4 and g1 ~= g3, "no two seats share one")
	-- the same on every call and every client: rolled from the seat's own number
	local h1, h2, _, h4 = names(old)
	expect.eq(h1 .. h2 .. h4, g1 .. g2 .. g4)
	-- a seat keeps its name when others are moved, re-levelled or removed
	local m = pitch("moveComputer", { doc = d, id = "cpu:2", side = "B", index = 0 })
	m = pitch("setComputerLevel", { doc = m, id = "cpu:2", level = "beginner" })
	m = pitch("removeComputer", { doc = m, id = "cpu:1" })
	local lu = pitch("lineup", { doc = m, members = old, engine = "3.0" })
	expect.eq(lu.players.B[1].id, "cpu:2")
	expect.eq(lu.players.B[1].name, g2)
	expect.eq(lu.players.A[2].name, g4)
	-- a 3.0.2 player, or a member that announces nothing at all, the same
	expect.eq(names(members({ "jamie001" }, { jamie001 = true })), g1)
	expect.eq(names({ { id = "jamie001", me = { name = "Mighty Maple" } } }), g1)
	-- a stale `features` (a 3.0.3 client's, then a 3.0.2 one rejoined under the same id and
	-- wrote its own `engine`) is not believed; what 3.0.3 announces is
	for _, e in ipairs { "3.0+engines", "3.0", "3.0.2", "3.0.2+engines", "2.1.2" } do
		local stale = members { "jamie001" }
		stale[1].me.engine = e
		expect.eq(names(stale), g1, e)
	end
	local fresh = members { "jamie001" }
	fresh[1].me = pitch("announce", { carries = { tw.engine.version, "2.1" }, engine = "3.0" })
	expect.eq(names(fresh), "Club Bot")
	-- the host's client may decide it instead
	expect.eq(names(old, true), "Club Bot")
	expect.eq(names(members { "jamie001" }, false), g1)
	-- an engine before 3.0 still gives "Computer"
	local lu2 = pitch("lineup", { doc = d, members = old, engine = "2.1" })
	expect.eq(lu2.players.B[1].name, "Computer")
	-- the generated lineup starts a match a 3.0.2 engine takes: names.check finds no bot name
	local glu = pitch("lineup", { doc = d, members = old, engine = "3.0" })
	for _, s in ipairs { "A", "B" } do
		for _, p in ipairs(glu.players[s]) do
			local v = json.decode(kubbCall("names.valid", json.encode { kind = "player", text = p.name }))
			expect.truthy(not v.bot, p.name)
		end
	end
end)

test("setComputerLevel, moveComputer, removeComputer", function()
	local d = twoByTwo()
	local l = pitch("setComputerLevel", { doc = d, id = "cpu:1", level = "beginner" })
	expect.eq(l.computers["cpu:1"].level, "beginner")
	expect.eq(pitch("setComputerLevel", { doc = l, id = "cpu:1", level = "beginner" }), nil, "unchanged")
	expect.eq(pitch("setComputerLevel", { doc = l, id = "cpu:1", level = "kid" }), nil)
	expect.eq(pitch("setComputerLevel", { doc = l, id = "cpu:9", level = "club" }), nil, "no such seat")
	-- first in A's throwing order
	local m = pitch("moveComputer", { doc = d, id = "cpu:1", side = "A", index = 0 })
	expect.eq(m.teams.A[1], "cpu:1")
	expect.eq(m.teams.A[2], "jamie001")
	expect.eq(pitch("moveComputer", { doc = m, id = "cpu:1", side = "A", index = 0 }), nil, "already there")
	-- to the other team, last
	local x = pitch("moveComputer", { doc = d, id = "cpu:1", side = "B" })
	expect.eq(#x.teams.A, 1)
	expect.eq(x.teams.B[3], "cpu:1")
	local r = pitch("removeComputer", { doc = x, id = "cpu:1" })
	expect.eq(r.computers["cpu:1"], nil)
	expect.eq(#r.teams.B, 2)
	local r2 = pitch("removeComputer", { doc = r, id = "cpu:2" })
	expect.eq(r2.computers, nil, "no seat left: no computers key")
	expect.eq(pitch("removeComputer", { doc = r2, id = "cpu:2" }), nil)
	-- and none while a match runs
	local started = twoByTwo()
	started.started = true
	expect.eq(pitch("addComputer", { doc = started, side = "A", level = "club", seed = 1 }), nil)
	expect.eq(pitch("moveComputer", { doc = started, id = "cpu:1", side = "B" }), nil)
	expect.eq(pitch("removeComputer", { doc = started, id = "cpu:1" }), nil)
	expect.eq(pitch("setComputerLevel", { doc = started, id = "cpu:1", level = "club" }), nil)
end)

test("lobbyOf never half-holds a seat; a document without one is as before", function()
	local d = pitch("lobbyOf", { doc = { teams = { A = { "jamie001", "cpu:1", "cpu:3" }, B = { "cpu:2" } },
		computers = { ["cpu:1"] = { level = "pro", name = "Proud Plum" }, ["cpu:2"] = { level = "kid" },
			["cpu:4"] = { level = "club" } } } })
	expect.eq(#d.teams.A, 2, "cpu:3 has no record")
	expect.eq(d.teams.A[2], "cpu:1")
	expect.eq(#d.teams.B, 0, "cpu:2's level is not a seat's")
	expect.eq(d.computers["cpu:4"], nil, "a record no team holds")
	local typed = pitch("lobbyOf", { doc = { teams = { A = { "cpu:1" } }, computers = { ["cpu:1"] = { level = "club", name = "Typed" } } } })
	expect.eq(typed.computers["cpu:1"].name, nil, "a name that is not generated is not kept")
	local plain = pitch("lobbyOf", { doc = { teams = { A = { "jamie001" } } } })
	expect.eq(plain.computers, nil)
	expect.eq(pitch("joinTeam", { doc = d, id = "cpu:1", side = "B" }), nil, "a seat is no member")
	local p = pitch("pruneTeams", { doc = twoByTwo(), present = { "jamie001" } })
	expect.eq(#p.teams.A, 2, "pruning keeps the computers")
	expect.eq(p.teams.B[1], "cpu:2")
	local listing = pitch("openListing", { doc = (function() local x = twoByTwo(); x.open = true; return x end)(),
		members = members { "jamie001", "tyler001" } })
	expect.eq(listing.seats, 10)
end)

test("the lineup, matchOptions and the session take both of the owner's examples", function()
	-- 2 v 2 with pro partners
	local d = twoByTwo()
	local lu = pitch("lineup", { doc = d, members = members { "jamie001", "tyler001" } })
	expect.eq(lu.cpu, NULL, "no side is the computer's whole")
	expect.eq(lu.players.A[2].cpu, true)
	expect.eq(lu.players.A[2].level, "pro")
	expect.eq(lu.players.A[2].name, "Pro Bot")
	local o = pitch("matchOptions", { doc = d, lineup = lu, seed = 5, start = { year = 2026, month = 11, day = 22, hour = 9, min = 0 } })
	expect.eq(o.teams.A.players[2].cpu, true)
	expect.eq(o.teams.A.players[2].key, "cpu:1")
	o.mode = "match"
	local v = json.decode(kubbCall("new", json.encode(o)))
	expect.eq(v.error, nil, tostring(v.error))
	-- three friends against a team of three computers, two at club and one at pro
	local t = NULL
	for _, id in ipairs { "ann00001", "bob00001", "cat00001" } do t = pitch("joinTeam", { doc = t, id = id, side = "A" }) end
	t = pitch("addComputer", { doc = t, side = "B", level = "club", seed = 1 })
	t = pitch("addComputer", { doc = t, side = "B", level = "club", seed = 2 })
	t = pitch("addComputer", { doc = t, side = "B", level = "pro", seed = 3 })
	local lu2 = pitch("lineup", { doc = t, members = members { "ann00001", "bob00001", "cat00001" } })
	expect.eq(lu2.cpu, NULL)
	expect.eq(#lu2.players.B, 3)
	local check = pitch("startCheck", { players = lu2.players, members = members { "ann00001", "bob00001", "cat00001" },
		host = "ann00001" })
	expect.eq(check.ok, true, "computers have no engine to check")
	expect.eq(check.why, nil)
	local o2 = pitch("matchOptions", { doc = t, lineup = lu2, seed = 6 })
	o2.mode = "match"
	local v2 = json.decode(kubbCall("new", json.encode(o2)))
	expect.eq(v2.error, nil, tostring(v2.error))
	expect.eq(json.decode(kubbCall("need", "")).teams.B, "Team B")
	-- the empty side still gets the computer at the match's level
	local e = pitch("lineup", { doc = pitch("joinTeam", { doc = NULL, id = "ann00001", side = "A" }), members = members { "ann00001" } })
	expect.eq(e.cpu, "B")
end)

test("START refuses a lineup the session would refuse, with a reason", function()
	local m = members { "jamie001" }
	local none = pitch("startCheck", { players = { A = { { id = "cpu:1", name = "Proud Plum", level = "pro", cpu = true } }, B = {} },
		members = m, host = "jamie001" })
	expect.eq(none.ok, false)
	expect.eq(none.why, "person")
	expect.truthy(none.text)
	local lv = pitch("startCheck", { players = { A = { { id = "jamie001", name = "A" } },
		B = { { id = "cpu:1", name = "Proud Plum", level = "kid", cpu = true } } }, members = m, host = "jamie001" })
	expect.eq(lv.why, "level")
	local big = { { id = "jamie001", name = "A" } }
	for k = 1, 6 do big[#big + 1] = { id = "cpu:" .. k, name = "Proud Plum", level = "club", cpu = true } end
	local sz = pitch("startCheck", { players = { A = big, B = {} }, members = m, host = "jamie001" })
	expect.eq(sz.why, "size")
	local ok = pitch("startCheck", { players = { A = { { id = "jamie001", name = "A" } }, B = {} }, members = m, host = "jamie001" })
	expect.eq(ok.ok, true)
	expect.eq(ok.why, nil, "no refusal, no why")
	-- startMatch refuses it too, and keeps a computer player's cpu and level
	expect.eq(pitch("startMatch", { doc = NULL, snap = "s", hash = "h", players = none.ok and {} or
		{ A = { { id = "cpu:1", name = "Proud Plum", level = "pro", cpu = true } }, B = {} }, cpu = "B", host = "jamie001",
		members = m }), nil)
	local d = twoByTwo()
	local mm = members { "jamie001", "tyler001" }
	local lu = pitch("lineup", { doc = d, members = mm })
	local s = pitch("startMatch", { doc = d, snap = "s", hash = "h", players = lu.players, cpu = lu.cpu, host = "jamie001",
		members = mm })
	expect.eq(s.match.players.A[2].cpu, true)
	expect.eq(s.match.players.A[2].level, "pro")
	expect.eq(s.match.players.A[1].cpu, nil)
	local rep = json.decode(kubbCall("names.check", json.encode { document = d, members = mm }))
	expect.eq(rep.allowed, true, json.encode(rep.refused))
	expect.eq(s.match.players.A[2].name, "Pro Bot")
	local bad = twoByTwo()
	bad.computers["cpu:1"].name = "Typed Name"
	local rep2 = json.decode(kubbCall("names.check", json.encode { document = bad }))
	expect.eq(rep2.allowed, false, "a seat's typed name is refused")
end)

-- who acts: Jamie (host) and a pro partner on A, Tyler and a pro partner on B
local function ctx(host, connected)
	return {
		players = { A = { { id = "jamie001", name = "Mighty Maple" }, { id = "cpu:1", name = "Proud Plum", cpu = true, level = "pro" } },
			B = { { id = "tyler001", name = "Quiet Juniper" }, { id = "cpu:2", name = "Feisty Fir", cpu = true, level = "pro" } } },
		cpu = NULL, host = host, connected = connected or { "jamie001", "tyler001" },
	}
end
local function throwNeed(side, key, cpu)
	return { kind = "throw", side = side, cpu = cpu, setup = { thrower = { key = key, cpu = cpu or nil } } }
end

test("who acts for a mixed team", function()
	local c = ctx("jamie001")
	-- Tyler's computer partner: the host's engine throws it, nobody acts by hand
	local n = throwNeed("B", "cpu:2", true)
	expect.eq(pitch("shownActor", { need = n, ctx = c }), "cpu")
	expect.eq(pitch("mayAct", { need = n, ctx = c, me = "tyler001" }), false, "a person never acts for a computer partner")
	expect.eq(pitch("mayAct", { need = n, ctx = c, me = "jamie001" }), false, "nor the host by hand")
	-- Tyler's own throw: Tyler's, never the computer's
	local t = throwNeed("B", "tyler001", false)
	expect.eq(pitch("mayAct", { need = t, ctx = c, me = "tyler001" }), true)
	expect.eq(pitch("shownActor", { need = t, ctx = c }), "tyler001")
	-- Tyler gone: his throw goes to the host, as a person's throw always has, never to his partner
	local gone = ctx("jamie001", { "jamie001" })
	local who = pitch("actorsFor", { need = t, ctx = gone })
	expect.eq(#who, 1)
	expect.eq(who[1], "jamie001")
	-- a raise is for the defending team's people
	local raise = { kind = "raise", side = "B" }
	local mates = pitch("actorsFor", { need = raise, ctx = c })
	expect.eq(#mates, 1)
	expect.eq(mates[1], "tyler001")
	-- teamIds: the people only
	local ids = pitch("teamIds", { ctx = c, side = "A" })
	expect.eq(#ids, 1)
	expect.eq(ids[1], "jamie001")
	-- control: each person their side, the computer only the host's
	local cj = pitch("controlFor", { ctx = c, me = "jamie001" })
	expect.eq(cj.cpu, true)
	local ct = pitch("controlFor", { ctx = c, me = "tyler001" })
	expect.eq(ct.cpu, false)
	expect.eq(#ct.sides, 1)
	expect.eq(ct.sides[1], "B")
	-- the host changes mid-match: Tyler throws for both computers from now
	local after = ctx("tyler001", { "tyler001" })
	local ct2 = pitch("controlFor", { ctx = after, me = "tyler001" })
	expect.eq(ct2.cpu, true)
	expect.eq(pitch("actorsFor", { need = throwNeed("A", "cpu:1", true), ctx = after })[1], "tyler001")
	expect.eq(pitch("mayAct", { need = throwNeed("A", "cpu:1", true), ctx = after, me = "tyler001" }), false,
		"by its engine, not by hand")
	expect.eq(pitch("playingSide", { ctx = c, me = "cpu:1" }), nil, "a computer is no member")
end)

-- 1.0: a computer seat carries whatever engine the pitch runs on (the host's client throws
-- for it). In 0.17 and 0.18 engineFor counted each seat as a player with no engine, so a
-- pitch with any seat found no engine and START was blocked; clients took the seats out
-- before asking (the web's roomEngineFor, the iPhone's PitchController.withoutSeats).
test("engineFor: computer seats carry the pitch's engine, never missing or unknown", function()
	local MM = tw.shared.lobby.ENGINE
	local d = twoByTwo()
	local mm = members { "jamie001", "tyler001" }
	local e = pitch("engineFor", { doc = d, members = mm, host = "jamie001" })
	expect.eq(e.engine, MM, "the pitch's engine with a seat on each side")
	expect.eq(#e.missing, 0)
	expect.eq(#e.unknown, 0)
	-- the same as asking with the seats taken out, as the clients' workaround did
	local bare = pitch("joinTeam", { doc = pitch("joinTeam", { doc = NULL, id = "jamie001", side = "A" }), id = "tyler001", side = "B" })
	local e2 = pitch("engineFor", { doc = bare, members = mm, host = "jamie001" })
	expect.eq(json.encode(e), json.encode(e2))
	-- `me` given: a member asking before it takes a seat, the seats still left out
	local e3 = pitch("engineFor", { doc = d, members = mm, host = "jamie001", me = "tyler001", carries = { MM } })
	expect.eq(e3.engine, MM)
	-- a team of computers against three friends
	local t = NULL
	for _, id in ipairs { "ann00001", "bob00001", "cat00001" } do t = pitch("joinTeam", { doc = t, id = id, side = "A" }) end
	for k = 1, 3 do t = pitch("addComputer", { doc = t, side = "B", level = k == 3 and "pro" or "club", seed = k }) end
	local three = members { "ann00001", "bob00001", "cat00001" }
	expect.eq(pitch("engineFor", { doc = t, members = three, host = "ann00001" }).engine, MM)
	-- a person who carries another engine is still missing; the seats are never named
	local odd = members { "jamie001", "tyler001" }
	odd[2].me.engine = "0.7.4"
	local e4 = pitch("engineFor", { doc = d, members = odd, host = "jamie001" })
	expect.eq(e4.engine, NULL)
	expect.eq(#e4.missing, 1)
	expect.eq(e4.missing[1], "tyler001")
	for _, id in ipairs(e4.unknown) do expect.truthy(not tw.shared.lobby.isSeat(id), "a seat is never unknown") end
	-- and START passes on what engineFor found
	local lu = pitch("lineup", { doc = d, members = mm })
	local check = pitch("startCheck", { players = lu.players, members = pitch("speakAs", { members = mm, engine = e.engine }),
		host = "jamie001" })
	expect.eq(check.ok, true)
end)

test("startCheck: a seat id is a computer even when its entry lost `cpu`", function()
	local m = members { "jamie001" }
	local c = pitch("startCheck", { players = { A = { { id = "jamie001", name = "A" } },
		B = { { id = "cpu:1", name = "Proud Plum", level = "pro" } } }, members = m, host = "jamie001" })
	expect.eq(#c.unknown, 0, "a seat names no engine and is not asked for one")
	expect.eq(#c.differ, 0)
end)
