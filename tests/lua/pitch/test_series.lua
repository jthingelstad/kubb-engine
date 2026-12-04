-- Best of and play again on a shared pitch (1.13.1): the document's `series` and
-- `again`, setOptions' `games`, the Games row, seriesOf, backToLobby's result and the
-- opening alternating game by game (Team B opens the even games).
import "session/api"
import "session/json"
local json = tw.web.json
local lobby, api = tw.shared.lobby, tw.shared.api
local function wire(doc) return json.decode(json.encode(doc), true) end
local START = { year = 2026, month = 12, day = 4, hour = 14, min = 0 }
local MEMBERS = { { id = "host", me = { name = "Ada" } }, { id = "guest", me = { name = "Bo" } } }

local function pitch(games)
	local doc = wire(lobby.joinTeam(nil, "host", "A"))
	doc = wire(lobby.joinTeam(doc, "guest", "B"))
	if games then doc = wire(lobby.setOptions(doc, { games = games })) end
	return doc
end

-- START as the host makes it, and the match's end: back to the lobby with `win`
local function play(doc, win, again)
	local lu = lobby.lineup(doc, MEMBERS)
	local o = lobby.matchOptions(doc, lu, 7, START)
	local started = wire(lobby.startMatch(doc, { snap = "s", hash = "h", players = lu.players, cpu = lu.cpu,
		host = "host", setup = o, members = MEMBERS, lenient = true }))
	return wire(lobby.backToLobby(started, started.n, win, again)), o, started
end

test("a pitch without a series reads and writes as before", function()
	local doc = pitch()
	expect.eq(doc.series, nil)
	expect.eq(doc.again, nil)
	expect.eq(lobby.seriesOf(doc), nil)
	expect.eq(lobby.optionsOf(doc).games, "1")
	local back, o = play(doc, "A")
	expect.eq(back.series, nil, "a game's winner is kept only in a series")
	expect.eq(o.first, "A")
	expect.eq(lobby.setOptions(doc, { games = "1" }), nil, "one game is what it is already")
end)

test("the Games row is a pitch's only, at the end of its card", function()
	local solo = lobby.optionRows("day")
	for _, r in ipairs(solo.rows) do expect.truthy(r[1] ~= "games", "the solo card has no Games row") end
	local card = lobby.optionRows("day", true)
	local last = card.rows[#card.rows]
	expect.eq(last[1], "games")
	expect.eq(last[2], "Games")
	expect.eq(#last[3], 4)
	expect.eq(last[3][2][2], "Best of 3")
	expect.eq(lobby.optionLabel("games", "5"), "Best of 5")
	local out = json.decode(api.call("optionRows", '{"scene":"day","pitch":true}'), true)
	expect.eq(out.value.rows[#out.value.rows][1], "games")
end)

test("setOptions takes games: a series of 3, 5 or 7, and 1 ends it", function()
	local doc = pitch("3")
	expect.eq(doc.series.of, 3)
	expect.eq(#doc.series.games, 0)
	expect.eq(lobby.optionsOf(doc).games, "3")
	expect.eq(lobby.setOptions(doc, { games = "3" }), nil, "the same length changes nothing")
	expect.eq(lobby.setOptions(doc, { games = "4" }), nil, "an unknown length changes nothing")
	expect.eq(lobby.setOptions(doc, { games = 3 }), nil, "the row's values are strings")
	doc = wire(lobby.setOptions(doc, { games = "1" }))
	expect.eq(doc.series, nil)
	-- other options leave the series alone
	doc = pitch("5")
	doc = wire(lobby.setOptions(doc, { wind = "light" }))
	expect.eq(doc.series.of, 5)
end)

test("best of 3: wins counted per game, the opening alternates, a new series after", function()
	local doc = pitch("3")
	local sr = lobby.seriesOf(doc)
	expect.eq(sr.game, 1)
	expect.eq(sr.first, "A")
	expect.eq(sr.need, 2)
	local o
	doc, o = play(doc, "A")
	expect.eq(o.first, "A", "game 1 opens as a match always did")
	expect.eq(#doc.series.games, 1)
	expect.eq(doc.series.games[1].win, "A")
	sr = lobby.seriesOf(doc)
	expect.eq(sr.wins.A, 1)
	expect.eq(sr.game, 2)
	expect.eq(sr.first, "B")
	expect.eq(sr.winner, json.null)
	local started
	doc, o, started = play(doc, "B")
	expect.eq(o.first, "B", "B opens game 2")
	expect.eq(lobby.seriesOf(started).game, 2, "while it runs, the game it is")
	expect.eq(lobby.seriesOf(started, "B").game, 2, "with its result, the game just won")
	expect.eq(lobby.seriesOf(started, "B").wins.B, 1)
	sr = lobby.seriesOf(doc)
	expect.eq(sr.first, "A")
	doc, o, started = play(doc, "B")
	expect.eq(o.first, "A")
	local won = lobby.seriesOf(started, "B")
	expect.eq(won.winner, "B", "the winner card's series counts the game just won")
	expect.eq(won.game, 3)
	sr = lobby.seriesOf(doc)
	expect.eq(sr.winner, "B")
	expect.eq(sr.wins.B, 2)
	expect.eq(sr.game, 1, "decided: the next START begins a new series")
	expect.eq(sr.first, "A")
	-- the next START: a new series of the same length
	local lu = lobby.lineup(doc, MEMBERS)
	o = lobby.matchOptions(doc, lu, 7, START)
	expect.eq(o.first, "A")
	started = wire(lobby.startMatch(doc, { snap = "s", hash = "h", players = lu.players, cpu = lu.cpu,
		host = "host", setup = o, members = MEMBERS, lenient = true }))
	expect.eq(#started.series.games, 0)
	expect.eq(started.series.of, 3)
	expect.eq(lobby.seriesOf(started).game, 1)
end)

test("a result is counted once, for the match the document holds", function()
	local doc = pitch("5")
	local lu = lobby.lineup(doc, MEMBERS)
	local o = lobby.matchOptions(doc, lu, 7, START)
	local started = wire(lobby.startMatch(doc, { snap = "s", hash = "h", players = lu.players, cpu = lu.cpu,
		host = "host", setup = o, members = MEMBERS, lenient = true }))
	expect.eq(lobby.backToLobby(started, started.n + 1, "A"), nil, "another match's REMATCH changes nothing")
	local back = wire(lobby.backToLobby(started, started.n, "C"))
	expect.eq(#back.series.games, 0, "a side that is not A or B counts nothing")
	back = wire(lobby.backToLobby(started, started.n))
	expect.eq(#back.series.games, 0, "an older client's REMATCH counts nothing")
	expect.eq(lobby.backToLobby(back, back.n, "A"), nil, "nothing runs: nothing to count")
end)

test("a change of team starts the series afresh; its length stays", function()
	local doc = pitch("3")
	doc = play(doc, "A")
	expect.eq(#doc.series.games, 1)
	local moved = wire(lobby.joinTeam(doc, "third", "A"))
	expect.eq(#moved.series.games, 0)
	expect.eq(moved.series.of, 3)
	local seat = wire(lobby.addComputer(doc, "B", "club", 5))
	expect.eq(#seat.series.games, 0)
	local pruned = wire(lobby.pruneTeams(doc, { "host" }))
	expect.eq(#pruned.series.games, 0)
	-- the options and access leave it
	expect.eq(#wire(lobby.setAccess(doc, true)).series.games, 1)
	expect.eq(#wire(lobby.setOptions(doc, { raising = "auto" })).series.games, 1)
end)

test("PLAY AGAIN: again true between matches, answered by START", function()
	local doc = pitch()
	local back = play(doc, "A", true)
	expect.eq(back.again, true)
	expect.eq(back.started, false)
	-- the next writes keep it until the host starts
	expect.eq(wire(lobby.setAccess(back, true)).again, true)
	local lu = lobby.lineup(back, MEMBERS)
	local started = wire(lobby.startMatch(back, { snap = "s", hash = "h", players = lu.players, cpu = lu.cpu,
		host = "host", setup = lobby.matchOptions(back, lu, 7, START), members = MEMBERS, lenient = true }))
	expect.eq(started.again, nil)
	-- a document that claims again while a match runs reads without it
	started.again = true
	expect.eq(lobby.lobbyOf(started).again, nil)
	local out = json.decode(api.call("backToLobby", json.encode({ doc = started, n = started.n, again = true })), true)
	expect.eq(out.value.again, true)
end)

test("a series a document holds is cleaned: lengths, order and games past the decision", function()
	local l = lobby.lobbyOf({ series = { of = 4, games = {} } })
	expect.eq(l.series, nil)
	l = lobby.lobbyOf({ series = { of = 3, games = { { n = 2, win = "A" }, { n = 1, win = "B" }, { n = 3, win = "X" },
		{ n = 4, win = "A" }, { n = 5, win = "B" } } } })
	expect.eq(#l.series.games, 2, "out of order and a bad side are dropped; nothing after the decision")
	expect.eq(l.series.games[2].n, 4)
	local sr = lobby.seriesOf({ series = { of = 3, games = { { n = 2, win = "A" }, { n = 4, win = "A" } } } })
	expect.eq(sr.winner, "A")
	expect.eq(json.decode(api.call("seriesOf", '{"doc":null}'), true).value, json.null)
end)

test("the pitch's features name the series", function()
	local f = json.decode(api.call("features", "{}"), true).value
	expect.eq(f.series, true)
	local c = json.decode(api.call("constants", "{}"), true).value
	expect.eq(c.SERIES[3], 7)
end)

test("a series' second game opened by B plays from B's first throw", function()
	local doc = pitch("3")
	doc = play(doc, "A")
	local lu = lobby.lineup(doc, MEMBERS)
	local o = lobby.matchOptions(doc, lu, 7, START)
	expect.eq(o.first, "B")
	o.mode = "match"
	tw.web.session.useTune("pointer")
	local s = tw.web.session.new(o)
	local need = s:need()
	expect.eq(need.side, "B")
end)

test("the opening alternates whoever won: best of 5, A wins games 1 and 2, A opens game 3", function()
	local doc = pitch("5")
	local o
	doc, o = play(doc, "A")
	expect.eq(o.first, "A")
	doc, o = play(doc, "A")
	expect.eq(o.first, "B")
	expect.eq(lobby.seriesOf(doc).first, "A")
	doc, o = play(doc, "B")
	expect.eq(o.first, "A")
	expect.eq(lobby.seriesOf(doc).first, "B")
end)
