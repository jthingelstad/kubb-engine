-- A pitch's name through the pitch's door (2.1; docs/PITCH.md "Pitch names", docs/NAMES.md
-- "Pitch names"): pitch.name, pitch.checkName and pitch.houseNames.
import "session/api"
import "session/json"
import "core/pitchnames"
local json, pitchnames = tw.web.json, tw.pitchnames
local NULL = json.null

local function pitch(name, args)
	local out = json.decode(kubbCall("pitch." .. name, json.encode(args)), true)
	if out.error then error("pitch." .. name .. ": " .. out.error, 2) end
	local v = out.value
	if rawequal(v, NULL) then return nil end
	return v
end

test("pitch.name: a scene's name from a seed, the same on every client, spun with a word held", function()
	for _, s in ipairs(tw.scenes.list) do
		for seed = 1, 40 do
			local n = pitch("name", { scene = s.id, seed = seed })
			expect.eq(n.scene, s.id)
			expect.eq(pitch("name", { scene = s.id, seed = seed }).name, n.name)
			expect.eq(pitch("checkName", { name = n.name }).ok, true, n.name)
			local held = pitch("name", { scene = s.id, seed = seed + 1000, parts = n.parts, lock = { 1 } })
			expect.eq(held.parts.second, n.parts.second)
			expect.truthy(held.parts.first ~= n.parts.first, n.name .. " -> " .. held.name)
			local all = pitch("name", { scene = s.id, seed = seed + 2000, parts = n.parts })
			expect.truthy(all.parts.first ~= n.parts.first and all.parts.second ~= n.parts.second, all.name)
		end
	end
	expect.eq(pitch("name", { scene = "moon", seed = 1 }), nil)
	expect.eq(pitch("name", { scene = "beach", seed = 1.5 }), nil)
end)

test("pitch.checkName: any scene's name (a pitch keeps its name), a house pitch's, a typed one", function()
	local c = pitch("checkName", { name = "Driftwood Cove" })
	expect.eq(c.ok, true)
	expect.eq(c.scene, "beach")
	expect.truthy(rawequal(c.house, NULL))
	local h = pitch("houseNames", {})
	for _, level in ipairs { "beginner", "club", "pro" } do
		local hc = pitch("checkName", { name = h[level] })
		expect.eq(hc.ok, true, h[level])
		expect.eq(hc.house, level)
	end
	-- (3.0.1) a name in the shape a maker may type is ok, marked typed; a never pair, a
	-- house pitch's name in other letters and what is no name are not
	for _, typed in ipairs { "Kim's Yard", "driftwood cove", "Driftwood Flats" } do
		local t = pitch("checkName", { name = typed })
		expect.eq(t.ok, true, typed)
		expect.eq(t.typed, true, typed)
		expect.truthy(rawequal(t.scene, NULL), typed)
	end
	expect.eq(pitch("checkName", { name = "Driftwood Cove" }).typed, false, "a made name is not typed")
	for _, bad in ipairs { "Chalk Lane", "chalk lane", "clubhouse green", "", 5, "Kim's Yard!" } do
		expect.eq(pitch("checkName", { name = bad }).ok, false, tostring(bad))
	end
	-- each never pair is one the lists could otherwise make
	for _, s in ipairs(pitchnames.never) do
		local a, b = s:match("^(%u%l+) (%u%l+)$")
		local made = false
		for _, scene in ipairs(pitchnames.SCENES) do
			local l = pitchnames.lists[scene]
			local inA, inB = false, false
			for _, w in ipairs(l.first) do inA = inA or w == a end
			for _, w in ipairs(l.second) do inB = inB or w == b end
			made = made or (inA and inB)
		end
		expect.truthy(made, "never: " .. s)
	end
end)
