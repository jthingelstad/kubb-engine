-- A computer that tries throws first (cpu.tune.rehearse, core/rehearse), switched on here: a
-- watched match, a fast one and a shared match's check all make the very same throws, and a
-- frame thinks only a little at a time. Few tries each, so the file stays quick.
import "tests/lua/session/helpers"
import "session/check"
local cpu, json = tw.cpu, tw.web.json
local session, check = tw.web.session, tw.web.check

local function on(fn)
	local t = cpu.tune.rehearse
	local was, tries = t.on, t.tries
	t.on, t.tries = 1, 2
	local ok, err = pcall(fn)
	t.on, t.tries = was, tries
	if not ok then error(err, 0) end
end

tw.web.session.useTune("pointer")
local START = { year = 2027, month = 1, day = 2, hour = 12, min = 0 }
local function game(seed)
	return session.new { mode = "match", seed = seed, start = START, cpu = "both", maxTurns = 6 }
end

test("rehearsing: a watched match, its check and the fast one agree, throw for throw", function()
	on(function()
		local a, b = game(41), game(41)
		local thought, changed, n = 0, 0, 0
		while n < 24 and a:need().kind == "throw" do
			local want = check.cpuAction(a)
			local o
			for _ = 1, 2000 do
				o = a:frame { dt = 1 / 60 }
				if a.cpuThinks then thought = thought + 1 end
				if o.action then break end
			end
			expect.truthy(o.action, "the computer threw")
			expect.truthy(check.same(o.action, want), "throw " .. n .. " is the one the check makes")
			local why = a:reasons()
			if why and why.play == "field.sure" then changed = changed + 1 end
			n = n + 1
		end
		local r = b:cpuPlay { most = n }
		expect.eq(#r.steps, n)
		expect.eq(b:hash(), a:hash(), "the fast match ends on the watched one's hash")
		expect.truthy(thought > 0, "thinking took more than a frame")
		print("rehearsing: " .. changed .. " of " .. n .. " throws changed, " .. thought .. " frames thinking")
	end)
end)
