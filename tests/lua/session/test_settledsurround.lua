-- The surroundings of what the engine raised and placed (0.17.0): each setup.settled
-- entry's `others` and `king`, in the raiser's view frame as the pieces stood while it was
-- done, are what raiseInfo (or punishInfo) gives a person raising (or placing) the same
-- kubbs by hand. Output only: nothing in a snapshot or a hash.
import "session/session"
import "session/json"
import "session/wide"
import "core/autothrow"
import "core/frame"
tw.web.session.useTune("pointer")
local session, json, autothrow, frame, wide = tw.web.session, tw.web.json, tw.autothrow, tw.frame, tw.web.wide

local START = { year = 2026, month = 11, day = 22, hour = 12, min = 0 }

local function personThrow(s, r, wild)
	local ts = s.ts
	local c = autothrow.choose(s.setup, r, 1)
	tw.web.throw.showAim(ts, c)
	local L, how = tw.web.throw.cpuLaunch(ts, c)
	if wild and s.setup.projectile == "kubb" then L.swivel = L.swivel + 1.2 end
	ts.playerX, ts.playerY = c.x, c.y
	s:apply(json.decode(json.encode(s:throwAction(L, how, { scripted = true, back = c.swing.back,
		stop = c.swing.releaseAngle }))))
end

-- Plays until stop(s, need) is true (returns true then), or the end (false).
local function playUntil(s, stop, wild)
	local r = autothrow.rng(7)
	for _ = 1, 4000 do
		local n = s:need()
		if n.kind == "over" then return false end
		if stop(s, n) then return true end
		if n.kind == "raise" then
			s:apply { type = "raise" }
		elseif n.kind == "punish" then
			s:apply { type = "punish", x = n.cursor.x, y = n.cursor.y }
		elseif n.cpu then
			for _ = 1, 2000 do if s:frame { dt = 1 / 30 }.action then break end end
		else
			personThrow(s, r, wild)
		end
	end
	return false
end

local function samePose(a, b, what)
	expect.near(a.x, b.x, 1e-12, what .. " x")
	expect.near(a.y, b.y, 1e-12, what .. " y")
	expect.near(a.angle or 0, b.angle or 0, 1e-12, what .. " angle")
	expect.eq(a.standing, b.standing, what .. " standing")
end

local function sameOthers(got, want, what)
	expect.eq(#got, #want, what .. ": as many others")
	for i, w in ipairs(want) do
		expect.eq(got[i].id, w.id, what .. " other " .. i)
		samePose(got[i].pose, w.pose, what .. " " .. w.id)
	end
end

-- A person's side raising (and placing) by hand at the first chance after `from`
-- settles; the same snapshot restored with Raising: Automatic, where the engine does it
-- and hands it out. Their surroundings must agree, entry by entry.
local function compare(o, wild, want)
	local s = session.new(o)
	local found = playUntil(s, function(_, n)
		if want then return n.kind == want end
		return n.kind == "raise" or n.kind == "punish"
	end, wild)
	expect.truthy(found, "a settle by hand")
	local snap = s:snapshot()
	local byHand = {}
	while true do
		local n = s:need()
		if n.kind == "raise" then
			local info = s:raiseInfo()
			byHand[#byHand + 1] = { kind = "raise", side = n.side, kubb = n.kubb, others = info.others, king = info.king }
			s:apply { type = "raise" }
			byHand[#byHand].standing = frame.pose(n.side, s.m.game.kubbs[n.kubb].pose)
		elseif n.kind == "punish" then
			local info = s:punishInfo()
			local king
			for _, k in ipairs(info.keepOut) do if k.kind == "king" then king = k end end
			byHand[#byHand + 1] = { kind = "punish", side = n.side, kubb = n.kubb, others = info.others, king = king }
			s:apply { type = "punish", x = n.cursor.x, y = n.cursor.y }
		else
			break
		end
	end
	local d = json.decode(snap, true)
	d.opts.raising = "auto"
	local a = session.restore(json.encode(d))
	local n = a:need()
	expect.eq(n.kind, "throw")
	local list = n.setup.settled and n.setup.settled.list or {}
	expect.eq(#list, #byHand, "the engine did what the person did")
	for i, e in ipairs(list) do
		local h = byHand[i]
		expect.eq(e.kind, h.kind); expect.eq(e.id, h.kubb); expect.eq(e.side, h.side)
		sameOthers(e.others, h.others, e.kind .. " " .. e.id)
		if e.kind == "raise" then samePose(e.king, h.king, "the king")
		else expect.near(e.king.x, h.king.x, 1e-12); expect.near(e.king.y, h.king.y, 1e-12) end
	end
	-- In the world view the standing endpoint and the next throw's item are
	-- directly comparable, whichever side raised the kubb.
	local world = wide.out(a:view(), { kind = "side" }, a.frameSide, a.frameSide)
	local items = {}
	for _, item in ipairs(world.items) do items[item.id] = item end
	for _, entry in ipairs(world.need.setup.settled.list) do
		local item = assert(items[entry.id])
		expect.near(entry.restZ, item.z, 1e-12, entry.id .. " absolute centre height")
		local q = assert(entry.seat)
		local dot = q.qw * item.qw + q.qx * item.qx + q.qy * item.qy + q.qz * item.qz
		expect.near(math.abs(dot), 1, 1e-12, entry.id .. " raised at its actual tilt")
	end
	return list, a, n, byHand
end

local function person(side)
	local t = {}
	t[side] = { name = "Ada", players = { { name = "Ada", level = "club", key = "m1" } } }
	return t
end

test("surroundings: Team A raising, as raiseInfo gives a person the same kubbs", function()
	local list = compare({ mode = "match", seed = 31, cpu = "B", raising = "hand", start = START, maxTurns = 14,
		teams = person("A") })
	expect.truthy(#list > 0)
	for _, e in ipairs(list) do expect.eq(e.side, "A") end
end)

test("surroundings: Team B raising", function()
	local list = compare({ mode = "match", seed = 32, cpu = "A", raising = "hand", start = START, maxTurns = 14,
		teams = person("B") })
	expect.truthy(#list > 0)
	for _, e in ipairs(list) do expect.eq(e.side, "B") end
end)

test("surroundings: a punishment kubb, as punishInfo gives it", function()
	-- pass and play, every kubb thrown wide, so a person places the punishment kubb
	local list = compare({ mode = "match", seed = 41, raising = "hand", start = START, maxTurns = 10,
		teams = { A = { players = { "Mighty Maple" } }, B = { players = { "Quiet Juniper" } } } }, true, "punish")
	local p = 0
	for _, e in ipairs(list) do if e.kind == "punish" then p = p + 1 end end
	expect.truthy(p > 0, "a punishment kubb among them")
end)

test("surroundings: a later raise sees the earlier one standing; the wide view turns them", function()
	local list, a, n, byHand = compare({ mode = "match", seed = 31, cpu = "B", raising = "hand", start = START, maxTurns = 14,
		teams = person("A") })
	if #list >= 2 then
		local first = list[1]
		local seenStanding = false
		for _, o in ipairs(list[2].others) do
			if o.id == first.id then
				samePose(o.pose, byHand[1].standing, "the first raised kubb, standing, among the second's others")
				seenStanding = true
			end
		end
		expect.truthy(seenStanding)
	end
	local r = wide.out({ need = json.decode(json.encode(n)) }, { kind = "side" }, a.frameSide, a.frameSide)
	for i, e in ipairs(r.need.setup.settled.list) do
		local v = list[i]
		expect.eq(e.frame, "world")
		samePose(e.king, frame.pose(v.side, v.king), "the king, world")
		for j, o in ipairs(e.others) do samePose(o.pose, frame.pose(v.side, v.others[j].pose), "other, world") end
	end
	-- and a restore after hands out none, as before
	local c = session.restore(a:snapshot())
	expect.eq(c:need().setup.settled, nil)
end)

test("surroundings: a team of computers raising in a mixed match", function()
	local s = session.new { mode = "match", seed = 31, raising = "hand", start = START, maxTurns = 14, teams = {
		A = { players = { { name = "Mighty Maple" }, { cpu = true, level = "pro" } } },
		B = { players = { { cpu = true, level = "beginner" }, { cpu = true, level = "pro" } } } } }
	-- Observe the pitch as each decision is taken. Its final positions can
	-- differ after a standing neighbour loses its prop.
	local observed = {}
	local game, methods = s.m.game, getmetatable(s.m.game)
	local watching = setmetatable({}, { __index = methods })
	watching.__index = watching
	function watching:raise(choice, policy, id)
		local side, piece = self.defender, id or self.current
		if side == "B" then
			local others = {}
			for _, k in ipairs(self:onPitch()) do
				-- (a kubb leaning on another is handed out as it would lie flat)
				if k.id ~= piece then others[#others + 1] = { id = k.id, pose = frame.pose(side, tw.raising.flat(k.pose)) } end
			end
			observed[piece] = { others = others, king = frame.pose(side, self.king.pose) }
		end
		return methods.raise(self, choice, policy, id)
	end
	setmetatable(game, watching)
	local checked = 0
	playUntil(s, function(_, n)
		if n.kind ~= "throw" or not n.setup.settled then return false end
		for _, e in ipairs(n.setup.settled.list) do
			if e.kind == "raise" and e.side == "B" then
				local before = assert(observed[e.id])
				sameOthers(e.others, before.others, "B's raise " .. e.id)
				samePose(e.king, before.king, "the king")
				checked = checked + 1
			end
		end
		return false
	end)
	expect.truthy(checked > 0, "the computers' team raised and was handed out: " .. checked)
end)
