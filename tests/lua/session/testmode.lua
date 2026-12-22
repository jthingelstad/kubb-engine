-- A game mode for the tests only (4.0.0): it uses every hook of core/modes, so a change to
-- the boundary fails here before it fails in a real mode, and a new mode can start from it.
-- The winner of the throw to go chooses to throw first or last. A kubb down is a point, a
-- king that falls is stood back up, and once a turn a side may buy a seventh baton for a
-- point. First to `target` points wins.
import "session/session"
local match, rules = tw.match, tw.rules
local other = { A = "B", B = "A" }

local Game = {}

-- A king that falls ends nothing: it stands where it stood.
function Game:_finish(winner, how)
	if how ~= "resigned" and how ~= "tally" then
		self.variant.kings = self.variant.kings + 1
		return self:_afterBaton()
	end
	rules.Game._finish(self, winner, how)
end

function Game:_startTurn()
	rules.Game._startTurn(self)
	self.variant.bought = false
end

local function down(o)
	local n = 0
	for _, id in ipairs(o.toppled or {}) do if id ~= "king" then n = n + 1 end end
	return n
end

local function buy(g)
	local v = g.variant
	if g.phase ~= "batons" then return false, "not before a baton" end
	if v.bought then return false, "one a turn" end
	if v.points[g.attacker] < 1 then return false, "no points" end
	v.points[g.attacker] = v.points[g.attacker] - 1
	v.bought = true
	g.batonsTotal, g.batonsLeft = g.batonsTotal + 1, g.batonsLeft + 1
	v.events = { { kind = "buy", side = g.attacker } }
	return true
end

return tw.modes.define {
	id = "tally", name = "Tally", preview = true, rev = 3, togo = true, batons = 7,
	words = { play = true, choose = true, buy = true, point = true, tally = true, ["a point"] = true },
	scenes = { { id = "abacus", name = "Abacus", surfaces = { "grass", "sand" }, sets = { "beads", "classic" }, dark = true },
		{ id = "ledger", name = "Ledger", surfaces = { "sand" }, sets = { "classic" } } },
	Game = Game,
	options = function(o)
		local t = o.target or 5
		if math.tointeger(t) == nil or t < 1 or t > 50 then error("newMatch: a target is 1 to 50", 0) end
		return { target = math.tointeger(t) }
	end,
	begin = function(g, opts)
		local v = g.variant
		v.target, v.points, v.kings, v.phase, v.bought = opts.target, { A = 0, B = 0 }, 0, "play", false
		v.events = {}
	end,
	shape = function(g)
		local v = g.variant
		if math.tointeger(v.points.A) == nil or math.tointeger(v.points.B) == nil then return "no points" end
	end,
	firstDecided = function(s, side)
		local v = s.m.game.variant
		v.phase, v.wait = "choose", side
	end,
	setup = function(m, setup) setup.tally = m.game.variant.target end,
	resolved = function(m, _, o, setup)
		local g = m.game
		local v = g.variant
		assert(setup.tally == v.target, "the setup hook ran")
		v.events = {}
		if setup.kind ~= "baton" then return end
		local n = down(o)
		if n == 0 then return end
		v.points[setup.side] = v.points[setup.side] + n
		v.events[1] = { kind = "point", side = setup.side }
		m.text = "a point"
		m.ruling = { parts = { { code = "point", n = n } } }
		if v.points[setup.side] >= v.target and g.phase ~= "over" then g:_finish(setup.side, "tally") end
	end,
	act = function(s, a)
		local g = s.m.game
		if a.act == "buy" then return buy(g) end
		if a.act ~= "choose" or not g.variant.wait then return false, "nothing to choose" end
		if a.throw ~= "first" and a.throw ~= "last" then return false, "first or last" end
		local side = g.variant.wait
		if a.throw == "last" then side = other[side] end
		match.setFirst(s.m, side, g.firstBy)   -- the game again, begun with that side first
		return true
	end,
	cpu = function(s, rng)
		local g = s.m.game
		if g.variant.wait then return { act = "choose", throw = rng.next() < 0.5 and "first" or "last" } end
		if g.phase == "batons" and not g.variant.bought and g.variant.points[g.attacker] > 1 then
			return { act = "buy" }
		end
	end,
	view = function(s)
		local v = s.m.game.variant
		return { phase = v.phase, points = { A = v.points.A, B = v.points.B }, kings = v.kings, events = v.events }
	end,
	over = function(s)
		local g = s.m.game
		return { winner = g.winner, how = g.how == "tally" and "Reached the target" or nil, title = "Tally",
			lines = { "A " .. g.variant.points.A, "B " .. g.variant.points.B } }
	end,
	facts = function(s, side)
		local g = s.m.game
		if g.phase ~= "over" then return nil end
		return { points = g.variant.points[side], result = g.winner == side and "won" or "lost", how = g.how,
			resigned = g.how == "resigned" and g.winner ~= side }
	end,
}
