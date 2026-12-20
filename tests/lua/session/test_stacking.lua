-- Kubb Stacking through the session (3.3.0, core/rules "Kubb Stacking"): the option is
-- in the snapshot only when on, a stack stands at its height in the pieces a client
-- draws, and a match with stacks restores to the same hashes.
import "session/session"
import "session/json"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local START = { year = 2026, month = 12, day = 20, hour = 12, min = 0 }

local function opts(stacking)
	return { mode = "match", seed = 2001, start = START, cpu = "both", maxTurns = 5, stacking = stacking }
end

-- A stacked kubb of the match: its id and the id under it, or nil.
local function stacked(s)
	for _, k in ipairs(s.m.game:onPitch()) do
		if k.pose.stack and k.pose.standing then return k.id, k.pose.stack end
	end
end

test("off is the match it always was: no stacking in the snapshot", function()
	local a = session.new(opts(nil))
	local b = session.new(opts(false))
	local c = session.new(opts("off"))
	expect.eq(a:hash(), b:hash())
	expect.eq(a:hash(), c:hash())
	expect.truthy(not a:snapshot():find("stacking", 1, true))
	local on = session.new(opts(true))
	expect.truthy(on:hash() ~= a:hash())
	expect.eq(session.new(opts("on")):hash(), on:hash())
	expect.truthy(session.startCheck(on:snapshot()))
end)

test("a stack stands at its height between throws, and restores hash for hash", function()
	local s = session.new(opts(true))
	local seen
	for _ = 1, 200 do
		if s:need().kind ~= "throw" then break end
		s:applyThrow(s:cpuAction())
		local top, under = stacked(s)
		if top and s:need().kind == "throw" then
			local items = s:pitchItems()
			local it, base = nil, nil
			for _, x in ipairs(items) do
				if x.id == top then it = x end
				if x.id == under then base = x end
			end
			expect.truthy(it and base)
			expect.truthy(not it.toppled)
			-- end to end: its centre a kubb's length above the one under it
			expect.near(it.z - base.z, 2 * tw.body.kinds.kubb.hz, 0.01)
			local copy = session.restore(s:snapshot())
			expect.eq(copy:hash(), s:hash())
			seen = true
			break
		end
	end
	expect.truthy(seen)
end)
