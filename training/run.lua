-- One run of a training drill (docs/TRAINING.md), as a practice session carries it
-- (session.new { mode = "practice", training = { id, step } }; s.training). It holds what
-- was called and what each baton did, and says what comes next; the session sets the
-- pieces up and throws. Everything here is plain data, so a checkpoint keeps it whole.
--
-- phase: "call" (an answer is owed), "throw", "over". The call and the throw are marked
-- apart: a right call with a missed baton is still a right call.
import "core/tw"
import "training/drills"
import "training/reasons"
import "training/evidence"
import "session/fnv"

local T = tw.training
T.RIGHT_WITHIN = 0.3   -- batons: an answer this near the best one is right too
T.CLEAR = 0.5          -- batons: the least a wrong answer must cost for a call to be asked

local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = copy(x) end
	return o
end

function T.new(o)
	if type(o) ~= "table" then error("new: training wants { id, step }", 0) end
	local d = T.byId(o.id)
	if not d then error("new: no training drill " .. tostring(o.id), 0) end
	local step = o.step == nil and "real" or o.step
	if not d.steps[step] then error("new: " .. d.id .. " has no step " .. tostring(step), 0) end
	return { id = d.id, step = step, phase = d.kind == "call" and "call" or "throw", n = 0, score = 0, batons = {} }
end

local function def(r) local d = T.byId(r.id) return d, d.steps[r.step] end

-- The evidence for each answer: { [choice] = { batons, ci, takes, right, launch } }.
function T.answers(id, step)
	local e = T.evidence.drills[id]
	return e and e[step] or nil
end
function T.best(id, step)
	local at, least = nil, math.huge
	for _, c in ipairs(T.byId(id).choices) do
		local a = T.answers(id, step)[c.id]
		if a.batons < least then at, least = c.id, a.batons end
	end
	return at, least
end
function T.right(id, step, choice)
	local _, least = T.best(id, step)
	return T.answers(id, step)[choice].batons <= least + T.RIGHT_WITHIN
end

-- The pitch for the baton coming, or for a watched answer: { pieces, targets, line, aim,
-- stance? } with stance the spot the call settled.
function T.pitchFor(r, choice)
	local d, st = def(r)
	local p = d.set(st, math.min(r.n + 1, d.throws))
	choice = choice or r.choice
	if d.stance and choice then p.stance = d.stance(st, choice) end
	return p
end

function T.call(r, choice)
	if r.phase ~= "call" then return false, "no call is owed" end
	local d = def(r)
	for _, c in ipairs(d.choices) do
		if c.id == choice then
			r.choice, r.phase = choice, "throw"
			return true
		end
	end
	return false, "not one of the answers"
end

-- What a baton did: down (the ids that fell; none for a helicopter), on (the kubb aimed
-- at), kingDown. Returns whether the run goes on with a fresh pitch.
function T.threw(r, down, on, kingDown)
	local d, st = def(r)
	r.n = r.n + 1
	local got = kingDown and 0 or d.count(st, r.n, down, on)
	r.batons[r.n] = got
	r.score = r.score + got
	r.king = kingDown or nil
	if kingDown or r.n >= d.throws or (not d.fresh and r.standing == 0) then r.phase = "over" end
	return r.phase ~= "over" and d.fresh or false
end

local function reasonOf(d)
	local out = copy(T.reasons[d.reason])
	out.id = d.reason
	return out
end

local function marksOf(d, st)
	local out = copy(st.marks or {})
	for _, m in ipairs(out) do if m.kind ~= "par" then m.who = T.reasons[d.reason].who end end
	return out
end

-- need().training: all a client shows.
function T.view(r)
	local d, st = def(r)
	local out = { id = d.id, name = d.name, step = r.step, kind = d.kind, phase = r.phase, ask = st.ask or d.ask,
		n = r.n, throws = d.throws, score = r.score, of = d.of(st), goal = d.goal(st), batons = copy(r.batons),
		choice = r.choice, marks = marksOf(d, st) }
	if d.choices then
		out.choices = {}
		for i, c in ipairs(d.choices) do
			local at = d.stance(st, c.id)
			out.choices[i] = { id = c.id, name = c.name, x = at.x, y = at.y }
		end
	end
	if r.phase == "over" then
		out.met = not r.king and r.score >= out.goal
		out.king = r.king
		out.reason = reasonOf(d)
		if d.choices then
			local best = T.best(d.id, r.step)
			out.call = { choice = r.choice, best = best, right = T.right(d.id, r.step, r.choice) }
			for _, c in ipairs(out.choices) do
				local a = T.answers(d.id, r.step)[c.id]
				c.batons, c.takes, c.right = a.batons, a.takes, T.right(d.id, r.step, c.id)
			end
			out.watch = r.watched
		end
	end
	return out
end

-- The set-ups the evidence was measured on, as text: a set-up changed without `make
-- training` no longer matches it.
function T.signature()
	local out = {}
	for _, d in ipairs(T.list) do
		for _, id in ipairs(d.choices and T.STEPS or {}) do
			local st = d.steps[id]
			local p = d.set(st, 1)
			for _, it in ipairs(p.pieces) do out[#out + 1] = string.format("%s %.3f %.3f", it.id, it.x, it.y) end
			for _, c in ipairs(d.choices) do
				local at = d.stance(st, c.id)
				out[#out + 1] = string.format("%s %.3f %.3f", c.id, at.x, at.y)
			end
		end
	end
	return tw.web.fnv(table.concat(out, ";"))
end

-- training.list: every drill and its steps, with nothing that gives an answer away.
local calls = {}
function calls.list()
	local out = {}
	for i, d in ipairs(T.list) do
		local steps = {}
		for j, id in ipairs(T.STEPS) do
			local st = d.steps[id]
			steps[j] = { id = id, name = T.NAMES[id], ask = st.ask or d.ask, of = d.of(st), goal = d.goal(st),
				marks = marksOf(d, st) }
		end
		out[i] = { id = d.id, name = d.name, kind = d.kind, throws = d.throws, steps = steps, reason = d.reason }
	end
	return { drills = out }
end
T.calls = calls
