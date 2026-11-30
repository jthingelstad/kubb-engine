local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local forensics = dofile(here .. "/../../tools/gym/forensics.lua")
local physcheck = dofile(here .. "/../../tools/physcheck.lua")
local world = tw.world

local function launch()
	local w = world.new { surface = "grass", stakes = false }
	world.launchBaton(w, 0, 0, 0, 30, 5, 1, 0, "probe")
	return w
end

local function checkAtLimit(reason, limit, sleepTime)
	local t = world.tune
	local oldLimit, oldSleep = t.maxTime, t.sleepTime
	t.maxTime, t.sleepTime = limit, sleepTime
	local ok, err = pcall(function()
		local rec, res = forensics.run(launch(), {})
		expect.eq(res.completion, reason)
		expect.near(res.time, limit, 1e-9)
		expect.eq(rec.timedOut, reason == "deadline" or nil, "Gym timedOut")

		local monitored, findings = physcheck.run(launch())
		expect.eq(monitored.completion, reason)
		expect.eq(monitored.steps, res.steps)
		local noRest = false
		for _, f in ipairs(findings) do
			if f.check == "rest" and f.sub == "no rest" then noRest = true end
		end
		expect.eq(noRest, reason == "deadline", "fuzzer no-rest finding")
	end)
	t.maxTime, t.sleepTime = oldLimit, oldSleep
	assert(ok, err)
end

test("an awake baton at the deadline is reported by both diagnostics", function()
	checkAtLimit("deadline", 12, 20)
end)

test("a baton that falls asleep on the last step is reported at rest", function()
	local w = launch()
	world.run(w)
	expect.eq(world.completion(w), "rest")
	checkAtLimit("rest", w.time, world.tune.sleepTime)
end)
