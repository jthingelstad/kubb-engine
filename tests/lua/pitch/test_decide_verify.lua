-- decide's verify (1.5.0; docs/PITCH.md "A match you do not have to trust"): with verify
-- the pitch says "rebuild" where it said "adopt" for another member's snapshot, and "own"
-- stays "adopt"; without it every answer is the frozen vectors'. The vectors in
-- tests/pitch/vectors-1.5/ are the engine's own (written by the rule each file names, from
-- 012-decide's steps), beside the frozen corpus, which is never edited.
-- tests/node/pitch.test.mjs runs them under wasmoon.
import "session/api"
import "session/json"
import "pitch/js"
local json, js = tw.web.json, tw.shared.js

local DIR = "tests/pitch/vectors-1.5/"

local function readFile(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("a")
	f:close()
	return s
end

local index = json.decode(readFile(DIR .. "index.json"), true)
local total = 0
for _, file in ipairs(index.scenarios) do
	test("1.5 vectors " .. file, function()
		local sc = json.decode(readFile(DIR .. file), true)
		for i, step in ipairs(sc.steps) do
			local argText = json.encode(step.args)
			local res = json.decode(kubbCall("pitch." .. step.call, argText), true)
			if res.error then error(file .. " step " .. i .. ": " .. res.error, 0) end
			local got, want = js.text(res.value), js.text(step.out)
			if got ~= want then error(string.format("%s step %d\n  got:  %s\n  want: %s", file, i, got, want), 0) end
			total = total + 1
		end
	end)
end

test("every 1.5 vector step ran", function() expect.eq(total, index.steps) end)

test("decide: rebuild only for another's snapshot, and only when asked", function()
	local doc = { started = true, match = { n = 1, seq = 5, snap = "s", hash = "h" } }
	local function d(a) return json.decode(kubbCall("pitch.decide", json.encode(a)), true).value end
	expect.eq(d({ ["local"] = { n = 1, seq = 3 }, doc = doc, verify = true }).kind, "rebuild")
	expect.eq(d({ ["local"] = { n = 1, seq = 3 }, doc = doc }).kind, "adopt")
	expect.eq(d({ ["local"] = { n = 1, seq = 3 }, doc = doc, mine = true, verify = true }).kind, "adopt")
	expect.eq(d({ ["local"] = { n = 1, seq = 4 }, doc = doc, with = { n = 1, seq = 5, a = { type = "throw" } },
		verify = true }).kind, "apply")
	local f = json.decode(kubbCall("pitch.features", "{}"), true).value
	expect.truthy(f.applyFrom and f.rebuild and f.togoBlind and f.decideVerify)
	expect.eq(f.engine, tw.shared.lobby.ENGINE)
end)
