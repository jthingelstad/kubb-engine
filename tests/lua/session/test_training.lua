-- The training drills (training/, docs/TRAINING.md): each played to its end, the marking,
-- what a run refuses, and the rule that a call is only asked when its answers differ.
import "session/session"
import "session/api"
import "session/json"
tw.web.session.useTune("pointer")
local session, json, throw, T = tw.web.session, tw.web.json, tw.web.throw, tw.training

local function run(id, step) return session.new { mode = "practice", training = { id = id, step = step } } end
local function call(s, choice) return s:apply { type = "training", act = "call", choice = choice } end

-- The plan's clean swing at what is aimed at; o.wide misses everything, o.legal = false is a
-- helicopter, o.at throws at a kubb by id.
local function baton(s, o)
	o = o or {}
	local ts = s.ts
	if o.at then for _, it in ipairs(ts.items) do if it.id == o.at then s:setTarget(it.x, it.y, true) end end end
	ts.nerves = false
	local r = {}
	for k, v in pairs(throw.CLEAN) do r[k] = v end
	r.back, r.releaseAngle = ts.sol.back, ts.sol.release
	local L, how = throw.playerLaunch(ts, r)
	local a = json.decode(json.encode(s:throwAction(L, how, { back = r.back, stop = r.releaseAngle, verdicts = L })))
	if o.wide then a.launch.swivel = 1.2 end
	if o.legal == false then a.launch.legal = false end
	return s:apply(a), a
end
local function view(s) return s:need().training end

test("training: a call is asked only when its answers differ, on this engine and these set-ups", function()
	expect.eq(T.evidence.match, session.matchEngine, "run `make training`: the evidence is another engine's")
	expect.eq(T.evidence.signature, T.signature(), "run `make training`: a set-up changed")
	local asked = 0
	for _, d in ipairs(T.list) do
		for _, step in ipairs(d.choices and T.STEPS or {}) do
			local best = T.best(d.id, step)
			local e = T.answers(d.id, step)
			for _, c in ipairs(d.choices) do
				asked = asked + 1
				expect.truthy(e[c.id].turns >= 78, "turns enough")
				if not T.right(d.id, step, c.id) then
					local what = d.id .. "." .. step .. "." .. c.id
					expect.truthy(e[c.id].batons - e[best].batons >= T.CLEAR, what .. " costs half a baton")
					expect.truthy(e[c.id].batons - e[c.id].ci > e[best].batons + e[best].ci, what .. " is told apart")
				end
			end
		end
	end
	expect.eq(asked, 9)
	for _, step in ipairs(T.STEPS) do expect.eq(T.best("across", step), "across") end
end)

test("training: every drill has its three steps, a reason and a goal it can reach", function()
	local list = json.decode(kubbCall("training.list", "{}")).drills
	expect.eq(#list, 3)
	for _, d in ipairs(list) do
		expect.eq(#d.steps, 3)
		expect.truthy(T.reasons[d.reason], d.id .. " ends on a reason")
		for _, st in ipairs(d.steps) do
			expect.truthy(st.goal <= st.of and #st.ask > 0)
			-- a posted figure is only the real set-up's
			if st.id ~= "real" then expect.eq(#st.marks, 0) end
		end
	end
end)

test("training: Step across: the call, the baton from that spot, the reason", function()
	local s = run("across")
	local n = s:need()
	expect.eq(n.kind, "training")
	expect.eq(n.training.phase, "call")
	expect.eq(n.training.choices[1].batons, nil, "nothing gives the answer away")
	expect.eq(n.training.reason, nil)
	expect.eq(baton(s).ok, false, "no baton before the call")
	expect.eq(call(s, "nowhere").ok, false)
	expect.eq(call(s, "across").ok, true)
	expect.eq(call(s, "behind").ok, false, "one call a run")
	expect.eq(s:need().kind, "throw")
	expect.near(s.ts.playerX, -1.3, 1e-6)
	-- the spot is the call's: nothing walks from it
	s:setStance(2, 0); s:setStance()
	s:frame { dt = 0.1, walk = { dx = 1, dy = 0 } }
	expect.near(s.ts.playerX, -1.3, 1e-6)
	baton(s)
	local v = view(s)
	expect.eq(v.phase, "over")
	expect.eq(v.call.right, true)
	expect.eq(v.met, v.score == 2)
	expect.eq(v.reason.who, "Kyle Weakland")
	expect.truthy(v.reason.url:find("^https://"))
	expect.eq(baton(s).ok, false, "one baton")
end)

test("training: luck and a miss never touch the call", function()
	local s = run("across")
	call(s, "across"); baton(s, { wide = true })
	local v = view(s)
	expect.eq(v.score, 0); expect.eq(v.met, false); expect.eq(v.call.right, true)
	s = run("across")
	call(s, "behind"); baton(s)
	expect.eq(view(s).call.right, false)
	expect.eq(view(s).call.best, "across")
end)

test("training: an answer can be watched once the run is over, and counts for nothing", function()
	local s = run("across", "closer")
	local function watch(c) return s:apply { type = "training", act = "watch", choice = c } end
	expect.eq(watch("across").ok, false, "not before the call")
	call(s, "half"); baton(s, { wide = true })
	local before = json.encode(view(s).batons)
	for _, c in ipairs { "across", "behind", "across" } do
		local r = watch(c)
		expect.eq(r.ok, true)
		expect.truthy(r.recording.frames > 10)
		local v = view(s)
		expect.eq(v.phase, "over"); expect.eq(json.encode(v.batons), before); expect.eq(v.watch, c)
	end
	expect.eq(watch("nowhere").ok, false)
	s:reset()
	expect.eq(view(s).phase, "call"); expect.eq(view(s).n, 0); expect.eq(view(s).step, "closer")
end)

test("training: Step back gives every baton its own kubb and its own pitch", function()
	for _, step in ipairs(T.STEPS) do
		local s = run("back", step)
		local last
		for i = 1, 6 do
			expect.eq(view(s).phase, "throw"); expect.eq(view(s).n, i - 1)
			expect.eq(s.ts.markerOnId, "b" .. i)
			local standing = 0
			for _, it in ipairs(s.ts.items) do
				expect.truthy(it.kind == "kubb" and not it.toppled, "a clean pitch")
				standing = standing + 1
			end
			expect.eq(standing, 7 - i)
			if last then expect.truthy(step == "tighter" and s.ts.markerY < last or step ~= "tighter" and s.ts.markerY > last) end
			last = s.ts.markerY
			baton(s, { wide = i == 3 })
		end
		local v = view(s)
		expect.eq(v.phase, "over"); expect.eq(#v.batons, 6); expect.eq(v.batons[3], 0)
		expect.truthy(v.score >= 4, "the clean swing takes them: " .. v.score)
		expect.eq(v.met, false)
	end
end)

test("training: Forty-two starts at an end, keeps the aim after a miss and stops at six", function()
	local s = run("fortytwo")
	expect.eq(s.ts.markerOnId, "b1", "an end first, never the middle")
	s:setTarget(1, 8, true)
	baton(s, { wide = true })
	expect.eq(s.ts.markerOnId, "b4", "a miss leaves the aim where it was")
	for _ = 2, 6 do if view(s).phase == "throw" then baton(s) end end
	local v = view(s)
	expect.eq(v.phase, "over"); expect.eq(v.goal, 3); expect.eq(v.marks[2].who, "Chris Hodges")
	local lying = 0
	for _, it in ipairs(s.ts.items) do if it.kind == "kubb" and it.toppled then lying = lying + 1 end end
	expect.eq(v.score, lying)
	-- from 2 m in on the closer step
	expect.near(run("fortytwo", "closer").ts.playerY, 2, 1e-6)
end)

test("training: the marking: the king, a helicopter, the kubb called", function()
	local s = run("fortytwo")
	for _, it in ipairs(s.ts.items) do if it.kind == "king" then s.ts.targetIds = { "king" } end end
	throw.afterRest(s.ts)
	baton(s, { at = "king" })
	local v = view(s)
	expect.eq(v.king, true); expect.eq(v.phase, "over"); expect.eq(v.met, false); expect.eq(v.score, 0)

	s = run("across", "closer"); call(s, "across")
	local r = baton(s, { legal = false })
	expect.truthy(r.recording.result.down > 0, "it did knock some")
	expect.eq(view(s).score, 0)
	for _, it in ipairs(s.ts.items) do if it.kind == "kubb" then expect.eq(it.toppled, false) end end

	local st = { called = true }
	expect.eq(T.byId("fortytwo").count(st, 1, { "b2" }, "b1"), 0)
	expect.eq(T.byId("fortytwo").count(st, 1, { "b1", "b2" }, "b1"), 1)
end)

test("training: a run comes back whole from a report's checkpoint", function()
	for _, x in ipairs { { "across", "real", 1 }, { "back", "tighter", 4 }, { "fortytwo", "real", 4 } } do
		local s = run(x[1], x[2])
		if x[1] == "across" then call(s, "half") end
		for _ = 2, x[3] do baton(s) end
		local out, a = baton(s)
		local back = session.restorePractice(s.practiceBefore)
		local got = back:apply(a)
		expect.eq(json.encode(got.recording), json.encode(out.recording), x[1])
		expect.eq(json.encode(view(back)), json.encode(view(s)), x[1])
	end
end)

test("training: open practice is as it was, and a run refuses what would change its pitch", function()
	local p = session.new { mode = "practice" }
	expect.eq(p:need().kind, "throw"); expect.eq(p:need().training, nil)
	expect.eq(p:apply({ type = "training", act = "call", choice = "across" }).ok, false)
	expect.truthy(not pcall(session.new, { mode = "practice", training = { id = "nothing" } }))
	expect.truthy(not pcall(session.new, { mode = "practice", training = { id = "back", step = "easy" } }))
	expect.truthy(not pcall(session.new, { mode = "practice", surface = "sand", training = { id = "back" } }))
	local s = run("back")
	expect.truthy(not pcall(s.setDrill, s, true)); expect.truthy(not pcall(s.setSurface, s, "sand"))
end)
