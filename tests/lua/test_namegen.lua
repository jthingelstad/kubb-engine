-- core/namegen and core/namewords: generated names (docs/NAMES.md).
import "core/namegen"
import "core/namewords"
local namegen, words = tw.namegen, tw.namewords

local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "tests/lua"

local function readBlocklist()
	local f = assert(io.open(here .. "/../names/blocklist.txt"))
	local rules = { word = {}, phrase = {}, run = {} }
	for line in f:lines() do
		local kind, text = line:match("^(%a+) (.+)$")
		if kind and not line:match("^#") then
			assert(rules[kind], "blocklist: unknown rule " .. kind)
			rules[kind][#rules[kind] + 1] = text
		end
	end
	f:close()
	return rules
end

test("namewords: every word is one capitalised word of letters, once per list", function()
	for _, list in ipairs { "adjectives", "woods", "teams" } do
		local seen = {}
		for _, w in ipairs(words[list]) do
			expect.truthy(w:match("^%u%l+$"), list .. ": " .. w)
			expect.eq(seen[w], nil, list .. ": twice: " .. w)
			seen[w] = true
		end
	end
end)

test("namewords: every never-pair is a name the lists could otherwise make", function()
	for _, s in ipairs(words.never) do
		local a, b = s:match("^(%u%l+) (%u%l+)$")
		expect.truthy(a, "never: two words: " .. s)
		local inList = function(list, w)
			for _, x in ipairs(words[list]) do if x == w then return true end end
		end
		local made = (inList("adjectives", a) or inList("woods", a))
			and (inList("woods", b) or inList("teams", b))
		expect.truthy(made, "never: not a name the lists make: " .. s)
	end
end)

test("namewords: no word is in two lists, so a name parses one way", function()
	local where = {}
	for _, list in ipairs { "adjectives", "woods", "teams" } do
		for _, w in ipairs(words[list]) do
			expect.eq(where[w], nil, w .. " is in " .. tostring(where[w]) .. " and " .. list)
			where[w] = list
		end
	end
	expect.eq(where.The, nil, "The is the team prefix")
end)

test("namegen: every name parses back to itself, within the length", function()
	for _, kind in ipairs(namegen.KINDS) do
		local all = namegen.all(kind)
		expect.truthy(#all > 1000, kind .. ": enough names for a lobby")
		for _, s in ipairs(all) do
			local parts = namegen.parse(kind, s)
			expect.truthy(parts, kind .. ": parses: " .. s)
			expect.eq(namegen.make(kind, parts), s)
			expect.truthy(#s <= namegen.max[kind], s)
		end
	end
end)

test("namegen: no name holds anything on the blocklist", function()
	local rules, hits = readBlocklist(), {}
	for _, kind in ipairs(namegen.KINDS) do
		for _, s in ipairs(namegen.all(kind)) do
			local low = s:lower()
			local spaced = " " .. low .. " "
			local run = low:gsub(" ", "")
			for _, w in ipairs(rules.word) do
				if spaced:find(" " .. w .. " ", 1, true) then hits[#hits + 1] = s .. " (word " .. w .. ")" end
			end
			for _, p in ipairs(rules.phrase) do
				if spaced:find(" " .. p .. " ", 1, true) then hits[#hits + 1] = s .. " (phrase " .. p .. ")" end
			end
			for _, r in ipairs(rules.run) do
				if run:find(r, 1, true) then hits[#hits + 1] = s .. " (run " .. r .. ")" end
			end
		end
	end
	expect.eq(#hits, 0, table.concat(hits, ", ", 1, math.min(#hits, 30)))
end)

test("namegen: text that is not a name is refused", function()
	expect.truthy(namegen.valid("player", "Mighty Maple"))
	expect.truthy(namegen.valid("team", "The Lumberjacks"))
	expect.truthy(namegen.valid("team", "Birch Batons"))
	expect.truthy(namegen.valid("team", "Wobbly Towers"))
	expect.eq(namegen.valid("player", "mighty maple"), false, "capitals are the words'")
	expect.eq(namegen.valid("player", "Mighty  Maple"), false, "one space")
	expect.eq(namegen.valid("player", " Mighty Maple"), false)
	expect.eq(namegen.valid("player", "Mighty Batons"), false, "a team noun is not a wood")
	expect.eq(namegen.valid("team", "Mighty Maple"), false, "a wood is not a team noun")
	expect.eq(namegen.valid("player", "Kim"), false, "typed names are not generated")
	expect.eq(namegen.valid("team", "The"), false)
	expect.eq(namegen.valid("player", "Magnificent Mahogany"), false, "too long")
	expect.eq(select(2, namegen.make("player", { shape = "adj", "Magnificent", "Mahogany" })), "long")
	expect.eq(namegen.valid("player", nil), false)
	expect.eq(namegen.valid("player", "Salty Walnut"), false, "a pair in namewords.never")
	expect.eq(select(2, namegen.make("player", { shape = "adj", "Salty", "Walnut" })), "never")
	expect.truthy(namegen.valid("player", "Salty Maple"), "each word alone is fine")
	expect.eq(select(2, namegen.make("team", { shape = "wood", "Pine", "Pinecones" })), "repeat")
	expect.eq(namegen.valid("team", "Pine Pinecones"), false)
	expect.truthy(namegen.valid("team", "Pine Batons"))
	expect.eq(namegen.valid("coach", "Mighty Maple"), false)
end)

-- A fixed draw: the same numbers every run, like a client's seeded generator.
local function draws(seed)
	local x = seed
	return function(n)
		x = (x * 1103515245 + 12345) % 2147483648
		return x % n + 1
	end
end

test("namegen: roll is the client's draw, the same draw the same name", function()
	for _, kind in ipairs(namegen.KINDS) do
		local a, b = draws(7), draws(7)
		for _ = 1, 200 do
			local s, parts = namegen.roll(kind, a)
			expect.eq(namegen.roll(kind, b), s)
			expect.truthy(namegen.valid(kind, s), s)
			expect.eq(namegen.make(kind, parts), s)
		end
	end
end)

test("namegen: player names alliterate more often than chance", function()
	local rand, same = draws(3), 0
	for _ = 1, 1000 do
		local s = namegen.roll("player", rand)
		local a, w = s:match("^(%a)%a* (%a)")
		if a == w then same = same + 1 end
	end
	expect.truthy(same > 400, "alliterative: " .. same .. " of 1000")
end)

test("namegen: roll keeps a locked slot, step scrolls one", function()
	local rand = draws(11)
	for _ = 1, 50 do
		local s, parts = namegen.roll("team", rand, { shape = "adj", nil, "Lumberjacks" })
		expect.eq(parts.shape, "adj")
		expect.eq(parts[2], "Lumberjacks")
		expect.truthy(s:match(" Lumberjacks$"), s)
	end
	local s, parts = namegen.step("player", { shape = "adj", "Mighty", "Maple" }, 2, 1)
	expect.truthy(namegen.valid("player", s))
	expect.eq(parts[1], "Mighty")
	expect.truthy(parts[2] ~= "Maple")
	local back = namegen.step("player", parts, 2, -1)
	expect.eq(back, "Mighty Maple")
	-- A long adjective skips the woods that would not fit.
	local long = namegen.step("player", { shape = "adj", "Magnificent", "Oak" }, 2, 1)
	expect.truthy(long and #long <= namegen.max.player, tostring(long))
end)

-- A host's extra words (namegen.extend, docs/NAMES.md "Words from the host"): checks take
-- them, generation never draws them, and nothing the bundled lists make is taken away.
test("namegen.extend: checks take the added words, rolls and steps never draw them", function()
	expect.eq(namegen.valid("player", "Plinky Zelkova"), false, "not a word before")
	local before = namegen.all("player")
	local ok, counts = namegen.extend({ adjectives = { "Plinky" }, woods = { "Zelkova" }, teams = { "Pinwheels" } },
		{ "Plinky Pinwheels", "Mighty Maple", "Merry Zelkova" })
	expect.truthy(ok, tostring(counts))
	expect.eq(counts.adjectives, 1)
	expect.eq(counts.never, 2, "a never name with no added word is dropped")
	expect.truthy(namegen.valid("player", "Plinky Zelkova"))
	expect.truthy(namegen.valid("player", "Mighty Zelkova"))
	expect.truthy(namegen.valid("player", "Plinky Maple"))
	expect.truthy(namegen.valid("team", "Zelkova Batons"))
	expect.truthy(namegen.valid("team", "The Pinwheels"))
	expect.eq(namegen.valid("team", "Plinky Pinwheels"), false, "an added never name")
	expect.eq(namegen.valid("player", "Merry Zelkova"), false, "an added never name")
	expect.truthy(namegen.valid("player", "Mighty Maple"), "a bundled name stays")
	expect.eq(namegen.make("player", { shape = "adj", "Plinky", "Zelkova" }), "Plinky Zelkova")
	expect.eq(namegen.valid("player", "Zelkova Plinky"), false, "still in its own slot")
	-- generation is the bundled lists' alone
	expect.eq(table.concat(namegen.all("player"), "\n"), table.concat(before, "\n"))
	local rand = draws(5)
	for _ = 1, 500 do
		local s = namegen.roll("player", rand)
		expect.eq(s:find("Zelkova") or s:find("Plinky"), nil, s)
		local t = namegen.roll("team", rand)
		expect.eq(t:find("Pinwheels") or t:find("Zelkova") or t:find("Plinky"), nil, t)
	end
	local s = namegen.step("player", { shape = "adj", "Mighty", "Maple" }, 2, 1)
	expect.eq(s:find("Zelkova"), nil)
	-- a locked word that is only served is drawn again (Codex, PR 141)
	for _ = 1, 50 do
		local k, kp = namegen.roll("player", rand, { shape = "adj", "Mighty", "Zelkova" })
		expect.eq(kp[1], "Mighty", k)
		expect.truthy(kp[2] ~= "Zelkova", k)
	end
	-- back to the bundled lists
	expect.truthy(namegen.extend(nil))
	expect.eq(namegen.valid("player", "Plinky Zelkova"), false)
	expect.truthy(namegen.valid("player", "Mighty Maple"))
end)

test("namegen.extend: bad words change nothing", function()
	expect.truthy(namegen.extend({ woods = { "Zelkova" } }))
	local bad = {
		{ { woods = { "Maple" } } },               -- a bundled word
		{ { woods = { "Oak" }, teams = {} } },      -- a bundled word
		{ { adjectives = { "Mighty" } } },
		{ { woods = { "zelkova" } } },              -- capitals
		{ { woods = { "Zel kova" } } },             -- one word
		{ { woods = { "Zelkova1" } } },             -- letters only
		{ { woods = { "Zelkovä" } } },              -- ASCII letters
		{ { woods = { "Abcdefghijklmnopq" } } },    -- longer than any name
		{ { woods = { "Gumtree" }, teams = { "Gumtree" } } }, -- one list only
		{ { woods = { "Gumtree", "Gumtree" } } },
		{ { trees = { "Gumtree" } } },               -- no such list
		{ { woods = { x = "Gumtree" } } },           -- not a list
		{ { woods = { 5 } } },
		{ "Gumtree" },
		{ { woods = { "Gumtree" } }, { "gingko trap" } },
		{ { woods = { "Gumtree" } }, { "Gumtree  Batons" } },
		{ { woods = { "Gumtree" } }, { "Gumtree" } },
	}
	for i, case in ipairs(bad) do
		local ok = namegen.extend(case[1], case[2])
		expect.eq(ok, nil, "case " .. i)
		expect.truthy(namegen.valid("player", "Mighty Zelkova"), "case " .. i .. " kept the words before")
	end
	local many = {}
	for i = 1, namegen.EXTEND_MAX.words + 1 do
		many[i] = "W" .. string.rep("a", (i - 1) // 26 % 14) .. string.char(97 + (i - 1) % 26) .. string.char(97 + (i - 1) // 26 % 26)
	end
	expect.eq(namegen.extend({ woods = many }), nil, "too many words")
	namegen.extend(nil)
end)

-- 2.1: themes, the reels' spin and pitch names (docs/NAMES.md "Themes", "Reels", "Pitch names").
import "core/pitchnames"
local pitchnames = tw.pitchnames

test("namewords.themes: words follow the lists' rules, each in one list, and roll never draws a new one", function()
	local where = {}
	for _, list in ipairs { "adjectives", "woods", "teams" } do
		for _, w in ipairs(namegen.words(list)) do
			expect.truthy(w:match("^%u%l+$"), list .. ": " .. w)
			expect.eq(where[w], nil, w .. " is in " .. tostring(where[w]) .. " and " .. list)
			where[w] = list
		end
	end
	local ids, added = {}, 0
	for _, t in ipairs(namegen.themes()) do
		expect.truthy(t.id:match("^%l+$") and type(t.name) == "string", tostring(t.id))
		expect.eq(ids[t.id], nil, "a theme twice: " .. t.id)
		ids[t.id] = true
		for k in pairs(t) do
			expect.truthy(k == "id" or k == "name" or k == "adjectives" or k == "woods" or k == "teams", t.id .. ": " .. k)
		end
		for _, list in ipairs { "adjectives", "woods", "teams" } do
			local seen = {}
			for _, w in ipairs(t[list] or {}) do
				expect.eq(seen[w], nil, t.id .. ": twice: " .. w)
				seen[w] = true
				expect.eq(where[w], list, t.id .. ": " .. w .. " is a word of " .. list)
				if not namegen.isClassic(list, w) then added = added + 1 end
			end
		end
	end
	for _, id in ipairs { "wood", "weather", "animals", "pitch", "kings" } do expect.truthy(ids[id], id) end
	expect.eq(added, 45, "the 2.1 words")
	expect.eq(words.version, 2)
	-- a seeded match's names (a computer player's, the neighbours') come from namegen.roll:
	-- the classic words alone, so the themes move no golden hash
	local rand = draws(11)
	for _ = 1, 2000 do
		for _, kind in ipairs(namegen.KINDS) do
			local _, parts = namegen.roll(kind, rand)
			for i, list in ipairs(namegen.shapes(kind)[1].slots) do
				if parts.shape == "adj" then expect.truthy(namegen.isClassic(list, parts[i]), parts[i]) end
			end
		end
	end
end)

test("namegen.spin: held slots stay, open slots change, every result a name", function()
	local rand = draws(21)
	local themedSeen = false
	for _ = 1, 400 do
		for _, kind in ipairs(namegen.KINDS) do
			local s, p = namegen.spin(kind, rand, nil, nil, { surprise = true })
			expect.truthy(s and namegen.valid(kind, s) and #s <= namegen.max[kind], tostring(s))
			local n = #namegen.shapes(kind)[1].slots
			for i = 1, #p do
				local list = nil
				for _, sh in ipairs(namegen.shapes(kind)) do if sh.id == p.shape then list = sh.slots[i] end end
				if not namegen.isClassic(list, p[i]) then themedSeen = true end
			end
			-- spin all: the shape stays, every word changes
			local s2, p2 = namegen.spin(kind, rand, p, {})
			expect.truthy(s2 and namegen.valid(kind, s2), tostring(s2))
			expect.eq(p2.shape, p.shape)
			for i = 1, #p do expect.truthy(p2[i] ~= p[i], s .. " -> " .. s2) end
			-- spin one: the others held
			if #p == 2 then
				local s3, p3 = namegen.spin(kind, rand, p, { 1 })
				expect.truthy(s3 and namegen.valid(kind, s3), tostring(s3))
				expect.eq(p3[1], p[1], s .. " -> " .. s3)
				expect.truthy(p3[2] ~= p[2], s .. " -> " .. s3)
			end
			expect.truthy(n >= 1)
		end
	end
	expect.truthy(themedSeen, "a spin draws the themes' words")
	-- a theme: the open slot draws its words where it has them
	for _ = 1, 50 do
		local _, p = namegen.spin("player", rand, { shape = "adj", "Mighty", "Maple" }, { 2 }, { theme = "weather" })
		expect.eq(p[2], "Maple")
		expect.eq(namegen.themesOf("adjectives", p[1])[1], "weather", p[1])
	end
	-- a held word that is not a word is drawn again
	local s, p = namegen.spin("player", rand, { shape = "adj", "Mighty", "Zzz" }, { 1, 2 })
	expect.truthy(s and p[1] == "Mighty" and p[2] ~= "Zzz", tostring(s))
	-- the same draw, the same spin
	expect.eq(namegen.spin("team", draws(3), nil, nil, { surprise = true }),
		namegen.spin("team", draws(3), nil, nil, { surprise = true }))
end)

test("pitchnames: every scene has its lists, every name parses and fits, none is on the blocklist", function()
	local rules = readBlocklist()
	expect.eq(#pitchnames.SCENES, #tw.scenes.list, "every scene")
	local seenAll = {}
	for _, scene in ipairs(pitchnames.SCENES) do
		for _, slot in ipairs { "first", "second" } do
			local seen = {}
			for _, w in ipairs(pitchnames.lists[scene][slot]) do
				expect.truthy(w:match("^%u%l+$"), scene .. ": " .. w)
				expect.eq(seen[w], nil, scene .. ": twice: " .. w)
				seen[w] = true
			end
		end
		local all = pitchnames.all(scene)
		expect.truthy(#all >= 50, scene .. ": enough names, " .. #all)
		for _, s in ipairs(all) do
			expect.truthy(#s <= pitchnames.max, s)
			expect.truthy(pitchnames.valid(s), s)
			seenAll[#seenAll + 1] = s
		end
	end
	for _, level in ipairs(pitchnames.HOUSE_LEVELS) do
		local h = pitchnames.house[level]
		expect.eq(pitchnames.parse(h).house, level)
		expect.truthy(#h <= pitchnames.max, h)
		seenAll[#seenAll + 1] = h
	end
	local hits = {}
	for _, s in ipairs(seenAll) do
		local low = s:lower()
		local spaced, run = " " .. low .. " ", low:gsub(" ", "")
		for _, w in ipairs(rules.word) do if spaced:find(" " .. w .. " ", 1, true) then hits[#hits + 1] = s end end
		for _, p in ipairs(rules.phrase) do if spaced:find(" " .. p .. " ", 1, true) then hits[#hits + 1] = s end end
		for _, r in ipairs(rules.run) do if run:find(r, 1, true) then hits[#hits + 1] = s .. " (" .. r .. ")" end end
	end
	expect.eq(#hits, 0, table.concat(hits, ", "))
	expect.eq(pitchnames.parse("Driftwood Cove").scene, "beach")
	expect.eq(pitchnames.parse("Frostbite Flats").scene, "snow")
	expect.eq(pitchnames.parse("Crater Nine").scene, "mars")
	expect.eq(pitchnames.valid("Driftwood Flats"), false, "two scenes' words")
	expect.eq(pitchnames.valid("driftwood cove"), false)
	expect.eq(pitchnames.valid("Driftwood  Cove"), false)
	expect.eq(pitchnames.valid("Kim's Yard"), false)
	expect.eq(select(2, pitchnames.make("night", { first = "Campfire", second = "Camp" })), "repeat")
end)

test("pitchnames.roll: the same draw the same name, held words kept, an open word changed", function()
	for _, scene in ipairs(pitchnames.SCENES) do
		local s, p = pitchnames.roll(scene, draws(7))
		expect.eq(pitchnames.roll(scene, draws(7)), s)
		expect.eq(pitchnames.parse(s).scene and p.scene, scene)
		local rand = draws(9)
		for _ = 1, 30 do
			local s2, p2 = pitchnames.roll(scene, rand, { first = p.first, was = p })
			expect.eq(p2.first, p.first)
			expect.truthy(p2.second ~= p.second, s .. " -> " .. s2)
		end
	end
end)
