-- Helpers the session's match tests share (test_match, test_check, test_replay), loaded
-- with `import "tests/lua/session/helpers"` so each of those files also runs on its own
-- (CI runs the session's test files one process each). Globals, as before.
import "session/session"
import "session/json"
import "core/autothrow"

function matchTeams(na, nb)
	local A, B = { "Alex", "Kim", "Max", "Nell", "Otto", "Pia" }, { "Sam", "Lee", "Dana", "Rae", "Sol", "Tam" }
	local ta, tb = { name = "North", players = {} }, { name = "South", players = {} }
	for i = 1, na do ta.players[i] = { name = A[i] } end
	for i = 1, nb do tb.players[i] = { name = B[i] } end
	return { A = ta, B = tb }
end

-- Run frames until the computer's throw leaves; returns the frame's output.
function cpuThrow(s)
	for _ = 1, 600 do
		local o = s:frame { dt = 1 / 60 }
		if o.action then return o end
	end
	error("the computer did not throw")
end

-- A scripted human throw: the computer's choice for this set-up (its own rng,
-- scatter `scale`), thrown as a human action.
function scriptedAction(s, r, scale)
	local throw, json, autothrow = tw.web.throw, tw.web.json, tw.autothrow
	local ts = s.ts
	local a = autothrow.choose(s.setup, r, scale)
	throw.showAim(ts, a)
	local L, how = throw.cpuLaunch(ts, a)
	ts.playerX, ts.playerY = a.x, a.y
	return json.decode(json.encode(s:throwAction(L, how, { back = a.swing.back, stop = a.swing.releaseAngle,
		verdicts = L })))
end
