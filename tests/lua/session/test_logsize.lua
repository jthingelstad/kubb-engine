-- The log budget's measure (tests/lua/session/logsize.lua says how): natural matches, every
-- commitAction step of the pitch's vectors, and docSize itself. test_logsize_under.lua and
-- test_logsize_crossing.lua have the long matches that end just under the budget and cross it.
import "tests/lua/session/logsize"
import "session/json"
import "session/api"
import "pitch/lobby"
import "pitch/js"
local json, lobby, js = tw.web.json, tw.shared.lobby, tw.shared.js
local NULL = json.null
local realSize = logsizeRealSize
-- this file's own commits and measures
local mine = { commits = 0, measured = 0 }
local function count(s) mine.commits, mine.measured = mine.commits + s.commits, mine.measured + s.measured; return s end
local function replayed(...)
	local s, doc, n = logsizeReplayed(...)
	return count(s), doc, n
end

test("natural matches: the measure is 0.7.2's at every action", function()
	-- (seed 13 from 1.0.0, 406 actions: the propped corner's fix made seed 12's match long
	-- enough to cross LOG_BUDGET, as the beginner computer's harder king shot made seed 8's
	-- and the baton's blow seed 21's in 0.18.0, and field.king and Choose's own stream seed
	-- 13's in 1.5.0, 964 actions; seed 16 since, 508; the test below covers the crossing.
	-- 1.8.0: on the pitch, with no catch, a seed's match differs more between desktop Lua's
	-- libms, and CI's Linux played one of 16 and 11 to 646 actions, past the budget, where
	-- macOS plays 118 and 317: two short matches, 63 and 85 actions here)
	for _, seed in ipairs { 3, 7 } do
		local s, doc, n = replayed("natural " .. seed, seed, 200)
		expect.eq(s.measured, n, "every action measured")
		expect.eq(#s.drops, 0)
		expect.truthy(lobby.replayOf(doc.match), "the replay kept")
	end
end)

test("the pitch's vectors: every commitAction with sizes is 0.7.2's", function()
	local DIR = "tests/pitch/vectors/"
	local function read(path)
		local f = assert(io.open(path, "rb"))
		local t = f:read("a")
		f:close()
		return t
	end
	local function subst(v, doc)
		if v == "$doc" then return doc end
		if v == "$match" then return (js.isTable(doc) and doc.match) or NULL end
		if v == "$engine" then return tw.engine.version end
		if type(v) ~= "table" or rawequal(v, NULL) then return v end
		local out = setmetatable({}, getmetatable(v))
		for k, x in pairs(v) do out[k] = subst(x, doc) end
		return out
	end
	local index = json.decode(read(DIR .. "index.json"), true)
	local commits = 0
	for _, file in ipairs(index.scenarios) do
		local sc = json.decode(read(DIR .. file), true)
		local doc = sc.start
		local sizes = {}
		logsizeBegin(file)
		for _, step in ipairs(sc.steps) do
			local args = subst(step.args, doc)
			local res = json.decode(kubbCall("pitch." .. step.call, json.encode(args)), true)
			if step.call == "commitAction" then
				lobby.commitAction(args.doc, { n = args.n, seq = args.seq, snap = args.snap, hash = args.hash,
					action = args.action, over = args.over }, sizes)
			end
			if step.keep and not rawequal(res.value, NULL) then doc = res.value end
		end
		commits = commits + count(logsizeFinish()).commits
	end
	expect.truthy(commits > 40, "commit steps checked: " .. commits)
end)

test("docSize without sizes, or for a log that is not an array, is js.asciiSize", function()
	local l = lobby.lobbyOf(nil)
	l.match = json.object { log = json.object { x = "\u{e9}" }, snap = "s" }
	expect.eq(realSize(l, {}), js.asciiSize(l))
	l.match.log = { json.object { a = json.object { t = "caf\u{e9}" }, h = "h1" }, NULL, "x" }
	local sizes = {}
	expect.eq(realSize(l, sizes), js.asciiSize(l))
	-- a different log under the same sizes: measured afresh past the first change
	l.match.log = { l.match.log[1], json.object { a = json.object { t = "\u{1f600}" }, h = "h2" } }
	expect.eq(realSize(l, sizes), js.asciiSize(l))
	l.match.log = {}
	expect.eq(realSize(l, sizes), js.asciiSize(l))
	expect.eq(realSize(l, nil), js.asciiSize(l))
end)

test("the checks ran", function()
	expect.truthy(mine.measured > 630, "actions measured both ways: " .. mine.measured)
	print(string.format("      log budget: %d commits checked, %d measured both ways", mine.commits, mine.measured))
end)
