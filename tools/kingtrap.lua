-- The scripted new player (2026-12-02; the iPhone QA's "king too early" on a first match's
-- second baton). A measuring tool: nothing in the engine changes.
--
--   lua5.4 tools/kingtrap.lua [--seeds 20] [--first 1] [--turns 3] [--scenes day,beach,...] [--computer club] [--off]
--
-- A person against the computer who never moves the circle or the stance: every throw is a
-- swing on the dial at the middle of the plan's power band and at its release (as the golden
-- driver's person swings), with whatever aim the session offers. Every scene, `--seeds`
-- seeds from `--first` (the first team alternating), until the person's side has played `--turns` turns or
-- the match is over. Prints, by scene: the person's batons at field kubbs, how many of those
-- the offered aim lined up through the king (the line from the stance to the circle within
-- the king's reach, throw.kingReach), the early kings the person's throws caused, and the
-- person's kubbs thrown in and how many came to rest in bounds (the round's judgment: thrown
-- less rethrown and punished). --off measures the aim offered before 2026-12-02
-- (throw.tune.kingAware false: the circle on the middle, the stance straight behind it).
--
-- As a module (tests/lua/session/kingtrap.lua): local kt = dofile("tools/kingtrap.lua"),
-- then kt.run { seeds, first, turns, scenes, computer } returns the totals and per scene rows.
local asTool = arg and arg[0] and arg[0]:match("kingtrap%.lua$") ~= nil
if asTool then
	local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
	local imported = {}
	function import(name)
		name = name:gsub("%.lua$", "")
		if imported[name] then return nil end
		imported[name] = true
		return assert(loadfile(root .. "/" .. name .. ".lua"))()
	end
end
import "session/session"
import "core/scenes"
import "session/check"
local session, throw, scenes = tw.web.session, tw.web.throw, tw.scenes
session.useTune("pointer")

local kt = { lats = {}, whys = {} }

local START = { year = 2026, month = 12, day = 2, hour = 10, min = 0 }

-- The arm angles of a swing as a pointer gives them (tests/golden/drive.lua swingArms).
local function swingArms(back, stop)
	local arms, a = { 0, -5 }, -5
	while a > -back do a = math.max(-back, a - 400 / 60); arms[#arms + 1] = a end
	while a < stop do a = math.min(stop, a + 2400 / 60); arms[#arms + 1] = a end
	for _ = 1, 6 do arms[#arms + 1] = stop end
	return arms
end

-- The line from the stance to the circle passes within the king's reach (the same
-- geometry as throw.kingInLine, worked out here so it measures v1.12.0 too).
local function reach()
	local b = tw.body.kinds
	return throw.kingReach and throw.kingReach() or (b.king.hx + b.baton.length / 2 + 0.05)
end
local function lineThroughKing(ts)
	local king
	for _, it in ipairs(ts.items) do if it.kind == "king" and not it.toppled then king = it end end
	if not king then return false end
	local px, py, tx, ty = ts.playerX, ts.playerY, ts.markerX, ts.markerY
	local dx, dy = tx - px, ty - py
	local L2 = dx * dx + dy * dy
	local f = L2 > 0 and ((king.x - px) * dx + (king.y - py) * dy) / L2 or 0
	f = math.max(0, math.min(1, f))
	local cx, cy = px + f * dx - king.x, py + f * dy - king.y
	return cx * cx + cy * cy < reach() ^ 2
end

local function personSwing(s)
	local p = s:aimView().plan
	for _, arm in ipairs(swingArms((p.powerLo + p.powerHi) / 2, p.release)) do
		local f = s:frame { dt = 1 / 60, arm = arm }
		if f.action then return f.action end
	end
	return s:frame { dt = 1 / 60 }.action
end

local function cpuSwing(s)
	for _ = 1, 900 do
		local f = s:frame { dt = 1 / 60 }
		if f.action then return f.action end
	end
	error("the computer did not throw")
end

local function blank()
	return { matches = 0, batons = 0, field = 0, lined = 0, early = 0, kingHit = 0, tossed = 0, out = 0, checked = 0, refused = 0 }
end
local function add(a, b) for k, v in pairs(b) do a[k] = (a[k] or 0) + v end end

-- One match. The person is side A; the computer B.
function kt.match(sceneId, seed, o)
	o = o or {}
	local sc = scenes.get(sceneId)
	local row = blank()
	row.matches = 1
	local s = session.new {
		mode = "match", cpu = "B", computer = o.computer or "club", seed = seed,
		scene = sceneId, surface = sc.surface, set = sc.set, first = (seed % 2 == 1) and "A" or "B",
		start = START, raising = "auto",
	}
	-- the person's rounds of kubbs: the judgment of each (Game:_judge)
	local G = getmetatable(s.m.game).__index
	local judge = G._judge
	local inkasting = false
	G._judge = function(self, ...)
		local r = judge(self, ...)
		if inkasting and self.judgment then
			local j = self.judgment
			row.tossed = row.tossed + j.thrown
			row.out = row.out + j.rethrow + j.punish
		end
		return r
	end
	-- o.check: every person's throw held to the live check (session/check) as it is applied
	local S = session.Session
	local applyThrow = S.applyThrow
	if o.check then
		S.applyThrow = function(self, a)
			if not session.cpuThrow(self, self.setup) then
				local r = tw.web.check.throw(self, a)
				row.checked = row.checked + 1
				if not r.ok then row.refused = row.refused + 1; kt.whys[#kt.whys + 1] = sceneId .. " " .. seed .. ": " .. tostring(r.why) end
			end
			return applyThrow(self, a)
		end
	end
	local ok, err = pcall(function()
		for _ = 1, 400 do
			local need = s:need()
			if need.kind == "over" then return end
			if need.kind == "raise" or need.kind == "punish" then
				local a = need.kind == "raise" and { type = "raise" } or { type = "punish", x = need.cursor.x, y = need.cursor.y }
				assert(s:apply(a).ok ~= false, "the default raise or punishment kubb was refused")
			elseif need.kind == "throw" then
				local turn = s.m.game.turn
				if need.cpu then
					if turn > 2 * (o.turns or 3) then return end
					inkasting = false
					cpuSwing(s)
				else
					if turn > 2 * (o.turns or 3) then return end
					local ts = s.ts
					local baton = need.setup.projectile == "baton"
					inkasting = not baton
					local field = baton and ts.markerKind == "field" and not need.setup.kingShot
					if baton then row.batons = row.batons + 1 end
					if field then
						row.field = row.field + 1
						if lineThroughKing(ts) then row.lined = row.lined + 1 end
					end
					local kid, mx = need.setup.kubb, ts.markerX
					personSwing(s)
					if not baton and kid then
						local k = s.m.game.kubbs[kid]
						if k and k.pose then
							local e = k.pose.x - mx
							kt.lats[#kt.lats + 1] = e
						end
					end
					local text = s.m.text or ""
					if text:find("^king down early") then row.early = row.early + 1; row.kingHit = row.kingHit + 1
					elseif text:find("stood back up", 1, true) then row.kingHit = row.kingHit + 1 end
				end
			else
				error("unexpected need " .. tostring(need.kind))
			end
		end
	end)
	G._judge = judge
	S.applyThrow = applyThrow
	if not ok then error(sceneId .. " seed " .. seed .. ": " .. tostring(err), 0) end
	return row
end

function kt.run(o)
	o = o or {}
	local ids = o.scenes
	if not ids then
		ids = {}
		for _, sc in ipairs(scenes.list) do ids[#ids + 1] = sc.id end
	end
	local total, rows = blank(), {}
	for _, id in ipairs(ids) do
		local r = blank()
		local first = o.first or 1
		for seed = first, first + (o.seeds or 20) - 1 do add(r, kt.match(id, seed, o)) end
		rows[#rows + 1] = { scene = id, row = r }
		add(total, r)
	end
	return total, rows
end

if asTool then
	local o = { seeds = 20, turns = 3 }
	local i = 1
	while i <= #arg do
		local k = arg[i]
		if k == "--seeds" then o.seeds = tonumber(arg[i + 1]); i = i + 1
		elseif k == "--first" then o.first = tonumber(arg[i + 1]); i = i + 1
		elseif k == "--turns" then o.turns = tonumber(arg[i + 1]); i = i + 1
		elseif k == "--computer" then o.computer = arg[i + 1]; i = i + 1
		elseif k == "--off" then throw.tune.kingAware = false
		elseif k == "--scenes" then
			o.scenes = {}
			for id in arg[i + 1]:gmatch("[^,]+") do o.scenes[#o.scenes + 1] = id end
			i = i + 1
		end
		i = i + 1
	end
	local t0 = os.clock()
	local total, rows = kt.run(o)
	local function line(name, r)
		print(string.format("%-11s %3d matches  batons %4d  at field %3d  lined through the king %3d  early kings %3d (king hit %3d)  kubbs in %3d of %3d (%.1f%%)",
			name, r.matches, r.batons, r.field, r.lined, r.early, r.kingHit, r.tossed - r.out, r.tossed,
			r.tossed > 0 and 100 * (r.tossed - r.out) / r.tossed or 0))
	end
	print(string.format("engine %s, %d seeds from %d, %d turns a side, %s", tw.engine and tw.engine.version or "?",
		o.seeds, o.first or 1, o.turns, o.computer or "club"))
	for _, x in ipairs(rows) do line(x.scene, x.row) end
	line("all", total)
	local l = {}
	for i, e in ipairs(kt.lats) do l[i] = math.abs(e) end
	table.sort(l)
	if #l > 0 then
		print(string.format("the person's kubbs at rest, across from the circle: median %.3f m, 90th %.3f m, 95th %.3f m, most %.3f m (%d)",
			l[(#l + 1) // 2], l[math.ceil(#l * 0.9)], l[math.ceil(#l * 0.95)], l[#l], #l))
	end
	print(string.format("(%.1f s)", os.clock() - t0))
end

return kt
