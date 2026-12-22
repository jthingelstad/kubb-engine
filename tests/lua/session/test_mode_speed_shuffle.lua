-- Lanes commute (docs/notes/races.md): a race's log in any mix of its lanes, each lane's own
-- actions in their order and the close last, with no hash per action, ends in the same
-- snapshot byte for byte. Both race games, King Race and Kubb 99, at 2, 4 and 8 computer
-- lanes. The pitch's race order (a throw placed as it arrives) rests on this.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function race(game, n, seed)
	local p = {}
	for i = 1, n do p[i] = { name = "Bot " .. string.char(64 + i), level = "club", cpu = true } end
	return session.new { mode = "match", variant = "speed", scene = "speedway", seed = seed, start = START,
		game = game,
		teams = { A = { name = p[1].name, players = { { name = p[1].name } } },
			B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
end

-- a small seeded generator (no math.random in a test that must give the same mixes)
local function rng(seed)
	local x = seed
	return function(n)
		x = (x * 1103515245 + 12345) % 2147483648
		return x % n + 1
	end
end

-- One mix: lanes drawn at random, each giving its next action; actions with no lane (the
-- close) after all of them.
local function mix(log, draw)
	local queues, order, tail = {}, {}, {}
	for _, a in ipairs(log) do
		if a.lane then
			if not queues[a.lane] then queues[a.lane] = {}; order[#order + 1] = a.lane end
			local q = queues[a.lane]
			q[#q + 1] = a
		else
			tail[#tail + 1] = a
		end
	end
	local out, left = {}, {}
	for _, L in ipairs(order) do left[#left + 1] = L end
	local pos = {}
	while #left > 0 do
		local k = draw(#left)
		local L = left[k]
		pos[L] = (pos[L] or 0) + 1
		out[#out + 1] = queues[L][pos[L]]
		if pos[L] == #queues[L] then table.remove(left, k) end
	end
	for _, a in ipairs(tail) do out[#out + 1] = a end
	return out
end

local MIXES = { [2] = 12, [4] = 6, [8] = 3 }

for _, game in ipairs { "kingrace", "many" } do
	for _, n in ipairs { 2, 4, 8 } do
		test(game .. " at " .. n .. " lanes: every mix of the lanes ends in one snapshot", function()
			local r = race(game ~= "kingrace" and game or nil, n, 40 + n)
			local start = r:snapshot()
			local log = {}
			for _, st in ipairs(r:cpuPlay {}.steps) do log[#log + 1] = json.decode(json.encode(st.a)) end
			expect.eq(r.race.phase, "over")
			local want = r:snapshot()
			local draw = rng(n * 7919 + #log)
			local differ = 0
			for k = 1, MIXES[n] do
				local m = mix(log, draw)
				local x = session.restore(start)
				local same = true
				for i, a in ipairs(m) do
					if a ~= log[i] then same = false end
					local res = x:apply(json.decode(json.encode(a)))
					expect.truthy(res.ok, game .. " " .. n .. " mix " .. k .. " action " .. i .. ": " .. tostring(res.why))
				end
				if not same then differ = differ + 1 end
				expect.eq(x:snapshot(), want, game .. " " .. n .. " mix " .. k)
			end
			expect.truthy(differ > 0, "the mixes are not the log's own order")
		end)
	end
end
