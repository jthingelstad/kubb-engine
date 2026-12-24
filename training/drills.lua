-- The training drills (docs/TRAINING.md): what each one sets up, asks and counts. Pure
-- data and arithmetic: no session, no physics, no random number. training/run.lua plays
-- them, training/evidence.lua says how good each answer to a call is, training/reasons.lua
-- says why and who said it.
--
-- "Training" and never "drill" in a name a client reads: a drill is already a thrown kubb
-- (core/drill), the Playdate's board (core/drills) and practice's KUBBS switch (setDrill).
--
-- The frame is the thrower's: x from the middle, right positive; y from the baseline, m.
import "core/tw"
import "core/pitch"

local pitch = tw.pitch
local T = tw.training or {}
tw.training = T

T.STEPS = { "closer", "real", "tighter" }   -- the set-up moves, never the player
T.NAMES = { closer = "Closer", real = "Real", tighter = "Tighter" }

local function kubb(id, x, y, role)
	return { id = id, kind = "kubb", role = role or "field", half = "B", x = x, y = y }
end
local function king() return { id = "king", kind = "king", x = pitch.king.x, y = pitch.king.y } end

-- ---------- 1. Step across ----------
-- Each kubb of the line stands `gap` aside and twice that behind the one before (12 and
-- 24 cm), so the line through them meets a throwing line at y = f at x = 1 - (4.6 - f) / 2.
--
-- The spots are all on the side the line points to. Stepping the other way does nearly as
-- well here (the baton glances off the first kubb into the second), so it is not offered as
-- an answer: it would have to be marked right, for another reason than the one taught
-- (docs/TRAINING.md "What the engine says").
local FRONT <const> = { x = 1.00, y = 4.60 }

local across = {
	id = "across", name = "Step across", kind = "call",
	ask = "Two kubbs, one baton. Where do you stand?",
	reason = "across.line", throws = 1,
	steps = {
		closer = { n = 2, gap = 0.12, line = 1.5 },
		real = { n = 2, gap = 0.12, line = 0, marks = { { kind = "par", unit = "batons", value = 3, measured = 2.60 } } },
		tighter = { n = 3, gap = 0.09, line = 0, ask = "Three kubbs, one baton. Where do you stand?" },
	},
	-- from the left as the thrower sees them
	choices = { { id = "across", name = "Step across" }, { id = "half", name = "Half a step" },
		{ id = "behind", name = "Straight behind" } },
}
function across.of(st) return st.n end
across.goal = across.of
function across.stance(st, choice)
	local behind = FRONT.x
	local lined = behind - (FRONT.y - st.line) / 2
	local x = { across = lined, half = (lined + behind) / 2, behind = behind }
	return { x = x[choice], y = st.line }
end
function across.set(st)
	local ps, ids = {}, {}
	for i = 1, st.n do ps[i] = kubb("b" .. i, FRONT.x + (i - 1) * st.gap, FRONT.y + (i - 1) * 2 * st.gap); ids[i] = ps[i].id end
	ps[#ps + 1] = king()
	return { pieces = ps, targets = ids, line = st.line, aim = "b1" }
end
function across.count(_, _, down) return #down end

-- ---------- 2. Step back ----------
local back = {
	id = "back", name = "Step back", kind = "throw",
	ask = "Six kubbs, each farther than the last. One baton each.",
	reason = "back.middle", throws = 6, fresh = true, -- every baton has a pitch of its own
	steps = {
		closer = { ys = { 4.1, 4.5, 4.9, 5.3, 5.7, 6.0 } },
		real = { ys = { 4.1, 4.9, 5.7, 6.4, 7.2, 8.0 }, marks = { { kind = "aim", unit = "kubbs", value = 6 } } },
		tighter = { ys = { 8.0, 7.2, 6.4, 5.7, 4.9, 4.1 }, ask = "Six kubbs, the farthest first. One baton each." },
	},
}
function back.of() return 6 end
back.goal = back.of
-- n: the baton coming, 1 to 6. The kubbs whose baton is gone are off the pitch, so every
-- baton of every run meets the same throw.
function back.set(st, n)
	local ps = {}
	for i = n, 6 do ps[#ps + 1] = kubb("b" .. i, i % 2 == 1 and -0.8 or 0.8, st.ys[i]) end
	return { pieces = ps, targets = { "b" .. n }, line = 0, aim = "b" .. n }
end
function back.count(_, n, down)
	for _, id in ipairs(down) do if id == "b" .. n then return 1 end end
	return 0
end

-- ---------- 4. Forty-two ----------
local fortytwo = {
	id = "fortytwo", name = "Forty-two", kind = "throw",
	ask = "Six batons, five base kubbs. Take three.",
	reason = "fortytwo.rate", throws = 6,
	steps = {
		closer = { line = 2 },
		real = { line = 0, marks = { { kind = "par", unit = "kubbs", value = 2, measured = 1.96 },
			{ kind = "posted", unit = "kubbs", value = 3, measured = 2.52 } } },
		-- the kubb aimed at is the call, so nothing more is asked for
		tighter = { line = 0, called = true, ask = "Six batons. Only the kubb you aim at counts. Take three." },
	},
}
function fortytwo.of() return 5 end
function fortytwo.goal() return 3 end
function fortytwo.set(st)
	local ps, ids = {}, {}
	for i, x in ipairs(pitch.baseX) do ps[i] = kubb("b" .. i, x, 8, "base"); ids[i] = ps[i].id end
	ps[#ps + 1] = king()
	return { pieces = ps, targets = ids, line = st.line }
end
function fortytwo.count(st, _, down, on)
	if not st.called then return #down end
	for _, id in ipairs(down) do if id == on then return 1 end end
	return 0
end

T.list = { across, back, fortytwo }

function T.byId(id)
	for _, d in ipairs(T.list) do if d.id == id then return d end end
	return nil
end
