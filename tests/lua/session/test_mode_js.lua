-- The computer's own actions in every game mode the engine carries (modes/list), and the tests'
-- own, checked again after JavaScript has written them, with the names and levels a computer
-- has (4.0.5). A new mode is covered by being listed. Apart from test_mode_shared for its time.
import "session/api"
import "tests/lua/session/testmode"
import "tests/lua/session/testgames"
tw.web.session.useTune("pointer")
local json, session, trust = tw.web.json, tw.web.session, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local list = {}
for _, id in ipairs(tw.modes.ids()) do
	for _, e in ipairs(tw.modes.get(id).games or { {} }) do list[#list + 1] = { id, e.id } end
end

-- An action as a client or a service sends it on: JavaScript writes the whole float 22.0 as 22,
-- so a check that compares text refuses what the engine itself threw.
local function throughJs(a)
	local text = json.encode(a)
	local sent = text:gsub("(%-?%d+)%.0([,}%]])", "%1%2")
	return json.decode(sent), sent ~= text
end

for _, x in ipairs(list) do
	local variant, game = x[1], x[2]
	test("the computer's actions in " .. variant .. (game and " " .. game or "") .. " still check after JavaScript", function()
		local s = session.new { mode = "match", variant = variant, game = game, seed = 7, start = START, maxTurns = 4,
			cpu = { "A", "B" }, teams = { A = { name = "Club Bot", players = { { name = "Club Bot", level = "club" } } },
				B = { name = "Beginner Bot", players = { { name = "Beginner Bot", level = "beginner" } } } } }
		local start, log, changed = s:snapshot(), {}, false
		for _, st in ipairs(s:cpuPlay().steps) do
			local a, other = throughJs(st.a)
			log[#log + 1], changed = { a = a, h = st.h, from = "m1" }, changed or other
		end
		expect.truthy(changed, "the log has a whole float to lose")
		local _, out = trust.rebuild { start = start, log = log, ctx = { host = "m1", connected = { "m1" } } }
		expect.truthy(out.ok, tostring(out.refusedAt) .. ": " .. tostring(out.why))
		expect.eq(out.snap, s:snapshot())
		local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = s:snapshot(), verify = true }
		expect.truthy(f.ok, tostring(f.why or f.step))
		expect.eq(f.seats.A.vsBot, "beginner", "the level the other side throws at")
		expect.eq(f.seats.B.vsBot, "club")
		expect.eq(f.seats.A.how, f.how)
	end)
end
