-- No throw may leave a match with nothing anyone can do. A kubb thrown at the baseline
-- touches a baseline kubb; the round is judged, the baseline kubb is stood back up, and the
-- thrown one is moved clear of it (core/match clearPutBack). It was judged raisable, so one
-- of its ends must still stand in bounds where it is moved to.
import "session/api"
import "session/session"
import "tests/lua/session/helpers"

local session, R = tw.web.session, tw.raising
session.useTune("pointer")

local fmt, floor = string.format, math.floor

-- Every kubb lying has an end to raise it on, and the defender raises and places until the
-- batons begin. `where` names the throw in a failure.
local function finish(s, where)
	for _ = 1, 20 do
		local n = s:need()
		if n.kind == "raise" then
			expect.truthy(#n.choices > 0, where .. ": " .. n.kubb .. " has no end to be raised on")
			expect.truthy(s:apply { type = "raise", kubb = n.kubb, which = n.choices[1].which }.ok, where .. ": raised")
		elseif n.kind == "punish" then
			local ok = false
			for y = 1, 3, 0.25 do
				for x = -2, 2, 0.25 do
					if not ok then ok = s:apply { type = "punish", x = x, y = y }.ok end
				end
			end
			expect.truthy(ok, where .. ": a place for the punishment kubb")
		else
			return n
		end
	end
	error(where .. ": the raising never ends", 0)
end

-- A kubb as a person throws it from the baseline behind `x`, to land by the other one.
local function toss(s, x, speed, swivel)
	return { type = "throw", how = "drill", input = "touch", scripted = false, seq = s.throws,
		stance = { x = x, y = 0, set = false }, target = { x = x, y = 8, set = true }, plan = { release = 135, spin = 0 },
		launch = { legal = true, loft = 47, noseDown = 43, rollLand = 0, scatter = 0, speed = speed, spin = 0, swivel = swivel,
			tilt = 0, tumble = 0, wobble = 0 },
		swing = { back = 120, stop = 134 }, verdicts = { powerV = 0, releaseV = 0, sideV = 0, steady = true } }
end

-- A match in its third turn, side A to throw in the kubbs `down`, all five B baseline kubbs up;
-- `variant` a game mode, absent for Kubb.
local function inkast(down, variant)
	local s = session.new { mode = "match", seed = 7, surface = "grass", wind = "off", raising = "hand", variant = variant,
		teams = { A = { name = "A", players = { { name = "Ann" } } }, B = { name = "B", players = { { name = "Bo" } } } } }
	local g = s.m.game
	-- (Baseball Kubb starts with a throw to go: here it is over, and side A bats first)
	if s.togo then s.togo, s.togoAt, g.firstBy = nil, nil, "the throw to go" end
	while g.turn == 1 do g:throwBaton {} end
	local i = 0
	while g.turn == 2 do
		i = i + 1
		g:throwBaton { toppled = { down[i] } }
	end
	s:advance()
	return s:snapshot()
end

local BASE = { -2, -1, 0, 1, 2 }

-- `rounds` inkasts from `start`, every kubb thrown at a baseline kubb at lo to hi m/s.
local function rounds(start, seed, n, lo, hi)
	local rng = tw.autothrow.rng(seed)
	for i = 1, n do
		local s = session.restore(start)
		expect.eq(s:need().setup and s:need().setup.kind, "toss")
		while s:need().kind == "throw" and s:need().setup.kind == "toss" do
			local x, speed, swivel = BASE[1 + floor(rng:next() * 5)], lo + (hi - lo) * rng:next(), 0.012 * (rng:next() - 0.5)
			local where = fmt("seed %d round %d (x %d, %.6f m/s, swivel %.6f)", seed, i, x, speed, swivel)
			expect.truthy(s:apply(toss(s, x, speed, swivel)).ok, where)
			finish(s, where)
		end
	end
end

-- The narrow band of speeds that lays a kubb across the line beside a baseline kubb: about
-- one in ten of these had no end to be raised on.
test("raisable: a kubb laid beside a baseline kubb keeps a legal action", function()
	rounds(inkast { "a1" }, 20261222, 60, 9.10, 9.145)
end)

test("raisable: three kubbs at the baseline, rethrows and all, keep a legal action", function()
	rounds(inkast { "a1", "a2", "a3" }, 31, 12, 9.0, 9.4)
end)

-- One throw that was stuck: x, speed and swivel, and where the kubb is judged.
local function stuckThrow()
	local s = session.restore(inkast { "a1" })
	local r = s:apply(toss(s, 1, 9.1325, 0.0033))
	expect.truthy(r.ok)
	return s, s.m.game.kubbs.a1
end

test("raisable: with no clear spot in reach the kubb stays where it was judged", function()
	local reach = R.tune.searchMax
	local s, k = stuckThrow()
	local moved = { x = k.pose.x, y = k.pose.y }
	R.tune.searchMax = 0
	local ok, err = pcall(function()
		s, k = stuckThrow()
		expect.truthy(R.canRaise(k.pose, "B"), "still raisable")
		expect.truthy((k.pose.x - moved.x) ^ 2 + (k.pose.y - moved.y) ^ 2 > 1e-8, "not the spot the search finds")
		expect.eq(finish(s, "in place").kind, "throw")
	end)
	R.tune.searchMax = reach
	if not ok then error(err, 0) end
end)

-- A match saved stuck by an earlier release: its kubb lies where no end can stand.
local function stuckMatch()
	local s, k = stuckThrow()
	k.pose.y = 8.2
	k.pose.angle = 0
	s = session.restore(s:snapshot())
	expect.eq(s:need().kind, "raise")
	expect.eq(#s:need().choices, 0)
	expect.eq(s:apply { type = "raise", kubb = "a1" }.ok, false)
	return s
end

test("raisable: a match already stuck ends when either side resigns", function()
	for _, side in ipairs { "A", "B" } do
		local s = stuckMatch()
		expect.truthy(s:apply { type = "resign", side = side }.ok)
		local n = s:need()
		expect.eq(n.kind, "over")
		expect.eq(s.m.game.winner, side == "A" and "B" or "A")
		expect.eq(s.m.game.how, "resigned")
		expect.eq(s.resignPending, nil)
		local text = s:sheet().text
		expect.truthy(text:find(side == "A" and "\n3. I G X X X X X X\n" or "\n4. A G X X X X X X\n", 1, true), text)
		-- the end is kept as any other is
		local again = session.restore(s:snapshot())
		expect.eq(again:need().kind, "over")
		expect.eq(again:hash(), s:hash())
	end
end)

test("raisable: a match already stuck ends though a resignation was waiting", function()
	local s = stuckMatch()
	s.resignPending = "B"
	s = session.restore(s:snapshot())
	expect.truthy(s:apply { type = "resign", side = "A" }.ok)
	expect.eq(s.m.game.winner, "B")
	expect.eq(s.resignPending, nil)
end)

test("raisable: a resignation while a kubb can be raised still waits for its turn", function()
	local s = stuckThrow()
	expect.eq(s:need().kind, "raise")
	expect.truthy(s:apply { type = "resign", side = "B" }.ok)
	expect.eq(s:need().kind, "raise")
	expect.eq(s.resignPending, "B")
end)

-- (4.0.13) The modes that throw kubbs in as Kubb does.
for _, variant in ipairs { "power", "baseball" } do
	test("raisable: " .. variant .. ", a kubb laid beside a baseline kubb keeps a legal action", function()
		rounds(inkast({ "a1" }, variant), 20261222, 30, 9.10, 9.145)
	end)

	test("raisable: " .. variant .. ", a match already stuck ends when either side resigns", function()
		for _, side in ipairs { "A", "B" } do
			local s = session.restore(inkast({ "a1" }, variant))
			expect.truthy(s:apply(toss(s, 1, 9.1325, 0.0033)).ok)
			local pose = s.m.game.kubbs.a1.pose
			pose.y, pose.angle = 8.2, 0
			local inning, half = s.m.game.variant.inning, s.m.game.variant.half
			s = session.restore(s:snapshot())
			expect.eq(#s:need().choices, 0)
			expect.truthy(s:apply { type = "resign", side = side }.ok)
			local g = s.m.game
			expect.eq(s:need().kind, "over")
			expect.eq(g.winner, side == "A" and "B" or "A")
			expect.eq(g.how, "resigned")
			expect.eq(g.variant.inning, inning)
			expect.eq(g.variant.half, half)
			expect.truthy(s:view())
			local again = session.restore(s:snapshot(), nil, { strict = true })
			expect.eq(again:hash(), s:hash())
		end
	end)
end
