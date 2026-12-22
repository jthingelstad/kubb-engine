-- The computer's throws in a race worked out ahead, in slices (4.0.12; docs/SESSION.md "Throws
-- worked out ahead"): every action, its order and its hash are those of throws worked out whole,
-- at any slice size, with several throws in progress at once and a person throwing among them;
-- nothing of a throw shows before it is recorded, and none is long held up.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, slice, race = tw.web.session, tw.web.json, tw.web.slice, tw.speedRace
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

-- One person and n - 1 computers.
local function mixed(game, n, seed)
	local p = manyBots(n, "club")
	p[1] = { name = "Alex" }
	return session.new { mode = "match", variant = "speed", scene = "speedway", seed = seed, start = START, game = game,
		teams = { A = { name = p[1].name, players = { { name = p[1].name } } },
			B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
end

-- The dial's arm for the throw as it is set up, a frame each: pulled back and let go.
local function swing(s)
	local sol = s.ts.sol
	local back = (sol.powerLo + sol.powerHi) / 2
	local out = { 0, -5 }
	for x = -5, -back, -400 / 60 do out[#out + 1] = x end
	for x = -back, sol.release, 2400 / 60 do out[#out + 1] = x end
	for _ = 1, 8 do out[#out + 1] = sol.release end
	return out
end

-- The race played by frames to `till` ms with the person throwing on the dial every `gap` ms;
-- size: steps a slice (nil: unsliced), or a function giving them. Returns { "action hash" }.
local function play(r, till, gap, size, hold)
	r:setControl { lanes = { "A" }, cpu = true }
	local out, arms, at = {}, nil, 1
	local job, waiting, most = nil, nil, 0
	local function steps() return type(size) == "function" and size() or size end
	for f = 1, till * 60 // 1000 do
		local now = f * 1000 // 60
		if job then
			-- the person's own throw first, then the computer's behind it
			slice.resume(job, { steps = 600 })
			r:workAhead({ steps = steps() }, true)
			if job.done then
				out[waiting] = out[waiting] .. job.result.hash
				job = nil
			end
		else
			local arm
			if r:need().kind == "throw" and now >= r.race.rec.A.known + gap then
				if not arms then arms, at = swing(r.lanes.A), 1 end
				arm = arms[at]; at = math.min(at + 1, #arms)
			end
			local o = r:frame { dt = 1 / 60, now = now, arm = arm, slice = size and { steps = steps() } or nil }
			for i, a in ipairs(o.actions) do
				if a.lane == "A" then arms = nil end
				out[#out + 1] = json.encode(a) .. " " .. (o.hashes[i] or "")
				if not o.hashes[i] then waiting = #out end
			end
			if o.later then job = slice.new("own", o.later) end
		end
		local n = 0
		for _, L in ipairs(r.race.lanes) do
			local A = r.lanes[L].ahead
			if A and A.job.slices > 0 then n = n + 1 end
		end
		most = math.max(most, n)
		if r.race.phase == "over" then break end
	end
	return out, most
end

test("a person among computers: the same actions, order and hashes at any slice size", function()
	for _, c in ipairs { { "many", 6, 31, 24000 }, { nil, 4, 12, 24000 } } do
		local whole = play(mixed(c[1], c[2], c[3]), c[4], 700)
		local mine = 0
		for _, s in ipairs(whole) do if s:find('"lane":"A"', 1, true) then mine = mine + 1 end end
		expect.truthy(mine >= 3 and #whole > mine + 5, "a race of both: " .. mine .. " of " .. #whole)
		local rng = tw.autothrow.rng(9)
		for name, size in pairs { ["1"] = 1, ["40"] = 40, ["5000"] = 5000,
			random = function() return math.floor(rng.next() ^ 4 * 900) end } do
			local got = play(mixed(c[1], c[2], c[3]), c[4], 700, size)
			-- (a throw due in the last moments may still wait for its world)
			expect.truthy(#got >= #whole - 3 and #got <= #whole, name .. " steps: " .. #got .. " of " .. #whole)
			for i, s in ipairs(got) do expect.eq(s, whole[i], name .. " steps, action " .. i) end
		end
	end
end)

test("eight throws in progress at once, a few steps each in turn, are the throws run whole", function()
	for _, game in ipairs { "many", "kingrace" } do
		local players = manyBots(8, "pro")
		local function new()
			local r = manyRace(players, 47)
			if game == "many" then return r end
			local o = json.decode(json.encode(r.opts))
			o.game = nil
			o.variantOptions = { players = players }
			o.mode, o.variant = "match", "speed"
			return session.new(o)
		end
		local whole, turns = new(), new()
		expect.eq(whole:hash(), turns:hash())
		local rng = tw.autothrow.rng(5)
		local most, throws = 0, 0
		for _ = 1, 70 do
			local h = turns:hash()
			local open = 0
			for _ = 1, 30 do
				open = 0
				for _, L in ipairs(turns.race.lanes) do
					local a, s = turns:cpuNext(L), turns.lanes[L]
					if a and a.type == "throw" then
						local A = s.ahead
						if not A or not s:aheadIs(A, a) then A = s:throwAhead(a) end
						if not A.job.done then slice.resume(A.job, { steps = 1 + math.floor(rng.next() * 9) }); open = open + 1 end
					end
				end
				most = math.max(most, open)
			end
			expect.eq(turns:hash(), h, "working ahead changes nothing")
			local best
			for _, L in ipairs(whole.race.lanes) do
				local a = whole:cpuNext(L)
				if a and (not best or a.t < best.t) then best = a end
			end
			if not best then break end
			local x, y = whole:apply(best), turns:apply(json.decode(json.encode(best)))
			expect.truthy(x.ok and y.ok)
			expect.eq(turns:hash(), whole:hash(), game .. ": the hash")
			expect.eq(json.encode(y.recording), json.encode(x.recording), game .. ": the recording")
			if x.recording then
				throws = throws + 1
				expect.eq(json.encode(turns:showAt(0.4, best.lane)), json.encode(whole:showAt(0.4, best.lane)))
			end
			-- the texts kept for the hash are the lanes'
			expect.eq(json.encode(turns:snapshotTable()), turns:snapshot())
		end
		expect.truthy(most >= (game == "many" and 8 or 6), "in progress at once: " .. most)
		expect.truthy(throws > 25, throws .. " throws")
	end
end)

test("nothing of a throw worked out ahead shows before it is recorded", function()
	local r = mixed("many", 5, 8)
	r:setControl { lanes = { "A" }, cpu = true }
	r:setClock(0)
	local function shown() return json.encode { r:view(), r:need(), r:snapshot(), r:showAt(0.3, "B") or false } end
	local before = shown()
	for _ = 1, 40 do r:workAhead({ steps = 400 }) end
	for _, L in ipairs { "B", "C", "D", "E" } do expect.truthy(r.lanes[L].ahead.job.done, L .. " is worked out") end
	expect.eq(shown(), before)
	-- a restore has none, and throws the same
	local x = session.restore(r:snapshot())
	local a = r:cpuNext("B")
	expect.truthy(r:apply(a).ok and x:apply(a).ok)
	expect.eq(x:hash(), r:hash())
end)

test("a throw worked out for another set-up, or for another action, is never used", function()
	local r, x = mixed("many", 3, 14), mixed("many", 3, 14)
	local a = r:cpuNext("B")
	local other = json.decode(json.encode(a))
	other.launch.speed = other.launch.speed * 0.9
	local s = r.lanes.B
	slice.resume(s:throwAhead(other).job, "all")
	expect.eq(s:aheadIs(s.ahead, a), false)
	expect.truthy(r:apply(a).ok and x:apply(json.decode(json.encode(a))).ok)
	expect.eq(r:hash(), x:hash())
	expect.eq(r.lanes.B.ahead, nil)
end)

test("behind, they go in one a frame, all at once when a second late, and only where they are thrown for", function()
	local r, x = mixed("many", 5, 8), mixed("many", 5, 8)
	r:setControl { lanes = { "A" }, cpu = true }
	x:setControl { lanes = { "A" }, cpu = true }
	r:setClock(0)
	for _ = 1, 40 do r:workAhead({ steps = 400 }) end
	local last = 0
	for _, L in ipairs { "B", "C", "D", "E" } do last = math.max(last, r:cpuNext(L).t) end
	local first = last
	for _, L in ipairs { "B", "C", "D", "E" } do first = math.min(first, r:cpuNext(L).t) end
	-- every lane's first throw is due: one a frame while none is a second late
	local want = x:frame({ dt = 0.016, now = first + 900 }).actions
	expect.truthy(#want >= 2, #want .. " due within 900 ms")
	for _, a in ipairs(want) do
		local got = r:frame({ dt = 0.016, now = first + 900, slice = { steps = 1 } }).actions
		expect.eq(#got, 1)
		expect.eq(json.encode(got[1]), json.encode(a))
	end
	expect.eq(r:hash(), x:hash())
	local late = 30000
	local all, got = x:frame({ dt = 0.016, now = late }), r:frame({ dt = 0.016, now = late, slice = { steps = 1 } })
	expect.truthy(#all.actions > 4 and #got.actions > 4)
	for i, a in ipairs(got.actions) do
		expect.eq(json.encode(a), json.encode(all.actions[i]))
		expect.eq(got.hashes[i], all.hashes[i])
	end
	-- a client that does not throw for the computer works nothing out
	local y = mixed("many", 5, 8)
	y:setControl { lanes = { "A" }, cpu = false }
	y:frame({ dt = 0.016, now = 16, slice = { steps = 300 } })
	for _, L in ipairs(y.race.lanes) do expect.eq(y.lanes[L].ahead, nil) end
end)

test("on a clock: this client's own throw has its slice first, and a due throw never waits long", function()
	local ms = 0
	__kubbClock = function() ms = ms + 0.05; return ms end
	local ok, err = pcall(function()
		local r = mixed("many", 6, 31)
		r:setControl { lanes = { "A" }, cpu = true }
		local late, n = 0, 0
		for f = 1, 60 * 20 do
			ms = math.max(ms, f * 1000 / 60)
			local now = f * 1000 // 60
			for _, a in ipairs(r:frame({ dt = 1 / 60, now = now, slice = { budgetMs = 4 } }).actions) do
				late, n = math.max(late, now - a.t), n + 1
			end
		end
		expect.truthy(n > 10, n .. " actions")
		expect.truthy(late <= race.AHEAD.hold + 20, "late by " .. late)
		-- far from due, nothing is spent behind this client's own throw
		local y = mixed("many", 6, 31)
		y:setControl { lanes = { "A" }, cpu = true }
		y:setClock(-60000)
		y:workAhead({ budgetMs = 4 }, true)
		local t0 = ms
		y:workAhead({ budgetMs = 4 }, true)
		expect.truthy(ms - t0 < 4, "spent " .. ms - t0)
	end)
	__kubbClock = nil
	if not ok then error(err, 0) end
end)
