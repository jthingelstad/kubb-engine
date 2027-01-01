-- The Kubb Gym's human thrower (docs/notes/gym.md "The human thrower"): a person at
-- the meter. It picks its target and stance as the computer does
-- (core/autothrow), then plans the throw on the person's meter, as the session
-- does for a player (session/throw replan: plan.meter(), the bars for the
-- distance, the default arc for the target, no tilt or spin; from 0.13 a level
-- no longer changes a person's throw), makes a swing with a person's errors in
-- it, drawn from a model fitted to recorded swings (tools/gym/fit.mjs writes
-- tools/gym/human-model.json; the level only picks which fitted part), and turns
-- it into the launch exactly as throw.playerLaunch does: plan.timedLaunch against the
-- plan (3.2 on), before it plan.launch with the meter's forgiveness and the nerves seeded
-- by the swing (plan.swingSeed). An engine before 0.13 (no plan.meter) plans at the level.
-- Desktop only, a measuring tool.
--
--   local human = dofile("tools/gym/human.lua")    -- after core/autothrow is imported
--   local model = human.load(path)                 -- the fitted model (JSON)
--   local a = human.choose(setup, r, level, model [, hand]) -- the same table autothrow.choose makes
--
-- The model, per throw level and projectile (baton, drill), holds the
-- measured distribution of each part of a swing as 21 quantiles (0, 5%, ...,
-- 100%): back (degrees of backswing past the power target's centre), release
-- (degrees the crank stopped past the release target's centre), flick (the
-- flick's share of the power, when it was not full) beside flickFull (the
-- share of swings with a full flick), shake (0..1) and pullRight (the share
-- pulled right). Each part is drawn on its own (the parts' correlation is
-- reported by the fit, not modelled). A level with no recorded swings uses the
-- level the model's `use` names for it. Model 3 adds `people`, how people differ:
-- human.person draws one, and match.lua keeps one a side for a whole match.
import "core/autothrow"
import "core/throwplan"
import "core/swing"
import "session/json"
local autothrow, plan, swing, json = tw.autothrow, tw.plan, tw.swing, tw.web.json

local human = {}

function human.load(path)
	local f = assert(io.open(path, "r"), "no human model at " .. tostring(path))
	local m = json.decode(f:read("a"))
	f:close()
	assert(m.levels, "human model: no levels")
	return m
end

-- The model's swing table for level and projectile ("baton" or "drill").
function human.part(model, level, projectile)
	local use = (model.use and model.use[level]) or level
	local lv = model.levels[use] or model.levels.pooled
	assert(lv, "human model: no swings for level " .. tostring(level))
	return lv[projectile] or model.levels.pooled[projectile], use
end

-- Inverse CDF of 21 quantiles at u in [0, 1).
local function draw(q, u)
	local n = #q - 1
	local x = u * n
	local i = math.floor(x)
	if i >= n then return q[n + 1] end
	local f = x - i
	return q[i + 1] + (q[i + 2] - q[i + 1]) * f
end
human.draw = draw

-- One person, drawn from how people differ (model 3's `people`; nil: a model without it):
-- a size of miss and a few small habits. who.field, who.base (a base kubb or the king) and
-- who.drill give human.swing the person's back and release misses at each; who.spin is the
-- taps they give a kubb (0: never). The same r, the same person.
function human.person(model, r)
	local P = model.people
	if not P then return nil end
	local who = { size = math.exp(r.normal(P.steady)) }
	local zb = r.normal(1) -- a habit of winding up long or short is one habit for both
	local baton, drill = r.normal(1), r.normal(1)
	local u1, u2, u3 = r.next(), r.next(), r.next()
	local sp = P.spin
	if sp and sp.q then -- taps on a kubb, turning to (+) or from the side its mark is on
		who.spin = u1 < sp.share and draw(sp.q, u2) * (u3 < sp.toMark and 1 or -1) or 0
	end
	for at, e in pairs(P.each) do
		who[at] = { back = e.back, release = e.release, backHabit = zb * e.back.habit,
			releaseHabit = (at == "drill" and drill or baton) * e.release.habit }
	end
	return who
end

local function miss(e, habit, size, u)
	return e.mid + habit + size * draw(e.q, u)
end

-- A person's swing for solution sol from model part p: core/swing's result
-- fields. Always draws seven values from r. who (human.person): that person's, not
-- everyone's, at what it is thrown at (target: "field", "base" or "drill").
function human.swing(sol, p, r, out, who, target)
	out = out or {}
	local st = swing.tune
	local u1, u2, u3, u4, u5, u6, u7 = r.next(), r.next(), r.next(), r.next(), r.next(), r.next(), r.next()
	local w = who and who[target]
	local back = sol.back + (w and miss(w.back, w.backHabit, who.size, u1) or draw(p.back, u1))
	if back > st.backswingMaxDeg then back = st.backswingMaxDeg end
	-- a swing records no backswing short of startBackDeg (the wind-up starts there, core/swing),
	-- so no person's throw has one: the live check refuses it (1.7.0; was 0)
	if back < st.startBackDeg then back = st.startBackDeg end
	out.back = back
	local rel = sol.release + (w and miss(w.release, w.releaseHabit, who.size, u2) or draw(p.release, u2))
	if rel < 1 then rel = 1 end
	out.how = rel >= st.skyDeg and "sky" or "stopped"
	out.releaseAngle = rel
	local flick = 1
	if u3 >= (p.flickFull or 1) and p.flick then flick = draw(p.flick, u4) end
	if flick > 1 then flick = 1 elseif flick < st.minFlickFrac then flick = st.minFlickFrac end
	out.flickFrac = flick
	local shake = draw(p.shake, u5)
	if shake < 0 then shake = 0 elseif shake > 1 then shake = 1 end
	out.shake, out.smoothness = shake, 1 - shake
	out.pull = (u6 < (p.pullRight or 0.5)) and 1 or -1
	local _ = u7 -- kept so a later part can be added without moving the stream
	return out
end

-- A swing's misses about the target centre times k (2: a newcomer, 0.5: a master; nil
-- or 1: the swing as recorded): the backswing and the stop off the targets' centres,
-- the shake and the flick's shortfall. Changes and returns sw.
function human.scale(sw, sol, k)
	if not k or k == 1 then return sw end
	local st = swing.tune
	sw.back = sol.back + k * (sw.back - sol.back)
	if sw.back > st.backswingMaxDeg then sw.back = st.backswingMaxDeg end
	if sw.back < st.startBackDeg then sw.back = st.startBackDeg end
	sw.releaseAngle = sol.release + k * (sw.releaseAngle - sol.release)
	if sw.releaseAngle < 1 then sw.releaseAngle = 1 end
	sw.how = sw.releaseAngle >= st.skyDeg and "sky" or "stopped"
	local shake = (sw.shake or 0) * k
	if shake > 1 then shake = 1 end
	sw.shake, sw.smoothness = shake, 1 - shake
	local f = 1 - k * (1 - (sw.flickFrac or 1))
	if f < st.minFlickFrac then f = st.minFlickFrac elseif f > 1 then f = 1 end
	sw.flickFrac, sw.flickDps = f, nil
	return sw
end

-- (3.2.0) the timed control takes no longer backswing than plan.timedBackLimit and no stop
-- at or past the sky (core/hand, core/autothrow timedTaps): a person's swing kept inside it.
function human.timedBounds(sw)
	local st = swing.tune
	sw.back = math.max(st.startBackDeg, math.min(plan.timedBackLimit(), sw.back))
	sw.releaseAngle = math.max(1, math.min(st.skyDeg - 1 / plan.tune.timedPrecision, sw.releaseAngle))
	sw.how = "stopped"
	return sw
end

-- The standing kubb or king nearest a plan's aim point: the target of an engine whose
-- autothrow does not name it (before 0.8).
function human.nearest(s, P)
	if not P or not P.tx then return nil end
	local best, bd = nil, math.huge
	for _, p in ipairs(s.pieces) do
		if p.kind ~= "baton" and not p.toppled then
			local d = (p.x - P.tx) ^ 2 + (p.y - P.ty) ^ 2
			if d < bd then best, bd = p, d end
		end
	end
	return best and best.id
end

-- A throw for match setup s at throw level `level` (a name) by a person
-- whose swing is drawn from model (who, human.person: one person's), its misses times hand (human.scale; nil: 1). Returns what autothrow.choose returns
-- (autothrow.launch puts it into a world), with a.human = the model level used.
function human.choose(s, r, level, model, hand, who)
	-- the computer's choice of target and stance, thrown clean (scale 0: no
	-- mistakes, no nerves; it still draws its numbers from r)
	-- (1.7.0) with the computer's hand tilt apart from its shake (autothrow.tune.tiltApart) the
	-- clean throw would draw three more numbers (autothrow.handTilt, then zeroed at scale 0) and
	-- move every later swing of the person's: the computer's hand is not the person's, so the
	-- clean choice is made with it off, and a person's draws are the same whichever hand the
	-- computer throws with
	local at = autothrow.tune
	local tiltApart = at.tiltApart
	if tiltApart ~= nil then at.tiltApart = 0 end
	local ok, a0 = pcall(autothrow.choose, s, r, 0, level)
	if tiltApart ~= nil then at.tiltApart = tiltApart end
	if not ok then error(a0, 0) end
	local P = a0.plan
	local kubb = s.kind == "toss"
	-- a kubb's spin is the computer's for the level (from 0.11 the taps set the roll,
	-- and a person at the level spins as its computer does, unless the model says how
	-- people spin); none on an older engine
	local taps = 0
	if kubb and a0.drill and tw.drill.plannedSpin then
		taps = tw.drill.plannedSpin(a0.drill.spin) / plan.tune.spinPerStep
	end
	if kubb and who and who.spin then taps = P.tx < 0 and -who.spin or who.spin end
	local q = { projectile = kubb and "kubb" or "baton", px = P.px, py = P.py, tx = P.tx, ty = P.ty,
		level = level, meter = plan.meter and plan.meter(human.meterName) or nil, surface = s.surface, spin = taps }
	-- (3.2.0) the session launches a person's throw with the computer's own call
	-- (plan.timedLaunch: POWER sets the backswing, the release tap steers, ARC the angle).
	-- (3.3.0) a kubb is aimed where it lands, and the computer's plan then names that spot
	local target = "drill"
	local timed = plan.timedLaunch and autothrow.solve and true or false
	if timed then q.law = s.law end
	if kubb and timed and at.sharedHand == 1 and at.aimLanding == 1 then
		q.landing, q.release = true, P.release
	elseif kubb then
		q.release = plan.arcFor("drill")
	else
		-- an engine before 0.8 does not name its target: the standing piece nearest
		-- the aim point is it (the arc depends on whether that is a field kubb)
		local on = a0.on or human.nearest(s, P)
		a0.on = on
		local role = "base"
		for _, p in ipairs(s.pieces) do
			if p.id == on then role = p.role or (p.kind == "king" and "king") or "base" end
		end
		-- (the distance: an engine whose default arc goes by it takes it; one
		-- whose arc goes by the target alone ignores it)
		local d = math.sqrt((P.tx - P.px) ^ 2 + (P.ty - P.py) ^ 2)
		target = (role == "field" and not s.kingShot) and "field" or "base"
		if s.kingShot or role == "king" then
			q.release, q.aimZ = plan.arcFor("baton", d, q.law), plan.aimZFor("king")
		else
			q.release, q.aimZ = plan.arcFor("baton", d, q.law), plan.aimZFor("kubb")
		end
	end
	local sol = timed and autothrow.solve(q, human.meterName) or plan.solve(q, {})
	local part, used = human.part(model, level, kubb and "drill" or "baton")
	local sw = human.scale(human.swing(sol, part, r, {}, who, target), sol, hand)
	if timed then human.timedBounds(sw) end
	-- the player's launch (session/throw playerLaunch): nerves seeded by the swing
	local L = timed and plan.timedLaunch(sol, sw, 0, taps, s)
		or plan.launch(sol, sw, { projectile = q.projectile, tilt = 0, spin = taps,
			level = not q.meter and level or nil, nerves = true }, {})
	local a = { x = P.px, y = P.py, swivel = L.swivel, loftDeg = L.loft, speed = L.speed, tumbleRate = L.tumble,
		tilt = L.tilt, legal = L.legal, plan = sol, swing = sw, launch = L, on = a0.on, human = used, tip = L.tip }
	if kubb then
		a.drill = { markerX = P.tx, markerY = P.ty - s.lineY, noseDown = L.noseDown, rollLand = L.rollLand,
			spin = L.spin, wobble = L.wobble, scatter = L.scatter }
	end
	return a
end

tw.human = human
return human
