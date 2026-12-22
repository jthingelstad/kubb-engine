-- The baseline from one end (3.3.3; docs/SESSION.md "The baseline from one end"): the
-- baseline kubb a person's circle is offered is an end one, then the next across. Throws are
-- made up, as test_kingline does, so each case is exactly the one named.
import "session/session"
import "core/match"
tw.web.session.useTune("pointer")
local session, cmatch, throw, json = tw.web.session, tw.match, tw.web.throw, tw.web.json

local START = { year = 2026, month = 12, day = 22, hour = 10, min = 0 }

local function new(o)
	local m = { mode = "match", seed = 3, start = START, raising = "auto", first = "A", opening = "six",
		teams = { A = { players = { "Mighty Maple" } }, B = { players = { "Quiet Juniper" } } } }
	for k, v in pairs(o or {}) do m[k] = v end
	return session.new(m)
end

-- A made-up throw: these pieces toppled; `rest` a thrown kubb's resting place (view frame).
local function throwIt(s, toppled, rest)
	local res = { toppled = toppled, kingToppled = false, touched = {}, bodies = {} }
	if rest then
		local h = math.sqrt(0.5)
		res.bodies[s.setup.kubb] = { x = rest[1], y = rest[2], z = 0.04, qw = h, qx = h, qy = 0, qz = 0 }
	end
	cmatch.resolve(s.m, res, false)
	s:advance()
end

local function at(s) return s.ts.markerX end
local function on(s) return s.ts.markerOnId end
local function hit(s) throwIt(s, { on(s) }) end
local function miss(s) throwIt(s, {}) end

-- A match whose first turn starts at the left end (dir 1) or the right (-1).
local function starting(dir, o)
	for seed = 1, 64 do
		o = o or {}
		o.seed = seed
		local s = new(o)
		if s.ts.lineOrder.dir == dir then return s end
	end
	error("no such flip in 64 seeds")
end

test("the first baton of a turn is offered an end kubb, straight behind it", function()
	for _, dir in ipairs { 1, -1 } do
		local s = starting(dir)
		expect.eq(at(s), -2 * dir)
		expect.eq(s.ts.markerKind, "base")
		expect.eq(s.ts.markerSet, false)
		expect.eq(s.ts.stanceSet, false)
		expect.near(s.ts.playerX, -2 * dir, 1e-9)
	end
end)

test("a hit goes to the next one across, a miss stays, to the far end", function()
	for _, dir in ipairs { 1, -1 } do
		local s = starting(dir)
		for i = -2, 1 do
			expect.eq(at(s), i * dir)
			if i == 0 then miss(s); expect.eq(at(s), 0, "a miss stays") end
			hit(s)
		end
		expect.eq(at(s), 2 * dir)
	end
end)

test("two down with one baton: the next standing one", function()
	local s = starting(1)
	throwIt(s, { "b1", "b2" })
	expect.eq(at(s), 0)
	-- another one fell, not the one aimed at: the circle stays
	throwIt(s, { "b4" })
	expect.eq(at(s), 0)
	hit(s)
	expect.eq(at(s), 2, "over the gap")
end)

test("a kubb picked by hand: on from there the same way, then back for those left", function()
	local s = starting(1)
	s:setTarget(1, 8, true)
	expect.eq(on(s), "b4")
	miss(s)
	expect.eq(at(s), 1)
	hit(s)
	expect.eq(at(s), 2)
	hit(s)
	expect.eq(at(s), 0, "back for the nearest left")
	hit(s)
	expect.eq(at(s), -1)
	hit(s)
	expect.eq(at(s), -2)
end)

test("a circle moved off its kubb: kept after a miss, on to the next after a hit", function()
	local s = starting(1)
	s:setTarget(-1.7, 7.9, false)
	miss(s)
	expect.near(at(s), -1.7, 1e-9, "where the player put it")
	expect.eq(s.ts.markerSet, true)
	throwIt(s, { "b1" })
	expect.eq(at(s), -1)
	expect.eq(on(s), "b2")
	expect.eq(s.ts.markerSet, false)
	-- far short of the line: a miss goes to the kubb it was in line with
	s:setTarget(0.1, 6, false)
	miss(s)
	expect.eq(at(s), 0)
end)

test("a stance walked to is kept; the order does not follow it", function()
	local s = starting(1)
	s:setStance(1.5, -0.5)
	hit(s)
	expect.eq(at(s), -1)
	expect.near(s.ts.playerX, 1.5, 1e-9)
	expect.near(s.ts.playerY, -0.5, 1e-9)
	expect.eq(s.ts.stanceSet, true)
end)

test("after the field kubbs the baseline starts at an end; field kubbs as before", function()
	for _, dir in ipairs { 1, -1 } do
		local s
		for seed = 1, 64 do
			s = new { seed = seed }
			throwIt(s, { "b3" })
			for _ = 1, 5 do miss(s) end
			expect.eq(s.setup.kind, "toss")
			throwIt(s, {}, { 0.9, 6.2 })
			if s.ts.lineOrder.dir == dir then break end
		end
		expect.eq(s.setup.side, "B")
		expect.eq(s.ts.markerKind, "field")
		expect.truthy(math.abs(at(s) - 0.9) < 0.2)
		miss(s)
		expect.eq(s.ts.markerKind, "field")
		hit(s)
		expect.eq(s.ts.markerKind, "base")
		expect.eq(at(s), -2 * dir, "an end, wherever the field kubb stood")
		hit(s)
		expect.eq(at(s), -dir)
	end
end)

test("the king is offered once the line is down", function()
	local s = starting(1)
	throwIt(s, { "b1", "b2", "b3", "b4", "b5" })
	expect.eq(on(s), "king")
end)

test("the flip: a turn's own, about even, the same from the seed alone", function()
	local n, right, changes = 0, 0, 0
	for seed = 1, 300 do
		local a, b = new { seed = seed }, new { seed = seed }
		expect.eq(at(a), at(b))
		local first = a.ts.lineOrder.dir
		if first == -1 then right = right + 1 end
		for _ = 1, 6 do expect.eq(a.ts.lineOrder.dir, first, "held for the turn"); miss(a) end
		if a.ts.lineOrder.dir ~= first then changes = changes + 1 end
		n = n + 1
	end
	expect.truthy(right > 0.4 * n and right < 0.6 * n, "right first: " .. right)
	expect.truthy(changes > 0.4 * n and changes < 0.6 * n, "another way next turn: " .. changes)
end)

test("nothing of the offer is in the snapshot, and a restore offers the same", function()
	local s, old = starting(-1), nil
	throw.tune.endFirst = false
	old = new { seed = s.seed }
	throw.tune.endFirst = true
	expect.eq(on(old), "b3", "the offer before")
	expect.eq(s:hash(), old:hash())
	-- a real throw at the offered kubb, made on one and applied on the other
	local act = s:throwAction({ speed = 9, loft = 35, swivel = 0, tilt = 0, tumble = 0, legal = true },
		"baton", { back = 90, stop = 60 })
	act = json.decode(json.encode(act))
	expect.eq(act.target.on, "b5")
	s:applyThrow(act)
	throw.tune.endFirst = false
	old:applyThrow(act)
	throw.tune.endFirst = true
	expect.eq(s:hash(), old:hash())
	local r = session.restore(s:snapshot())
	expect.eq(at(r), at(s))
	expect.eq(r.ts.lineOrder.dir, -1)
	expect.eq(r.ts.lineOrder.first, false)
end)

test("the computer, practice and the throw to go are offered as before", function()
	local s = new { cpu = "A" }
	expect.eq(s.ts.lineOrder, nil)
	expect.eq(on(s), "b3", "what its watcher sees until it shows its own aim")
	local p = session.new { mode = "practice" }
	expect.eq(p.ts.markerOnId, "b3")
	local g = new { togo = true }
	expect.eq(g.phase, "togo")
	expect.eq(g.ts.lineOrder, nil)
	expect.eq(at(g), 0)
end)

test("the computer takes the baseline from one end by its own choice", function()
	-- decideBaton's order, untouched here: each level's first baton of a match on a full line
	for _, level in ipairs { "beginner", "club", "pro" } do
		for seed = 1, 6 do
			local s = new { seed = seed, cpu = "A", computer = level }
			-- (cpuAction moves the aim, so each is asked of a restored copy)
			local function aimed() return session.restore(s:snapshot()):cpuAction().target.on end
			local order = {}
			for i = 1, 5 do
				order[i] = aimed()
				throwIt(s, { order[i] })
			end
			local o = table.concat(order, " ")
			expect.truthy(o == "b1 b2 b3 b4 b5" or o == "b5 b4 b3 b2 b1", level .. ": " .. o)
		end
	end
end)
