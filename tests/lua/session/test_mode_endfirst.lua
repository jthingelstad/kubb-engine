-- The baseline from one end in the game modes (docs/SESSION.md "The baseline from one end"):
-- a mode's throws at Kubb's baseline are offered as Kubb's are, a race's lanes among them,
-- whose set-ups all count themselves the first of the turn.
import "session/session"
import "core/match"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, cmatch = tw.web.session, tw.match

local function new(variant, seed)
	return session.new { mode = "match", variant = variant, seed = seed, raising = "auto", first = "A",
		start = { year = 2026, month = 12, day = 22, hour = 10, min = 0 },
		teams = { A = { players = { "Mighty Maple" } }, B = { players = { "Quiet Juniper" } } } }
end
local function throwIt(s, toppled)
	cmatch.resolve(s.m, { toppled = toppled, kingToppled = false, touched = {}, bodies = {} }, false)
	s:advance()
end

test("Power Kubb's first batons start at an end and go across", function()
	for seed = 1, 6 do
		local s = new("power", seed)
		local x = s.ts.markerX
		expect.eq(math.abs(x), 2)
		throwIt(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, x / 2)
	end
end)

test("a race's lane: from an end across, and on from a kubb picked by hand", function()
	for seed = 1, 6 do
		local s = new("speed", seed).lanes.A
		local dir = s.ts.lineOrder.dir
		expect.eq(s.ts.markerX, -2 * dir)
		throwIt(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, -dir)
		s:setTarget(dir, 8, true)
		throwIt(s, {})
		expect.eq(s.ts.markerX, dir, "a miss stays")
		throwIt(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, 2 * dir)
		throwIt(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, 0, "back for the nearest left")
	end
end)

test("a lane of Kubb 99, whose sheet keeps no baton, goes on as a race's does, restored or not", function()
	-- as the race does after a throw: the lane's sheet without its batons (modes/speed/many)
	local function bare(s, toppled)
		cmatch.resolve(s.m, { toppled = toppled, kingToppled = false, touched = {}, bodies = {} }, false)
		s.m.game.sheet.current.batons = {}
		s:advance()
		local r = session.restore(s:snapshot(), nil, nil)
		expect.eq(r.ts.markerX, s.ts.markerX, "a restore offers the same")
		return r
	end
	for seed = 1, 6 do
		local s = manyRace({ { name = "Mighty Maple" }, { name = "Quiet Juniper" } }, seed).lanes.A
		local dir = s.ts.lineOrder.dir
		expect.eq(s.ts.markerX, -2 * dir)
		s = bare(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, -dir)
		s:setTarget(dir, 8, true)
		s = bare(s, {})
		expect.eq(s.ts.markerX, dir, "a miss stays")
		s = bare(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, 2 * dir)
		s = bare(s, { s.ts.markerOnId })
		expect.eq(s.ts.markerX, 0, "back for the nearest left")
	end
end)

test("nothing of a mode's offer is in its snapshot: one throw, one hash, whichever was offered", function()
	local throw, json = tw.web.throw, tw.web.json
	for _, variant in ipairs { "power", "speed" } do
		local function start(endFirst)
			throw.tune.endFirst = endFirst
			local s = new(variant, 5)
			return s.lanes and s.lanes.A or s
		end
		local s, old = start(true), start(false)
		expect.eq(old.ts.markerOnId, "b3")
		expect.truthy(s.ts.markerOnId ~= "b3")
		expect.eq(s:hash(), old:hash())
		local a = json.decode(json.encode(s:throwAction({ speed = 9, loft = 35, swivel = 0, tilt = 0, tumble = 0, legal = true },
			"baton", { back = 90, stop = 60 })))
		s:applyThrow(a)
		old:applyThrow(a)
		throw.tune.endFirst = true
		expect.eq(s:hash(), old:hash())
	end
end)
