-- Kubb Stacking (3.3.0, a match option; core/rules "Kubb Stacking"): kubbs thrown in that
-- touch in the target half stand as one stack.
import "core/rules"
import "core/notation"
import "core/outcome"
import "core/world"
local rules, notation, outcome = tw.rules, tw.notation, tw.outcome

local function newGame(stacking)
	return rules.new {
		teams = { A = { name = "Jamie", players = { { name = "Jamie" } } },
			B = { name = "Playdate", players = { { name = "Club" } } } },
		stacking = stacking,
	}
end

local MISS = {}
local function topple(...) return { toppled = { ... } } end
local function lie(x, y, a) return { rest = { x = x, y = y, standing = false, angle = a or 0 }, moved = {} } end
local function batons(g, list) for _, o in ipairs(list) do g:throwBaton(o) end end
local function misses(g, n) for _ = 1, n do g:throwBaton(MISS) end end

-- Turn 1: A misses twice. Turn 2: B topples the base kubbs named. Turn 3 begins with A
-- tossing them into B's half.
local function toTurn3(g, ...)
	misses(g, 2)
	local list = {}
	for _, id in ipairs { ... } do list[#list + 1] = topple(id) end
	while #list < 4 do list[#list + 1] = MISS end
	batons(g, list)
	expect.eq(g.turn, 3)
	return g
end

local function standingOn(g, id) return g.kubbs[id].pose.standing and g.kubbs[id].pose.stack end

test("off: touching kubbs are raised one by one, as ever", function()
	local g = toTurn3(newGame(), "a1", "a2")
	g:toss(lie(0, 6, 0))
	g:toss(lie(0, 6.07, 0))   -- side by side, faces touching
	expect.eq(g.phase, "raise")
	g:raiseAll()
	expect.eq(g.kubbs.a1.pose.stack, nil)
	expect.eq(g.kubbs.a2.pose.stack, nil)
	expect.eq(g.stacking, nil)
end)

test("on: two touching kubbs stand as a stack on the one raised", function()
	local g = toTurn3(newGame(true), "a1", "a2")
	g:toss(lie(0, 6, 0))
	g:toss(lie(0, 6.075, 0))
	expect.eq(g.phase, "raise")
	expect.eq(#g:lyingKubbs(), 2)
	local c = g:raise()
	expect.eq(g.phase, "batons")
	local base = g.kubbs.a1
	expect.truthy(base.pose.standing)
	expect.eq(base.pose.stack, nil)
	expect.eq(standingOn(g, "a2"), "a1")
	expect.near(g.kubbs.a2.pose.x, base.pose.x, 1e-12)
	expect.near(g.kubbs.a2.pose.y, base.pose.y, 1e-12)
	expect.eq(c.stacked[1], "a2")
	expect.eq(g:stackHeight(base), 2)
	expect.eq(g.sheet.turns[3].notes[1], "2 kubbs stacked")
end)

test("on: kubbs apart are raised apart", function()
	local g = toTurn3(newGame(true), "a1", "a2")
	g:toss(lie(-1, 6, 0))
	g:toss(lie(1, 6, 0))
	g:raiseAll()
	expect.eq(g.kubbs.a1.pose.stack, nil)
	expect.eq(g.kubbs.a2.pose.stack, nil)
end)

test("on: a raise by id stacks the rest on that kubb", function()
	local g = toTurn3(newGame(true), "a1", "a2", "a3")
	g:toss(lie(0, 6, 0))
	g:toss(lie(0, 6.075, 0))
	g:toss(lie(0.15, 6.075, 0))   -- end to end with a2: a chain of three
	g:raiseKubb("a3")
	expect.eq(g.phase, "batons")
	expect.eq(g.kubbs.a3.pose.stack, nil)
	expect.eq(standingOn(g, "a1"), "a3")
	expect.eq(standingOn(g, "a2"), "a1")
	expect.eq(g:stackHeight(g.kubbs.a2), 3)
end)

test("on: a kubb thrown against one left standing goes on top of it", function()
	local g = toTurn3(newGame(true), "a1", "a2")
	-- a field kubb left standing in B's half from an earlier turn (put there by hand)
	local old = g.kubbs.a5
	old.kind, old.half, old.established = "field", "B", true
	old.pose = { x = 0, y = 6, standing = true, angle = 0 }
	g:toss(lie(0.11, 6, 0))      -- its end against the standing kubb's face
	g:toss(lie(-1.5, 6, 0))      -- apart
	expect.eq(g.phase, "raise")
	expect.eq(standingOn(g, "a1"), "a5")
	expect.eq(#g:lyingKubbs(), 1)
	g:raiseAll()
	expect.eq(g.kubbs.a2.pose.stack, nil)
	expect.eq(g:stackHeight(old), 2)
end)

test("on: the stacked kubb stands at its height in the physics world, never seated", function()
	local g = toTurn3(newGame(true), "a1", "a2")
	g:toss(lie(0, 6, 0))
	g:toss(lie(0, 6.075, 0))
	g:raise()
	local pieces = outcome.pieces(g, "A")
	local top
	for _, p in ipairs(pieces) do if p.id == "a2" then top = p end end
	expect.truthy(top.stacked)
	local w = tw.world.new { surface = "grass", pieces = pieces }
	local b = w.byId.a2
	local base = w.byId.a1
	expect.near(b.z, 3 * base.z, 0.002)
	expect.truthy(not b.seated)
	tw.world.run(w)
	local res = tw.world.result(w)
	expect.truthy(not res.bodies.a2.toppled)
	expect.near(res.bodies.a2.z, b.z, 0.003)
end)

test("on: a baton that leaves the top standing on its base keeps the stack", function()
	local g = toTurn3(newGame(true), "a1", "a2")
	g:toss(lie(0, 6, 0))
	g:toss(lie(0, 6.075, 0))
	g:raise()
	local a1 = g.kubbs.a1.pose
	g:throwBaton { moved = { a2 = { x = a1.x + 0.004, y = a1.y, standing = true, angle = 0 } } }
	expect.eq(g.kubbs.a2.pose.stack, "a1")
	g:throwBaton { moved = { a2 = { x = a1.x + 0.3, y = a1.y, standing = true, angle = 0 } } }
	expect.eq(g.kubbs.a2.pose.stack, nil)
end)

-- Codex on #166: a stack left standing in the half a later inkast lands in stays a stack
-- when the physics leaves it standing, and comes apart when it does not.
test("on: a kubb thrown in that leaves a stack standing keeps it", function()
	local function upTo5(g)
		g:toss(lie(0, 6, 0))
		g:toss(lie(0, 6.075, 0))
		g:raise()                                  -- turn 3: a2 stands on a1 in B's half
		misses(g, 6)
		batons(g, { topple("a3"), MISS, MISS, MISS, MISS, MISS })   -- turn 4: B fells a3
		expect.eq(g.turn, 5)                       -- A throws a3 into B's half
		return g
	end
	local function tossNear(g, dx, fallen)
		local side = g.attacker
		local pieces = outcome.pieces(g, side)
		local res = { bodies = {}, touched = {}, toppled = {}, kingToppled = false }
		local top
		for _, p in ipairs(pieces) do
			res.bodies[p.id] = { x = p.x, y = p.y, z = p.z or 0.075, qw = p.qw, qx = p.qx, qy = p.qy, qz = p.qz }
			if p.id == "a2" then top = res.bodies[p.id] end
		end
		top.x, top.touched = top.x + dx, true
		if fallen then top.z, top.qw, top.qz = 0.035, 0.7071, 0; top.qx = 0.7071 end
		res.touched[1] = "a2"
		local kid = g.current
		res.bodies[kid] = { x = top.x + 0.2, y = top.y, z = 0.035, qw = 0.7071, qx = 0.7071, qy = 0, qz = 0 }
		return outcome.toss(res, pieces, side, kid)
	end
	local g = upTo5(toTurn3(newGame(true), "a1", "a2"))
	expect.eq(g.phase, "toss")
	local o = tossNear(g, 0.004)
	expect.eq(o.moved.a2.stack, "a1")
	expect.eq(o.moved.a2.onTop, nil)
	g:toss(o)
	expect.eq(standingOn(g, "a2"), "a1")
	expect.eq(g:stackHeight(g.kubbs.a1), 2)

	local h = upTo5(toTurn3(newGame(true), "a1", "a2"))
	local o2 = tossNear(h, 0.2, true)
	expect.eq(o2.moved.a2.stack, nil)
	h:toss(o2)
	expect.eq(h.kubbs.a2.pose.stack, nil)
	expect.truthy(not h.kubbs.a2.pose.standing)
end)

test("on: the game file names it", function()
	local g = toTurn3(newGame(true), "a1")
	local text = notation.render(g, {})
	expect.truthy(text:find('[Engine:stacking "on"]', 1, true))
	local off = notation.render(toTurn3(newGame(), "a1"), {})
	expect.truthy(not off:find("Engine:stacking", 1, true))
end)
