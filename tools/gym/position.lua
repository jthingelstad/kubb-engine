-- What a position is, for the Kubb Gym's position values (docs/notes/gym.md "Position
-- values"): a match setup (core/match) read into a few counts, seen by the team about to
-- throw. A measuring tool: it reads the setup and changes nothing.
--
--   local position = dofile("tools/gym/position.lua")
--   local p = position.read(s)
--   p.kind   "toss" | "baton" | "king"
--   p.left   throws of this kind left, this one counted (kubbs in hand, or batons)
--   p.field  field kubbs standing in the other team's half (to clear first)
--   p.need   the batons those take at best: the chains they stand in (link 0.20 m)
--   p.far    of those, the ones more than 6 m from where the batons are thrown
--   p.mine   field kubbs standing in the thrower's own half: what the other team left, and
--            must still clear (p.fwd says how near the closest to the middle stands)
--   p.lie    a toss: the kubbs already lying in the other team's half, and p.heap the
--            chains they lie in (link 0.25 m): one heap is a tight group
--   p.base   the other team's base kubbs standing
--   p.own    the thrower's own base kubbs standing
--   p.fwd    how far forward the batons may be thrown from, whole metres (0: the baseline);
--            at a toss, will be
--   position.keys(p)   its keys, the fullest first and each later one coarser: what
--                      tools/gym/value.mjs counts by, and position.value looks up
--   position.value(tbl, p) -> the chance the team about to throw wins, or nil
local position = {}
local floor, min = math.floor, math.min
local LINK, HEAP, FAR = 0.20 * 0.20, 0.25 * 0.25, 6

-- How many chains the points make, two joined when within sqrt(link) of each other.
local function chains(xs, ys, link)
	local root, n = {}, #xs
	for i = 1, n do root[i] = i end
	local function find(i) while root[i] ~= i do i = root[i] end return i end
	for i = 1, #xs do
		for j = i + 1, #xs do
			if (xs[i] - xs[j]) ^ 2 + (ys[i] - ys[j]) ^ 2 <= link then
				local a, b = find(i), find(j)
				if a ~= b then root[a] = b; n = n - 1 end
			end
		end
	end
	return n
end

function position.read(s)
	local p = { kind = s.kind == "toss" and "toss" or (s.kingShot and "king" or "baton"),
		left = (s.of or 1) - (s.n or 1) + 1, field = 0, need = 0, base = 0, own = 0, fwd = 0 }
	p.lie, p.heap, p.far, p.mine = 0, 0, 0, 0
	local from = math.max(s.lineY or 0, s.forwardY or s.lineY or 0)
	local xs, ys, lx, ly = {}, {}, {}, {}
	for _, k in ipairs(s.pieces) do
		if k.kind == "kubb" and k.toppled then
			if k.role == "field" and k.half ~= s.side and p.kind == "toss" and k.id ~= s.kubb then
				p.lie = p.lie + 1
				lx[p.lie], ly[p.lie] = k.x, k.y
			end
		elseif k.kind == "kubb" then
			if k.role == "base" then
				if k.half == s.side then p.own = p.own + 1 else p.base = p.base + 1 end
			elseif k.role == "field" and k.half ~= s.side then
				p.field = p.field + 1
				xs[p.field], ys[p.field] = k.x, k.y
				if k.y - from > FAR then p.far = p.far + 1 end
			elseif k.role == "field" then
				p.mine = min(6, p.mine + 1)
			end
		end
	end
	p.need, p.heap = chains(xs, ys, LINK), chains(lx, ly, HEAP)
	-- forwardY is measured from the baseline once an advantage line is up
	local f = (s.forwardY or 0) - (s.lineY or 0)
	-- a toss's setup has no forwardY: the line the batons will be thrown from is advY
	if p.kind == "toss" and s.advY then f = s.advY - (s.lineY or 0) end
	if f > 0 then p.fwd = min(4, floor(f) + 1) end
	return p
end

function position.keys(p)
	if p.kind == "toss" then
		local a = "t" .. p.left
		local b = a .. "|" .. p.base .. "|" .. p.own
		local f = b .. "|" .. p.fwd
		local m = f .. "|m" .. p.mine
		local n = m .. "|" .. p.field + p.lie
		return { n .. "|" .. p.heap, n, m, f, b, "t|" .. p.base .. "|" .. p.own, "t" }
	elseif p.kind == "king" then
		return { "k" .. p.left .. "|" .. p.own, "k" .. p.left, "k" }
	end
	local a = "b" .. p.left .. "|" .. p.field
	local b = "|" .. p.base .. "|" .. p.own
	local n = a .. "|" .. p.need .. "|f" .. p.far .. b
	return { n .. "|" .. p.fwd .. "|m" .. p.mine, n .. "|" .. p.fwd, n, a .. b, a .. "|" .. p.base, a, "b" }
end

-- tbl: key -> { games, wins }. Each key's share leans on the coarser one under it, by
-- `position.lean` games' worth, so a position seen twice is not taken at its word.
position.lean = 25
function position.value(tbl, p)
	local ks = position.keys(p)
	local v
	for i = #ks, 1, -1 do
		local e = tbl[ks[i]]
		if e then v = v and (e[2] + v * position.lean) / (e[1] + position.lean) or e[2] / e[1] end
	end
	return v
end

return position
