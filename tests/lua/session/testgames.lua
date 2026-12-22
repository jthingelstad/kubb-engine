-- A mode of two games for the tests only (4.0.0; core/modes `games`): the first kubbs down win.
-- `first` ends at one, `few` at a number the match's options give, after a throw to go. What
-- the two share is the mode's; each has its own hooks over it.
import "session/session"
local rules = tw.rules

local function resolved(m, _, o, setup)
	local g = m.game
	if setup.kind ~= "baton" or g.phase == "over" then return end
	local v = g.variant
	for _, id in ipairs(o.toppled or {}) do if id ~= "king" then v.down[setup.side] = v.down[setup.side] + 1 end end
	if v.down[setup.side] >= v.goal then rules.Game._finish(g, setup.side, "enough") end
end

local function facts(s, side, few)
	local g = s.m.game
	return { down = g.variant.down[side], few = few, result = g.winner == side and "won" or "lost", how = g.how,
		resigned = g.how == "resigned" and g.winner ~= side }
end

return tw.modes.define {
	id = "duo", name = "Duo", preview = true, rev = 1,
	scenes = { { id = "bench", name = "Bench", surfaces = { "grass" }, sets = { "classic" } } },
	words = { enough = true },
	begin = function(g, opts) g.variant.goal, g.variant.down = opts.goal or 1, { A = 0, B = 0 } end,
	resolved = resolved,
	view = function(s) return { goal = s.m.game.variant.goal } end,
	facts = function(s, side) return facts(s, side) end,
	games = {
		{ id = "first", name = "First down" },
		{ id = "few", name = "First few", togo = true,
			options = function(o)
				local n = o.goal or 3
				if math.tointeger(n) == nil or n < 2 or n > 9 then error("newMatch: a goal is 2 to 9", 0) end
				return { goal = math.tointeger(n) }
			end,
			facts = function(s, side) return facts(s, side, true) end },
	},
}
