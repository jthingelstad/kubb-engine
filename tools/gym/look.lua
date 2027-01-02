-- The Kubb Gym's trial of raising by looking a baton or two ahead (docs/notes/gym.md; a spec's
-- look=N). Before a team stands the turn's kubbs it stands them its own way, and then with each
-- kubb in turn on its other end, and plays the other team's first `batons` batons from each N
-- times, with its own level's mistakes. It keeps the way that leaves the most kubbs standing.
-- It knows nothing of the throws to come: its tries have a stream of their own.
local match, world, autothrow = tw.match, tw.world, tw.autothrow
local look = { batons = tonumber(os.getenv("LOOK_BATONS") or 2), rounds = tonumber(os.getenv("LOOK_ROUNDS") or 1), throws = 0, raises = 0, changed = 0 }

local function copy(m)
	local seen = {}
	if m.ground then seen[m.ground] = m.ground end -- the pitch is shared: a throw does not change it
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

-- env: { world = newWorld(s), settle = settle(m, policy), use = use(side) }
-- own: the team's own policy, a name or a function. Returns the policy to stand them with.
function look.policy(m, own, level, tries, env)
	local side, turn = m.game.defender, m.game.turn
	local keep = tw.cpu.last
	local function with(flips)
		local n, ends = 0, {}
		return function(dec, ctx)
			n = n + 1
			ends[n] = #dec.choices
			local i = type(own) == "function" and own(dec, ctx) or (tw.raising.choose(dec, ctx, own))
			if flips[n] and #dec.choices == 2 then i = 3 - i end
			return i
		end, ends
	end
	local function stand(flips)
		local c = copy(m)
		local p, ends = with(flips)
		env.settle(c, p)
		return c, ends
	end
	local base, ends = stand({})
	if #ends == 0 then return own end
	look.raises = look.raises + 1
	local sum = m.game.turn * 7919
	for _, k in pairs(m.game.kubbs) do if k.pose then sum = sum + math.floor((k.pose.x * 1000 + 5000) * 31 + k.pose.y * 100000) end end
	local r0, seeds = autothrow.rng(sum % 2147483000 + 1), {}
	for k = 1, tries do seeds[k] = 1 + math.floor(r0.next() * 2147483000) end
	local function up(c)
		local total = 0
		for k = 1, tries do
			local t, r, left = copy(c), autothrow.rng(seeds[k]), 0
			for b = 0, look.batons do
				left = 0
				if match.over(t) then break end
				env.use(t.game.attacker)
				local s = match.setup(t)
				if not s or t.game.turn ~= turn or s.kind ~= "baton" then break end
				for _, p in ipairs(s.pieces) do
					if p.role == "field" and p.half ~= s.side and not p.toppled then left = left + 1 end
				end
				if left == 0 or b == look.batons then break end
				local a = autothrow.choose(s, r, 1, level)
				local w = env.world(s)
				autothrow.launch(w, s, a)
				world.run(w)
				look.throws = look.throws + 1
				match.resolve(t, world.result(w), not a.legal)
			end
			total = total + left
		end
		return total / tries
	end
	local flips, best = {}, up(base)
	for _ = 1, look.rounds do
		local at
		for i = 1, #ends do
			if ends[i] == 2 then
				local f = {}
				for k, v in pairs(flips) do f[k] = v end
				f[i] = not f[i]
				local v = up((stand(f)))
				if v > best + 1e-9 then best, at = v, f end
			end
		end
		if not at then break end
		flips = at
	end
	if next(flips) then look.changed = look.changed + 1 end
	tw.cpu.last = keep
	env.use(side)
	return (with(flips))
end

return look
