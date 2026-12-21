-- The log budget's measure (tests/lua/session/logsize.lua says how): a long match of short
-- throws that crosses LOG_BUDGET, so the log drops at the same action as on 0.7.2.
import "tests/lua/session/logsize"
import "session/json"
import "session/api"
import "pitch/lobby"
import "pitch/js"
local json, lobby, js = tw.web.json, tw.shared.lobby, tw.shared.js
local NULL = json.null
local BUDGET = LOG_BUDGET
-- this file's own commits and measures
local mine = { commits = 0, measured = 0 }
local function count(s) mine.commits, mine.measured = mine.commits + s.commits, mine.measured + s.measured; return s end
local function replayed(...)
	local s, doc, n = logsizeReplayed(...)
	return count(s), doc, n
end

test("a match that crosses LOG_BUDGET drops its log at the same action as 0.7.2", function()
	local s, doc, n = replayed("crossing", 5, 100, 0.3)
	expect.eq(#s.drops, 1, "dropped once")
	local at = s.drops[1]
	expect.eq(s.measured, at, "measured up to the drop, never after")
	expect.truthy(at < n, "actions after the drop: " .. at .. " of " .. n)
	expect.truthy(s.lastKept > 0.99 * BUDGET, "the action before was just under: " .. tostring(s.lastKept))
	expect.eq(doc.match.log, NULL, "no log")
	expect.eq(lobby.replayOf(doc.match), nil, "no replay")
end)

test("the checks ran", function()
	expect.truthy(mine.measured > 440, "actions measured both ways: " .. mine.measured)
	print(string.format("      log budget: %d commits checked, %d measured both ways", mine.commits, mine.measured))
end)
