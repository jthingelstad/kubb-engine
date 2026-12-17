-- The pose carried to the next throw must use the same tipping boundary
-- and ground clearance as a live piece. Test each end against both frames.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local body, match, debris, world = tw.body, tw.match, tw.debris, tw.world

local function profiles(name, fn)
	test("rest geometry: " .. name, function()
		local was, cut = body.tune.rounded, body.tune.bevel
		local ok, err = pcall(function()
			for _, rounded in ipairs { 0, 1 } do
				body.tune.rounded, body.tune.bevel = rounded, 1-rounded
				for _, side in ipairs { "A", "B" } do
					for _, kind in ipairs { "kubb", "king" } do fn(rounded, side, kind) end
				end
			end
		end)
		body.tune.rounded, body.tune.bevel = was, cut
		if not ok then error(err, 0) end
	end)
end

local function pose(side, kind, angle, diagonal)
	local m = match.new { first = side }
	local id = kind == "king" and "king" or "b3"
	local k = id == "king" and m.game.king or m.game.kubbs[id]
	local x, y = tw.frame.point(side, k.pose.x, k.pose.y)
	local b = body.new(kind, id)
	local u = math.sqrt(0.5)
	local qw, qx, qy, qz = tw.quat.fromAxisAngle(diagonal and u or 0, diagonal and u or 1, 0, angle)
	body.setPose(b, x, y, 0, tw.frame.quat(side, qw, qx, qy, qz))
	b.z = -body.lowestZ(b)
	return m, b
end

profiles("a saved lean between the rounded and sharp tipping angles", function(rounded, side, kind)
	local k = body.kinds[kind]
	local sharp = math.atan(k.hx / k.hz)
	local arc = math.atan((k.hx - k.endRadius) / (k.hz - k.endRadius))
	for _, angle in ipairs { arc - 0.001, (arc + sharp) / 2, sharp + 0.001 } do
		for _, endTurn in ipairs { 0, math.pi } do
			local m, b = pose(side, kind, angle + endTurn)
			debris.recordExact(m.debris, m.game, { bodies = { [b.id] = b } }, side)
			expect.eq(body.wouldFall(b), angle > (rounded == 1 and arc or sharp))
			expect.eq(m.debris.exact[b.id] == nil, body.wouldFall(b))
		end
	end
end)

profiles("the cut control kept the square corner when saving a diagonal lean", function(rounded, side, kind)
	local k = body.kinds[kind]
	local sharp = math.atan(math.sqrt(2) * k.hx / k.hz)
	local edge = math.sqrt(2) * (k.hx - k.sideRadius) + k.sideRadius - k.endRadius
	local arc = math.atan(edge / (k.hz - k.endRadius))
	local m, b = pose(side, kind, (arc + sharp) / 2, true)
	expect.truthy(body.wouldFall(b))
	debris.recordExact(m.debris, m.game, { bodies = { [b.id] = b } }, side)
	expect.eq(m.debris.exact[b.id] == nil, rounded == 1)
end)

profiles("a gap hidden by the old square corner wakes a nearly plumb piece", function(rounded, side, kind)
	local m, b = pose(side, kind, math.rad(0.4), true)
	local sharp = b.hx * math.abs(b.r31) + b.hy * math.abs(b.r32) + b.hz * math.abs(b.r33)
	local arc = tw.piece.extent(body.kinds[kind], b.r31, b.r32, b.r33)
	expect.truthy(arc < sharp)
	b.z = match.tune.settleGap + (sharp + arc) / 2
	debris.recordExact(m.debris, m.game, { bodies = { [b.id] = b } }, side)
	local s = { side = side, surface = "grass", pieces = tw.outcome.pieces(m.game, side) }
	debris.applyExact(m.debris, s.pieces, side)
	m.run = function(w)
		expect.truthy(w.byId[b.id].awake)
		world.run(w)
		expect.eq(world.completion(w), "rest")
		expect.truthy(math.abs(body.lowestZ(w.byId[b.id])) < 0.0001)
	end
	expect.eq(match.settleStanding(m, s), rounded)
	expect.eq(match.settleStanding(m, s), 0)
end)
