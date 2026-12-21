-- The log budget's measure (tests/lua/session/logsize.lua says how): a long match of short
-- throws that ends just under LOG_BUDGET, so the whole log is kept, measured exactly.
import "tests/lua/session/logsize"
import "session/json"
import "session/api"
import "pitch/lobby"
import "pitch/js"
local json, lobby, js = tw.web.json, tw.shared.lobby, tw.shared.js
local BUDGET = LOG_BUDGET
-- this file's own commits and measures
local mine = { commits = 0, measured = 0 }
local function count(s) mine.commits, mine.measured = mine.commits + s.commits, mine.measured + s.measured; return s end
local function replayed(...)
	local s, doc, n = logsizeReplayed(...)
	return count(s), doc, n
end

test("a match that ends just under LOG_BUDGET keeps its log, measured exactly", function()
	local s, doc, n = replayed("just under", 5, 98, 0.3)
	expect.truthy(n > 500, "a long match: " .. n)
	expect.eq(s.measured, n, "every action measured")
	expect.eq(#s.drops, 0, "never dropped")
	expect.truthy(s.maxKept > 0.97 * BUDGET, "just under: " .. s.maxKept .. " of " .. BUDGET)
	expect.eq(#doc.match.log, n, "the whole log kept")
	expect.truthy(lobby.replayOf(doc.match), "the replay kept")
end)

test("the checks ran", function()
	expect.truthy(mine.measured > 430, "actions measured both ways: " .. mine.measured)
	print(string.format("      log budget: %d commits checked, %d measured both ways", mine.commits, mine.measured))
end)
