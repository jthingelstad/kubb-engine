-- What each answer to a training call is worth (docs/TRAINING.md "The evidence"): the driver
-- tools/training.mjs runs under wasmoon. trainingEvidence(id, step, choice, turns): a computer
-- team (Pro) attacks the drill's kubbs with six batons, its first thrown from the answer's
-- spot, `turns` seeded turns; then one of its own first batons, a typical one, kept for
-- WATCH. A measuring tool: it changes nothing in the engine.
import "session/session"
local session, T = tw.web.session, tw.training
local START = { year = 2026, month = 12, day = 2, hour = 10, min = 0 }
-- The set-ups were chosen on seeds from 5000; what is published is measured on others.
local SEED <const> = 20000
local IDS = { "a1", "a2", "a3", "a4", "a5", "b1", "b2", "b3", "b4", "b5" }

-- One turn: the batons it took (7: not cleared), what the first took and the first's action;
-- nil when the king fell.
local function turn(field, line, stance, seed)
	local s = session.new { mode = "match", cpu = "both", computer = "pro", seed = seed, scene = "day",
		surface = "grass", set = "classic", first = "A", start = START, raising = "auto", opening = "six" }
	local g = s.m.game
	for i, p in ipairs(field) do
		local k = g.kubbs[IDS[i]]
		k.kind, k.half, k.established = "field", "B", true
		k.pose = { x = p.x, y = p.y, standing = true, angle = 0 }
	end
	for _, id in ipairs(IDS) do
		local k = g.kubbs[id]
		if k.kind == "base" and k.half == "B" then k.where = "hand" end
	end
	s:advance()
	local decide, first, launch = tw.cpu.decide, nil, nil
	for b = 1, 6 do
		tw.cpu.decide = function(st, r, l)
			st.forwardY = line
			local d = decide(st, r, l)
			if b == 1 then
				local it = d.intent
				it.on, it.tx, it.ty, it.standY, it.stance = IDS[1], field[1].x, field[1].y, line, stance
			end
			return d
		end
		local before, act = #g:fieldKubbs("B"), nil
		for _ = 1, 1200 do
			local f = s:frame { dt = 1 / 60 }
			if f.action then act = f.action break end
		end
		tw.cpu.decide = decide
		assert(act, "no throw")
		local left = #g:fieldKubbs("B")
		if b == 1 then
			assert(math.abs(act.stance.x - stance.x) < 1e-3 and math.abs(act.stance.y - line) < 1e-3, "not from the spot")
			first, launch = before - left, act
		end
		if g.phase == "over" then return nil end
		if left == 0 then return b, first, launch end
		if g.turn ~= 1 or b == 6 then return 7, first, launch end
	end
end

-- What the baton does thrown again on the drill's own pitch: how many fell, or nil.
local function again(id, step, choice, e)
	local s = session.new { mode = "practice", training = { id = id, step = step } }
	s.training.phase, s.training.choice = "over", choice
	local answers = {}
	for _, c in ipairs(T.byId(id).choices) do answers[c.id] = { batons = 0, takes = 0 } end
	answers[choice] = { batons = 0, takes = 0, launch = e.launch, aim = e.aim }
	T.evidence.drills = { [id] = { [step] = answers } }
	local r = s:apply { type = "training", act = "watch", choice = choice }
	assert(r.ok, r.why)
	for _, x in ipairs(r.recording.result.toppled) do if x == "king" then return nil end end
	return r.recording.result.legal and r.recording.result.down or nil
end

function trainingEvidence(id, step, choice, turns)
	local d = T.byId(id)
	local st = d.steps[step]
	local field = {}
	for _, p in ipairs(d.set(st, 1).pieces) do if p.kind == "kubb" then field[#field + 1] = p end end
	local stance, all, count = d.stance(st, choice), {}, {}
	local king = 0
	for i = 1, turns do
		local n, k, act = turn(field, st.line, stance, SEED + i * 13)
		if n then all[#all + 1] = { n = n, k = k, act = act }; count[k] = (count[k] or 0) + 1 else king = king + 1 end
	end
	local mean, takes, var = 0, 0, 0
	for _, t in ipairs(all) do mean, takes = mean + t.n / #all, takes + t.k / #all end
	for _, t in ipairs(all) do var = var + (t.n - mean) ^ 2 end
	local mode = 0
	for k, c in pairs(count) do if c > (count[mode] or 0) or (c == count[mode] and k < mode) then mode = k end end
	local out = { batons = mean, ci = 1.96 * math.sqrt(var / (#all - 1) / #all), takes = takes, turns = #all, king = king, shows = mode }
	for _, t in ipairs(all) do
		if t.k == mode then
			local e = { launch = t.act.launch, aim = { x = t.act.target.x, y = t.act.target.y, on = "b1" } }
			if again(id, step, choice, e) == mode then out.launch, out.aim = e.launch, e.aim break end
		end
	end
	assert(out.launch, "no typical baton to watch")
	return tw.web.json.encode(out)
end
