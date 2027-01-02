-- The judge, for the Kubb Gym only (docs/notes/gym.md "The judge"): was that the right play?
-- At a decision it lists what else could have been done, throws each one many times with the
-- level's own mistakes, plays the turn out as the level plays, and reads the chance of winning
-- from the position the other team is left with (tools/gym/position.lua, tools/gym/value.mjs).
-- Every option meets the same mistakes, so what is measured is the choice and not the throw.
-- A measuring tool: the match it looks at goes on as if it had not looked.
--
--   judge.setup { value = table, position = module, world = newWorld(s), settle = fn(match), use = fn(side) }
--   judge.look(m, s, level, seed, tries) -> { kind, left, key, options = { { name, ..., a, b } } }
--     a and b: the option's mean over the first and the second half of the tries, so a best
--     option picked on one half is measured on the other (picked and measured on the same
--     tries, the best of ten looks better than it is). options[1] is the level's own choice.
local match, world, autothrow = tw.match, tw.world, tw.autothrow
local plan, read, cpu = tw.plan, tw.read, tw.cpu
local judge = {}
local env

function judge.setup(o) env = o end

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

local function throw(c, s, r, level)
	local a = autothrow.choose(s, r, 1, level)
	local w = env.world(s)
	autothrow.launch(w, s, a)
	world.run(w)
	local res = world.result(w)
	match.resolve(c, res, not a.legal)
	return res, a.legal
end

-- ---------- what else a baton could do ----------

local function batonOptions(s, own)
	local t, pos = autothrow.tune, read.byId(s)
	local hw = t.halfWidth
	local list = { { name = "own", intent = own } }
	local kt = s.kingTune or cpu.tune.king
	local function add(name, p, x, arcBy, behind)
		if x < -hw or x > hw then return end
		local py = s.forwardY or s.lineY
		if py > p.y - t.minRange then py = p.y - t.minRange end
		if py < s.lineY then py = s.lineY end
		for _, o in ipairs(list) do
			local c = o.intent
			if c.on == p.id and math.abs(c.stance.x - x) < 0.08 and (o.arcBy or 0) == (arcBy or 0) then
				-- the same throw under a better name
				if behind and o.name ~= "own" then o.name, o.behind = name, behind elseif behind then o.behind = behind; o.also = name end
				return
			end
		end
		if read.kingMargin(s, x, py, p.x, p.y, kt) < 0 then return end
		local c = {}
		for k, v in pairs(own) do c[k] = v end
		local dx, dy = p.x - x, p.y - py
		c.on, c.tx, c.ty, c.standY, c.stance = p.id, p.x, p.y, py, { x = x, y = py }
		c.arc = plan.arcFor("baton", math.sqrt(dx * dx + dy * dy), s.law) + (arcBy or 0)
		list[#list + 1] = { name = name, intent = c, arcBy = arcBy, behind = behind }
	end
	-- the stance from which q stands right behind p
	local function through(p, q)
		local py = math.max(s.lineY, math.min(s.forwardY or s.lineY, p.y - t.minRange))
		return p.x - (q.x - p.x) * (p.y - py) / (q.y - p.y)
	end
	for _, id in ipairs(s.targets) do
		local p = pos[id]
		if p and p.role ~= "king" then
			local x0 = math.max(-hw, math.min(hw, p.x))
			add("straight", p, x0)
			if p.role == "field" then
				for _, q in ipairs(s.pieces) do
					if q ~= p and q.kind == "kubb" and not q.toppled and q.half ~= s.side and q.y > p.y + 0.02 then
						local far = math.sqrt((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2)
						if q.role == "field" and far < 1.2 then add("pair", p, through(p, q), nil, far)
						elseif q.role == "base" and far < 4 then add("double", p, through(p, q), nil, far) end
					end
				end
			end
			add("side", p, x0 - 0.8)
			add("side", p, x0 + 0.8)
		end
	end
	local o = own
	local p = pos[o.on]
	if p and p.role ~= "king" then
		-- the level's own stance and kubb, aimed at its centre and not at its lane's middle
		if math.abs(o.tx - p.x) > 0.01 or math.abs(o.ty - p.y) > 0.01 then add("centre", p, o.stance.x, 0.01) end
		add("lower, 3", p, o.stance.x, -3)
		add("lower", p, o.stance.x, -6)
		add("lower, 12", p, o.stance.x, -12)
		add("higher", p, o.stance.x, 6)
	end
	return list
end

-- ---------- what else an inkast could do ----------

-- A plan for every kubb left to throw in: where the basket is and how it is filled. Each is
-- the level's own inkast with the numbers of `set` in place while it decides.
local function tossOptions(s, lname)
	local t, ik = autothrow.tune, autothrow.tune.inkast[lname]
	local x, y = t.basketX, ik.basketY or t.basketY
	local list = { { name = "own" } }
	local function add(name, o) o.name = name; list[#list + 1] = o end
	for _, d in ipairs { 0.6, 1.3, 2.1, 2.7 } do add("deep", { x = x, y = y + d }) end
	add("inside", { x = 1.3, y = y })
	-- what the inkastare of docs/reference/plays/inkast.md do, by the play's name
	-- inkast.single: one kubb about a metre in from the sideline
	if (s.of or 0) <= 2 then add("single", { x = 1.5, y = y }) end
	-- nearer the corner of the lines (cpu.tune.pack, which this found)
	add("chase", { x = 2.2, y = 4.2, front = 4.08, maxX = 2.35 })
	add("chase hard", { x = 2.35, y = 4.12, front = 4.05, maxX = 2.45 })
	-- inkast.steer: the same spots from further along the baseline, and rolled the other way
	add("step in 1", { step = 1 })
	add("step in 2", { step = 2 })
	add("no roll", { spin = 0 })
	add("roll in", { spin = -1 })
	if s.n > 1 then
		-- wood on wood is the big mistake (yt-5lFgN6X7ii0): room left between the kubbs
		add("room", { gap2 = 0.12, rowStep = 0.14 })
		-- inkast.adapt: the rest in the other corner
		add("other corner", { flip = true })
	end
	add("inside deep", { x = 1.0, y = y + 2.1 })
	local know = cpu.tune.depth[lname] ~= 0
	add(know and "row" or "column", { depth = know and 0 or 1 })
	if not know then add("deep column", { x = x, y = y + 1.3, depth = 1 }) end
	local left = (s.of or 1) - (s.n or 1) + 1
	-- short as many as the team clears, the rest far back in a group
	for _, keep in ipairs { 3, 4, 5 } do
		if (s.of or 0) > keep and s.n <= keep + 1 then add("short " .. keep, { keep = keep, x = x, y = y + 2.7 }) end
	end
	-- each kubb a step in front of a base kubb still standing, to take both with one baton
	local bases = {}
	for _, p in ipairs(s.pieces) do
		if p.role == "base" and p.half ~= s.side and not p.toppled then bases[#bases + 1] = p end
	end
	table.sort(bases, function(a, b) return a.x < b.x end)
	if #bases > 0 then
		-- a base kubb counts only with every field kubb down, so it is the last field kubb that
		-- takes one along: the others short, the last one or two in front of a base kubb
		if (s.of or 0) > 1 then
			add("last before base", { bases = bases, gap = 0.22, last = 1 })
			add("last before base, far", { bases = bases, gap = 0.45, last = 1 })
		end
		if (s.of or 0) > 2 then add("last 2 before base", { bases = bases, gap = 0.22, last = 2 }) end
		for _, gap in ipairs { 0.35, 0.8 } do add("before base", { bases = bases, gap = gap }) end
		if left > 1 and (s.of or 0) > 3 and s.n <= 4 then add("short 3, before base", { bases = bases, gap = 0.35, keep = 3 }) end
	end
	return list
end

local decide = cpu.decide
local function tossWith(o, s, r, level)
	local lname = cpu.levelName(s, level)
	local t, ik, dt = autothrow.tune, autothrow.tune.inkast[lname], cpu.tune.depth
	if o.keep and (s.n or 1) <= o.keep then return decide(s, r, level) end
	if o.last and (s.of or 1) - (s.n or 1) + 1 > o.last then return decide(s, r, level) end
	if o.bases then
		local d = decide(s, r, level)
		-- the base kubb with the fewest field kubbs in front of it, the nearest to the basket's side first
		local best, bn
		for _, b in ipairs(o.bases) do
			local n = 0
			for _, p in ipairs(s.pieces) do
				if p.role == "field" and p.half ~= s.side and math.abs(p.x - b.x) < 0.3 and p.y > b.y - 1.2 then n = n + 1 end
			end
			-- a tie goes to the base kubb nearest the corner the others went to
			if not bn or n < bn or n == bn and math.abs(b.x - d.intent.tx) < math.abs(best.x - d.intent.tx) then best, bn = b, n end
		end
		d.intent.tx, d.intent.ty = best.x, best.y - o.gap - 0.2 * bn
		return d
	end
	-- raw: a team's own numbers (tools/gym/versus.lua) are served by the tables' metatables,
	-- and a raw value covers them until it is taken away again
	local put = {}
	local function set(tt, k, v)
		if not v then return end
		put[#put + 1] = { tt, k, rawget(tt, k) }
		rawset(tt, k, v)
	end
	set(t, "basketX", o.x)
	set(t, "basketY", o.y)
	set(ik, "basketY", o.y)
	set(dt, lname, o.depth)
	set(dt, "front", o.front)
	set(t, "spotMinY", o.front)
	set(t, "spotMaxX", o.maxX)
	set(dt, "gap", o.gap2)
	set(t, "rowStep", o.rowStep)
	set(ik, "spin", o.spin)
	local basket = cpu.basket
	if o.flip then
		-- the corner the turn's kubbs did not start in, and then that one
		cpu.basket = function(s2, r2)
			o.side = o.side or -(basket(s2, r2))
			return o.side, 0, 0, false
		end
	end
	local d = decide(s, r, level)
	cpu.basket = basket
	if o.step then
		local it = d.intent
		local x = it.tx - (it.tx < 0 and -1 or 1) * o.step
		it.stance = { x = math.max(-t.halfWidth, math.min(t.halfWidth, x)), y = it.standY }
	end
	for i = #put, 1, -1 do rawset(put[i][1], put[i][2], put[i][3]) end
	return d
end

-- ---------- the look ----------

function judge.look(m, s, level, seed, tries)
	if s.kingShot then return nil end
	if env.minField then
		local n = 0
		for _, p in ipairs(s.pieces) do if p.role == "field" and p.half ~= s.side and not p.toppled then n = n + 1 end end
		if n < env.minField then return nil end
	end
	local side, turn = s.side, m.game.turn
	local keep = cpu.last
	local lname = cpu.levelName(s, level)
	local r0 = autothrow.rng(seed)
	local own = decide(s, r0, level)
	local toss = s.kind == "toss"
	local list = toss and tossOptions(s, lname) or batonOptions(s, own.intent)
	local shape = {}
	for _, p in ipairs(s.pieces) do if p.role == "field" and not p.toppled then shape[#shape + 1] = { p.x, p.y, p.half == side and 1 or 0 } end end
	local out = { pieces = shape, kind = toss and "toss" or "baton", n = s.n, of = s.of, play = own.why.play, turn = turn,
		key = env.position.keys(env.position.read(s))[1], options = {} }
	if #list < 2 and not env.grade then cpu.last = keep; return nil end
	if env.grade then
		-- for a report on one game (docs/notes/gym.md "The judge"): who throws, how the match stands, the pitch
		out.side, out.value = side, env.position.value(env.value, env.position.read(s))
		out.pitch = {}
		for _, p in ipairs(s.pieces) do
			if p.kind ~= "baton" and not p.toppled then
				out.pitch[#out.pitch + 1] = { p.x, p.y, p.role == "king" and "king" or p.role == "base" and "base" or "field", p.half == side and 1 or 0 }
			end
		end
	end
	-- a level that tries throws first does so for the throw looked at, and not in the turns played
	-- out after it, which would take hours
	local better = tw.rehearse and tw.rehearse.better
	if better then tw.rehearse.better = function(_, _, _, d) return d end end
	local isField = {}
	for _, p in ipairs(s.pieces) do if p.role == "field" and p.half ~= side then isField[p.id] = true end end
	local seeds = {}
	for k = 1, tries do seeds[k] = 1 + math.floor(r0.next() * 2147483000) end
	for i, o in ipairs(list) do
		local sum, fell, left = { 0, 0 }, { 0, 0 }, { 0, 0 }
		for k = 1, tries do
			local r = autothrow.rng(seeds[k])
			local c = copy(m)
			local first = true
			cpu.decide = function(s2, r2, lv)
				local d
				if s2.kind == "toss" then
					d = (toss and i > 1) and tossWith(o, s2, r2, lv) or decide(s2, r2, lv)
				elseif first and not toss then
					d = { kind = "baton", intent = o.intent, why = own.why }
				else d = decide(s2, r2, lv) end
				first = false
				cpu.last = d
				return d
			end
			local res, legal = throw(c, s, r, level)
			cpu.decide = decide
			local h = k <= tries // 2 and 1 or 2
			if not toss and legal then
				for _, id in ipairs(res.toppled) do if isField[id] then fell[h] = fell[h] + 1 end end
			end
			local v
			while true do
				if match.over(c) then v = c.game.winner == side and 1 or 0; break end
				env.settle(c)
				env.use(c.game.attacker)
				local s2 = match.setup(c)
				if not s2 then v = c.game.winner == side and 1 or 0; break end
				if s2.side ~= side or c.game.turn ~= turn then
					-- what the turn left standing of the field kubbs it was thrown at
					for _, p in ipairs(s2.pieces) do
						if p.role == "field" and p.half == s2.side and not p.toppled then left[h] = left[h] + 1 end
					end
					v = env.position.value(env.value, env.position.read(s2)) or 0.5
					if s2.side ~= side then v = 1 - v end
					break
				end
				if toss and i > 1 then
					cpu.decide = function(s3, r3, lv)
						local d = s3.kind == "toss" and tossWith(o, s3, r3, lv) or decide(s3, r3, lv)
						cpu.last = d
						return d
					end
				end
				throw(c, s2, r, level)
				cpu.decide = decide
			end
			sum[h] = sum[h] + v
		end
		local row = { name = o.name, a = sum[1] / (tries // 2), b = sum[2] / (tries - tries // 2), also = o.also, behind = o.behind }
		local na, nb = tries // 2, tries - tries // 2
		if not toss then row.fa, row.fb = fell[1] / na, fell[2] / nb end
		row.la, row.lb = left[1] / na, left[2] / nb
		if toss then
			row.x, row.y, row.gap = o.x, o.y, o.gap
			if env.grade then
				local it = (i == 1 and own or tossWith(o, s, autothrow.rng(seeds[1]), level)).intent
				row.tx, row.ty, row.sx, row.sy = it.tx, it.ty, it.stance and it.stance.x, it.stance and it.stance.y
			end
		else
			local it = o.intent
			local p = read.byId(s)[it.on]
			row.on, row.role, row.sx, row.sy, row.px, row.py, row.arc = it.on, p and p.role, it.stance.x, it.stance.y, p and p.x, p and p.y, it.arc
		end
		out.options[i] = row
	end
	if better then tw.rehearse.better = better end
	env.use(side)
	cpu.last = keep
	return out
end

-- ---------- which end each kubb stands on ----------

-- Before the defender stands the turn's kubbs: its own way, each kubb in turn on its other end,
-- and every kubb by each of the plain policies. From each the other team's turn is played out
-- `tries` times, with the same mistakes, and the position it leaves is read for the defender.
-- policy: the defender's own (a name in tw.raising.policies, or a function).
function judge.raises(m, policy, seed, tries, level)
	local side, turn = m.game.defender, m.game.turn
	local keep = cpu.last
	local choose = tw.raising.choose
	local function by(pol, dec, ctx) if type(pol) == "function" then return pol(dec, ctx) end return (choose(dec, ctx, pol)) end
	-- the defender's own way first, to count the kubbs and the ends they have
	local function stand(c, o)
		local n, ends = 0, {}
		env.settle(c, function(dec, ctx)
			n = n + 1
			local i = by(o.policy or policy, dec, ctx)
			ends[n] = #dec.choices
			if o.flip == n and #dec.choices == 2 then i = 3 - i end
			if o.any then i = 1 + (o.any.next() * #dec.choices) // 1 | 0 end
			return i
		end)
		return n, ends
	end
	local n, ends = stand(copy(m), {})
	if n == 0 or n < (env.minField or 0) then cpu.last = keep; return nil end
	local list = { { name = "own" } }
	for i = 1, n do if ends[i] == 2 then list[#list + 1] = { name = "other end", flip = i } end end
	for _, p in ipairs { "apart", "par", "first" } do if p ~= policy then list[#list + 1] = { name = "all " .. p, policy = p } end end
	local r0, seeds = autothrow.rng(seed), {}
	-- for learning what makes an end a good one: every kubb on an end drawn at random
	for _ = 1, env.anyEnds or 0 do list[#list + 1] = { name = "ends at random", any = autothrow.rng(1 + math.floor(r0.next() * 2147483000)) } end
	for k = 1, tries do seeds[k] = 1 + math.floor(r0.next() * 2147483000) end
	local out = { kind = "raise", n = 1, of = n, turn = turn, pieces = {}, options = {} }
	for i, o in ipairs(list) do
		local sum, left = { 0, 0 }, { 0, 0 }
		-- the kubbs still standing after 1, 2 and 3 batons, over the first half of the tries: what a
		-- shorter look ahead would choose by
		local after = { 0, 0, 0 }
		local base = copy(m)
		stand(base, o)
		-- where the kubbs stand, as the other team sees them
		local at, s0 = {}, match.setup(copy(base))
		for _, p in ipairs(s0 and s0.pieces or {}) do
			if p.role == "field" and p.half ~= s0.side and not p.toppled then at[#at + 1] = { p.x, p.y, p.angle or 0 } end
		end
		for k = 1, tries do
			local r, c, v = autothrow.rng(seeds[k]), copy(base), nil
			local h = k <= tries // 2 and 1 or 2
			local batons, up = 0, 0
			while true do
				if match.over(c) then v = c.game.winner == side and 1 or 0; break end
				env.settle(c)
				env.use(c.game.attacker)
				local s = match.setup(c)
				if not s then v = c.game.winner == side and 1 or 0; break end
				if c.game.turn ~= turn then
					for _, p in ipairs(s.pieces) do
						if p.role == "field" and p.half == s.side and not p.toppled then left[h] = left[h] + 1 end
					end
					v = env.position.value(env.value, env.position.read(s)) or 0.5
					if s.side ~= side then v = 1 - v end
					break
				end
				if s.kind == "baton" then
					up = 0
					for _, p in ipairs(s.pieces) do
						if p.role == "field" and p.half ~= s.side and not p.toppled then up = up + 1 end
					end
					if h == 1 and batons >= 1 and batons <= 3 then after[batons] = after[batons] + up end
					batons = batons + 1
				end
				throw(c, s, r, level)
			end
			sum[h] = sum[h] + v
		end
		local na, nb = tries // 2, tries - tries // 2
		for j = 1, 3 do after[j] = after[j] / na end
		out.options[i] = { after = after, name = o.name, a = sum[1] / na, b = sum[2] / nb, la = left[1] / na, lb = left[2] / nb, at = at, line = s0 and (s0.forwardY or s0.lineY) }
	end
	cpu.last = keep
	return out
end

-- ---------- what a baton takes, from anywhere ----------

-- For learning what a baton takes (docs/notes/gym.md "The judge"): at a baton with two field
-- kubbs or more standing, `n` single throws, each of a random stance, kubb and aim across it,
-- with the level's mistakes. Returns the kubbs standing (view frame: x, y, angle) and for each
-- throw where it was thrown from, where at, the line and loft it left on, its speed, and which
-- of the kubbs fell (a number whose bits are the kubbs, the first the lowest).
function judge.aims(m, s, level, seed, n)
	if s.kind ~= "baton" or s.kingShot then return nil end
	local t, pos = autothrow.tune, read.byId(s)
	local field, bit = {}, {}
	for _, id in ipairs(s.targets) do
		local p = pos[id]
		if p and p.role == "field" then field[#field + 1] = p; bit[id] = 1 << (#field - 1) end
	end
	if #field < 2 then return nil end
	local keep = cpu.last
	local r0 = autothrow.rng(seed)
	local own = decide(s, r0, level).intent
	local kt = s.kingTune or cpu.tune.king
	local out = { aims = true, left = s.of - s.n + 1, field = {}, throws = {} }
	for i, p in ipairs(field) do out.field[i] = { p.x, p.y, p.pose and p.pose.angle or p.angle or 0 } end
	for _ = 1, n do
		local p = field[1 + math.floor(r0.next() * #field)]
		local x = (r0.next() * 2 - 1) * t.halfWidth
		local off = r0.next() < 0.3 and 0 or (r0.next() * 2 - 1) * 0.14
		local py = s.forwardY or s.lineY
		if py > p.y - t.minRange then py = p.y - t.minRange end
		if py < s.lineY then py = s.lineY end
		local dx, dy = p.x - x, p.y - py
		local l = math.sqrt(dx * dx + dy * dy)
		local tx, ty = p.x + dy / l * off, p.y - dx / l * off
		if read.kingMargin(s, x, py, tx, ty, kt) >= 0 then
			local it = {}
			for k, v in pairs(own) do it[k] = v end
			it.on, it.tx, it.ty, it.standY, it.stance = p.id, tx, ty, py, { x = x, y = py }
			it.arc = plan.arcFor("baton", l, s.law)
			cpu.decide = function() return { kind = "baton", intent = it, why = { facts = {} } } end
			local a = autothrow.choose(s, r0, 1, level)
			cpu.decide = decide
			if a.legal then
				local w = env.world(s)
				autothrow.launch(w, s, a)
				world.run(w)
				local mask = 0
				for _, id in ipairs(world.result(w).toppled) do mask = mask | (bit[id] or 0) end
				out.throws[#out.throws + 1] = { x, py, tx, ty, a.swivel, a.loftDeg, a.speed, mask }
			end
		end
	end
	cpu.last = keep
	return out
end

return judge
