-- A match of turns on a server (4.2.0; docs/SESSION.md "A race on a server"): the computers' throws one at
-- a time, a person's checked, and how long each lasts in place of its recording.
import "session/session"
import "session/json"
import "session/trust"
tw.web.session.useTune("pointer")
local session = tw.web.session
local START = { year = 2026, month = 12, day = 27, hour = 12, min = 0 }

test("cpuPlay { most = 1 } plays one step at a time, the same as all at once", function()
	local a = session.new { mode = "match", seed = 17, start = START, cpu = "both", maxTurns = 4 }
	local b = session.restore(a:snapshot())
	local whole, n = a:cpuPlay { recordings = true }.steps, 0
	while true do
		local r = b:cpuPlay { most = 1 }
		if #r.steps == 0 then break end
		n = n + 1
		expect.eq(#r.steps, 1)
		expect.eq(r.steps[1].h, whole[n].h)
		expect.eq(r.steps[1].recording, nil)
		if whole[n].recording then
			expect.truthy(r.steps[1].seconds > 0)
			expect.eq(r.steps[1].seconds, whole[n].recording.duration)
		end
	end
	expect.eq(n, #whole)
end)

test("applyFrom { recording = false } gives the throw's seconds, and the same match", function()
	local a = session.new { mode = "match", seed = 17, start = START, cpu = "both", maxTurns = 4 }
	local b = session.restore(a:snapshot())
	local act = a:cpuPlay { most = 1 }.steps[1].a
	local c = session.restore(b:snapshot())
	local o = { from = "h", ctx = { host = "h" }, check = true }
	local full = tw.web.trust.apply(b, act, o)
	expect.truthy(full.ok and full.recording and full.seconds == nil)
	o.recording = false
	local r = tw.web.trust.apply(c, act, o)
	expect.truthy(r.ok)
	expect.eq(r.recording, nil)
	expect.eq(r.seconds, full.recording.duration)
	expect.eq(c:hash(), b:hash())
	expect.eq(c:hash(), a:hash())
end)
