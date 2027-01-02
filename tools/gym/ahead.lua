-- A computer that looks ahead, for the Kubb Gym only (docs/notes/gym.md "Looking ahead").
-- Before a baton it lists what it could do (each kubb it may go at, from a few places along
-- the line), throws each one many times in the physics with its own level's mistakes, and
-- takes the one that leaves the best position by the position values
-- (tools/gym/position.lua, tools/gym/value.mjs). Far too slow for a game: it is there to
-- show what better choices are worth, and which choices they are. Inkasts, raising and the
-- hand are the level's own. It draws nothing from the match's stream.
--
--   ahead.setup { value = table, position = module, world = newWorld(s), settle = fn(match, side) }
--   local a = ahead.choose(s, r, level, m, tries)
--   ahead.last  { n (candidates), took (its index; 1 is the level's own choice), gain, intent, own }
local match, world, autothrow = tw.match, tw.world, tw.autothrow
local plan, read, cpu = tw.plan, tw.read, tw.cpu
local ahead = { margin = 1 }   -- standard errors a candidate must beat the level's own by
local env
-- AHEAD_COUNT: judge a throw by the field kubbs it takes, not by the position it leaves.
-- AHEAD_FIELD=n: only with n field kubbs or more standing.
local COUNT = os.getenv("AHEAD_COUNT") == "1"
local FIELD = tonumber(os.getenv("AHEAD_FIELD") or 0)
-- AHEAD_DUMP=file: every candidate looked at, each thrown every time, with the standing field
-- kubbs as it faces them: one line a decision, for working out what makes a throw good.
local DUMP = os.getenv("AHEAD_DUMP") and io.open(os.getenv("AHEAD_DUMP"), "a")
-- AHEAD_SHORT=n: only the level's own and the n others the fitted rule likes best, each thrown
-- every time. AHEAD_RULE=1: no throws at all, the rule's own pick.
local SHORT = tonumber(os.getenv("AHEAD_SHORT") or 0)
local RULE = os.getenv("AHEAD_RULE") == "1"
local fitted = (SHORT > 0 or RULE) and dofile(os.getenv("AHEAD_TABLE") or "build/gym/short.lua") or nil

-- The rule: the kubbs a baton should take on the line from c's stance to its aim.
local function guess(c, s, field, level)
	local w = fitted[level] or fitted.club
	local sx, sy = c.stance.x, c.stance.y
	local dx, dy = c.tx - sx, c.ty - sy
	local r = math.sqrt(dx * dx + dy * dy)
	local ux, uy = dx / r, dy / r
	local v = w.r * r / 5 + w.r2 * (r / 5) ^ 2 + w.side * math.abs(ux)
	for _, p in ipairs(s.pieces) do
		if field[p.id] then
			local ax, ay = p.x - sx, p.y - sy
			local al, lat = ax * ux + ay * uy - r, math.abs(ax * uy - ay * ux)
			local i, j = 1, 1
			while fitted.lat[i] and lat >= fitted.lat[i] do i = i + 1 end
			while fitted.along[j] and al >= fitted.along[j] do j = j + 1 end
			v = v + ((w[j] or {})[i] or 0)
		end
	end
	return v
end

function ahead.setup(o) env = o end
function ahead.key(s) return env.position.keys(env.position.read(s))[1] end

-- A copy of match m to try a throw in. The pitch is shared: a throw does not change it.
local function copy(m)
	local seen = {}
	if m.ground then seen[m.ground] = m.ground end
	local function go(t)
		if type(t) ~= "table" then return t end
		local c = seen[t]
		if c then return c end
		c = {}
		seen[t] = c
		for k, v in next, t do c[go(k)] = go(v) end
		return setmetatable(c, getmetatable(t))
	end
	return go(m)
end

-- The chance side `side` wins from match c, its next throw not yet set up.
local function worth(c, side)
	if not match.over(c) then
		env.settle(c, side)
		local s = match.setup(c)
		if s then
			local v = env.position.value(env.value, env.position.read(s)) or 0.5
			return s.side == side and v or 1 - v
		end
	end
	return c.game.winner == side and 1 or 0
end

-- What could be thrown: the level's own decision first, then every target from straight
-- behind and from a step either way, and through each pair of field kubbs.
local function candidates(s, own)
	local t, pos = autothrow.tune, read.byId(s)
	local list, hw = { own }, t.halfWidth
	local function add(p, x)
		if x < -hw or x > hw then return end
		for _, c in ipairs(list) do
			if c.on == p.id and math.abs(c.stance.x - x) < 0.08 then return end
		end
		local py = s.forwardY or s.lineY
		if py > p.y - t.minRange then py = p.y - t.minRange end
		if py < s.lineY then py = s.lineY end
		local kt = s.kingTune or cpu.tune.king
		if read.kingMargin(s, x, py, p.x, p.y, kt) < 0 then return end
		local c = {}
		for k, v in pairs(own) do c[k] = v end
		local dx, dy = p.x - x, p.y - py
		c.on, c.tx, c.ty, c.standY, c.stance = p.id, p.x, p.y, py, { x = x, y = py }
		c.arc = plan.arcFor("baton", math.sqrt(dx * dx + dy * dy), s.law)
		list[#list + 1] = c
	end
	for _, id in ipairs(s.targets) do
		local p = pos[id]
		if p and p.role ~= "king" then
			local x0 = math.max(-hw, math.min(hw, p.x))
			add(p, x0)
			add(p, x0 - 0.6)
			add(p, x0 + 0.6)
			if p.role == "field" then
				for _, id2 in ipairs(s.targets) do
					local g = pos[id2]
					local py = math.max(s.lineY, math.min(s.forwardY or s.lineY, p.y - t.minRange))
					if g and g ~= p and g.role == "field" and g.y > p.y + 0.02 and (g.x - p.x) ^ 2 + (g.y - p.y) ^ 2 < 1 then
						add(p, p.x - (g.x - p.x) * (p.y - py) / (g.y - p.y))
					end
				end
			end
		end
	end
	return list
end

function ahead.choose(s, r, level, m, tries)
	ahead.last = nil
	if s.kind == "toss" or s.kingShot then return autothrow.choose(s, r, 1, level) end
	local field, standing = {}, 0
	for _, p in ipairs(s.pieces) do
		if p.role == "field" and p.half ~= s.side and not p.toppled then field[p.id] = true; standing = standing + 1 end
	end
	if standing < FIELD then return autothrow.choose(s, r, 1, level) end
	local own = cpu.decide(s, r, level)
	local list = candidates(s, own.intent)
	local decide = cpu.decide
	local pick = 1
	if fitted and #list > 1 then
		local o = {}
		for i = 2, #list do o[#o + 1] = { guess(list[i], s, field, level), i } end
		table.sort(o, function(x, y) if x[1] ~= y[1] then return x[1] > y[1] end return x[2] < y[2] end)
		if RULE then
			if o[1][1] > guess(list[1], s, field, level) + 0.03 then pick = o[1][2] end
			ahead.last = { n = #list, took = pick, gain = 0, intent = list[pick], own = own.intent }
		else
			local cut = { list[1] }
			for i = 1, math.min(SHORT, #o) do cut[i + 1] = list[o[i][2]] end
			list = cut
		end
	end
	if #list > 1 and not RULE then
		-- the same mistakes for every candidate, from a stream of its own
		local seeds, f = {}, r.fork(0x41686561)
		for k = 1, tries do seeds[k] = 1 + math.floor(f.next() * 2147483000) end
		local now = list[1]
		cpu.decide = function() return { kind = "baton", intent = now, why = own.why } end
		local sums = {}
		local function try(i, from, to)
			now = list[i]
			local x = sums[i] or {}
			sums[i] = x
			for k = from, to do
				local a = autothrow.choose(s, autothrow.rng(seeds[k]), 1, level)
				local w = env.world(s)
				autothrow.launch(w, s, a)
				world.run(w)
				if COUNT then
					local n = 0
					if a.legal then for _, id in ipairs(world.result(w).toppled) do if field[id] then n = n + 1 end end end
					x[k] = n
				else
					local c = copy(m)
					match.resolve(c, world.result(w), not a.legal)
					x[k] = worth(c, s.side)
				end
			end
		end
		local function mean(i, to)
			local v = 0
			for k = 1, to do v = v + sums[i][k] end
			return v / to
		end
		if DUMP then
			local out = {}
			for i = 1, #list do
				try(i, 1, tries)
				local c, ks = list[i], {}
				for _, p in ipairs(s.pieces) do
					if p.kind == "kubb" and not p.toppled then
						ks[#ks + 1] = string.format('["%s",%.4f,%.4f,%.3f,%d]', p.id, p.x, p.y, 2 * math.atan(p.qz or 0, p.qw or 1), field[p.id] and 1 or 0)
					end
				end
				local n0, q = 0, 0
				for k = 1, tries do if sums[i][k] > 0 then n0 = n0 + 1 end q = q + sums[i][k] ^ 2 end
				out[i] = string.format('{"on":"%s","x":%.4f,"y":%.4f,"tx":%.4f,"ty":%.4f,"arc":%.2f,"v":%.4f,"hit":%.4f,"q":%.4f%s}', c.on, c.stance.x,
					c.stance.y, c.tx, c.ty, c.arc or 0, mean(i, tries), n0 / tries, q / tries, i == 1 and ',"k":[' .. table.concat(ks, ",") .. "]" or "")
			end
			DUMP:write('{"level":"' .. tostring(level) .. '","c":[' .. table.concat(out, ",") .. "]}\n")
			DUMP:flush()
		end
		-- a third of the tries for all, the rest for the level's own and the best four
		local first = SHORT > 0 and tries or math.max(1, tries // 3)
		for i = 1, #list do try(i, 1, first) end
		local order = {}
		for i = 2, #list do order[#order + 1] = { i, mean(i, first) } end
		table.sort(order, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
		try(1, first + 1, tries)
		local gain = 0
		for k = 1, math.min(4, #order) do
			local i = order[k][1]
			try(i, first + 1, tries)
			local d, q = 0, 0
			for j = 1, tries do local e = sums[i][j] - sums[1][j]; d, q = d + e, q + e * e end
			d = d / tries
			local se = math.sqrt(math.max(0, q / tries - d * d) / tries)
			if d > gain and d > ahead.margin * se then pick, gain = i, d end
		end
		ahead.last = { n = #list, took = pick, gain = gain, intent = list[pick], own = own.intent }
	end
	local chosen = list[pick]
	cpu.decide = function() own.intent = chosen; cpu.last = own; return own end
	local a = autothrow.choose(s, r, 1, level)
	cpu.decide = decide
	return a
end

return ahead
