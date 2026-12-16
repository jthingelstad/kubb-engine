-- Run from the engine root with Lua 5.4. The test driver also runs this
-- in a fresh Wasmoon state. An Apple Lua/musl host can pass touch.
-- CSV: resolution, layout, offset mm, first hit, down bits, peak kinetic
-- energy per kubb (mJ), first pressing contact of each pair (ms).
-- With arg[3] = "transition", use both sides at 1.8 m, one resolution,
-- and append side and first contact (including ground) after the CSV fields.
if not import then
	local loaded = {}
	function import(name)
		if loaded[name] then return end
		loaded[name] = true
		assert(loadfile(name .. ".lua"))()
	end
end
import "core/match"
import "session/api"
tw.web.session.useTune(arg[1] or "pointer")
local T, world, body = tw.web.throw, tw.world, tw.body
local layouts = {
	{ "packed", { {0,0}, {0,80}, {0,160}, {0,240}, {0,320} } },
	{ "square", { {0,0}, {0,110}, {0,220}, {0,330}, {0,440} } },
	{ "stagger", { {0,0,3}, {-10,110,-4}, {12,220,6}, {-5,330,5}, {8,440,-2} } },
	{ "triangle", { {0,0}, {-43,90}, {43,90} } },
	{ "seven", { {-135,0}, {-45,0}, {45,0}, {135,0}, {-48,95}, {48,95}, {0,190} } },
}

local transition = arg[3] == "transition"
local function measure(layout, offset, resolution, side)
	local line = transition and 4.15 - 1.8 or 3.15
	local s = T.new { surface = "grass" }
	local pieces, ids, peaks = {}, {}, {}
	for i, xy in ipairs(layout[2]) do
		local id = "k" .. i
		ids[i], peaks[i] = id, 0
		pieces[i] = { id = id, kind = "kubb", half = "B", role = "field",
			x = 1.32 + xy[1] / 1000, y = 4.15 + xy[2] / 1000, yaw = math.rad(xy[3] or 0) }
	end
	pieces[#pieces + 1] = { id = "king", kind = "king", x = 0, y = 4 }
	pieces[#pieces + 1] = { id = "own", kind = "kubb", half = "A", role = "field", x = -1.3, y = line }
	T.prepare(s, { side = side or "A", lineY = 0, forwardY = line, advY = line,
		projectile = "baton", pieces = pieces, targets = ids, batonId = "b" })
	T.setTarget(s, 1.32 + offset / 1000, 4.15, false)
	T.setStance(s, 1.32, line)
	local L, how = T.playerLaunch(s, { back = s.sol.back, releaseAngle = s.sol.release,
		flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" })
	-- Sample at world-step boundaries. Separate peaks are not additive.
	local step, tracked = world.step, {}
	world.step = function(w)
		local result = step(w)
		if not tracked[1] then
			for j = 1, w.n do
				local b = w.bodies[j]
				local i = tonumber(b.id:match("^k(%d+)$"))
				if i then tracked[i] = b end
			end
			assert(#tracked == #ids)
		end
		for i, b in ipairs(tracked) do
			peaks[i] = math.max(peaks[i], body.kinetic(b))
		end
		return result
	end
	local ok, rec, res = pcall(T.fire, s, L, how)
	world.step = step
	assert(ok, rec)
	assert(res.completion == "rest" and L.legal and not res.kingToppled)
	local bits, contacts = {}, {}
	for i, id in ipairs(ids) do
		bits[i] = res.bodies[id].toppled and "1" or "0"
		peaks[i] = math.floor(peaks[i] * 1000 + 0.5)
	end
	for _, hit in ipairs(rec.timeline.contacts) do
		contacts[#contacts + 1] = string.format("%s>%s@%.1f", hit.idA, hit.idB, hit.t * 1000)
	end
	local row = table.concat({ resolution, layout[1], offset, res.firstHit and res.firstHit.with or "-",
		table.concat(bits), table.concat(peaks, "/"), table.concat(contacts, "/") }, ",")
	if transition then return row .. "," .. side .. "," .. res.firstContact.with end
	return row
end

local t, rows = world.tune, {}
local islands, sub = t.islands, t.islandSub
assert(islands == 8 and sub == 0.5)
local ok, err = pcall(function()
	for factor = 1, transition and 1 or 2 do
		t.islands, t.islandSub = islands * factor, sub / factor
		for _, layout in ipairs(layouts) do
			for offset = -20, 20, 20 do
				rows[#rows + 1] = measure(layout, offset, factor, "A")
				if transition then rows[#rows + 1] = measure(layout, offset, factor, "B") end
			end
		end
	end
end)
t.islands, t.islandSub = islands, sub
assert(ok, err)
local csv = table.concat(rows, "\n")
if arg[2] == "return" then return csv end
print(csv)
