-- Generated names through the session's door (docs/SESSION.md "Names", docs/NAMES.md
-- section 8 step 1): kubbCall("names.<name>"). tests/node/names.test.mjs runs the same
-- calls under wasmoon and checks the same fingerprint, so a seed gives one name on both.
import "session/api"
import "session/json"
import "core/namegen"
import "core/namewords"
local json, namegen, words = tw.web.json, tw.namegen, tw.namewords

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end
local function refused(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	return type(out) == "table" and out.error
end

local function fnv(text)
	local h = 0x811c9dc5
	for i = 1, #text do h = ((h ~ text:byte(i)) * 0x01000193) & 0xffffffff end
	return string.format("%08x", h)
end

-- The names seeds 1 to 300 roll, one a line, hashed: the same in tests/node/names.test.mjs.
-- (Player names repeat more than team names: the alliteration narrows the draw, as
-- namegen.roll with any generator does.)
local FINGERPRINT = { player = "07a20e20", team = "6a91fa87" }

test("names.roll: the same seed gives the same name, a valid one, with its parts", function()
	for _, kind in ipairs(namegen.KINDS) do
		local seen, lines = {}, {}
		for seed = 1, 300 do
			local r = call("names.roll", { kind = kind, seed = seed })
			expect.eq(call("names.roll", { kind = kind, seed = seed }).text, r.text, "same seed")
			expect.truthy(namegen.valid(kind, r.text), kind .. ": " .. r.text)
			expect.eq(call("names.make", { kind = kind, parts = r.parts }).text, r.text, "parts make the text")
			seen[r.text] = true
			lines[#lines + 1] = r.text
		end
		local n = 0
		for _ in pairs(seen) do n = n + 1 end
		expect.truthy(n > 200, kind .. ": seeds give different names (" .. n .. " of 300)")
		expect.eq(fnv(table.concat(lines, "\n")), FINGERPRINT[kind], kind .. " fingerprint")
	end
	expect.eq(call("names.roll", { kind = "player", seed = 42 }).text, "Midsummer Myrtle")
	expect.eq(call("names.roll", { kind = "team", seed = 42 }).text, "Lively Carvers")
	-- a seed is any whole number a client's generator gives, negative or large too
	expect.truthy(call("names.roll", { kind = "team", seed = -5 }).text)
	expect.truthy(call("names.roll", { kind = "team", seed = 2 ^ 40 }).text)
end)

test("names.roll: locked slots are kept, the open ones drawn", function()
	for seed = 1, 100 do
		local r = call("names.roll", { kind = "team", seed = seed, keep = { shape = "adj", words = { json.null, "Lumberjacks" } } })
		expect.eq(r.parts.shape, "adj")
		expect.eq(r.parts.words[2], "Lumberjacks")
		expect.truthy(namegen.valid("team", r.text), r.text)
		local p = call("names.roll", { kind = "player", seed = seed, keep = { shape = "adj", words = { "Lucky" } } })
		expect.eq(p.parts.words[1], "Lucky", "the first slot locked")
		local w = call("names.roll", { kind = "team", seed = seed, keep = { shape = "wood" } })
		expect.eq(w.parts.shape, "wood", "a shape alone keeps the shape")
	end
	-- both slots locked: the name itself
	expect.eq(call("names.roll", { kind = "player", seed = 9, keep = { shape = "adj", words = { "Mighty", "Maple" } } }).text,
		"Mighty Maple")
	-- a kept word not in its list (a word taken out, or a typo) is drawn again
	local r = call("names.roll", { kind = "player", seed = 3, keep = { shape = "adj", words = { "Sassy", "Maple" } } })
	expect.eq(r.parts.words[2], "Maple")
	expect.truthy(r.parts.words[1] ~= "Sassy" and namegen.valid("player", r.text), r.text)
	-- kept words that make no name: text and parts null, not an error
	local none = call("names.roll", { kind = "player", seed = 3, keep = { shape = "adj", words = { "Salty", "Walnut" } } })
	expect.eq(none.text, nil)
	expect.eq(none.parts, nil)
	expect.truthy(refused("names.roll", { kind = "team", seed = 1, keep = { shape = "nope" } }), "an unknown shape")
end)

test("names.step: round a slot through exactly the words names.choices gives, both ways", function()
	local start = { shape = "adj", words = { "Mighty", "Maple" } }
	for slot = 0, 1 do
		local choices = call("names.choices", { kind = "player", parts = start, slot = slot }).words
		local p, visited = start, {}
		for _ = 1, #choices do
			local r = call("names.step", { kind = "player", parts = p, slot = slot })
			expect.truthy(r.moved)
			expect.truthy(namegen.valid("player", r.text), r.text)
			visited[#visited + 1] = r.parts.words[slot + 1]
			-- the other slot never moves
			expect.eq(r.parts.words[2 - slot], start.words[2 - slot])
			p = r.parts
		end
		expect.eq(p.words[slot + 1], start.words[slot + 1], "back where it started after a full turn")
		local at
		for i, w in ipairs(choices) do if w == start.words[slot + 1] then at = i end end
		for k = 1, #choices do
			expect.eq(visited[k], choices[(at - 1 + k) % #choices + 1], "step's order is the list's")
		end
		local fwd = call("names.step", { kind = "player", parts = start, slot = slot })
		local back = call("names.step", { kind = "player", parts = fwd.parts, slot = slot, dir = -1 })
		expect.eq(back.text, "Mighty Maple", "dir -1 undoes dir 1")
	end
	-- only one word fits: moved false, the name as it was
	local only = { shape = "adj", words = { "Magnificent", "Owls" } }
	expect.eq(#call("names.choices", { kind = "team", parts = only, slot = 1 }).words, 1)
	local r = call("names.step", { kind = "team", parts = only, slot = 1 })
	expect.eq(r.moved, false)
	expect.eq(r.text, "Magnificent Owls")
	-- the slots of "The <noun>": one
	expect.truthy(call("names.step", { kind = "team", parts = { shape = "the", words = { "Owls" } }, slot = 0 }).moved)
	expect.truthy(refused("names.step", { kind = "team", parts = { shape = "the", words = { "Owls" } }, slot = 1 }), "slot out of range")
	expect.truthy(refused("names.step", { kind = "player", parts = { shape = "adj", words = { "Mighty" } }, slot = 0 }), "a word missing")
	expect.truthy(refused("names.step", { kind = "player", parts = start, slot = 0, dir = 2 }), "dir")
end)

test("names.choices: every word that fits the slot, each making a valid name", function()
	local c = call("names.choices", { kind = "player", parts = { shape = "adj", words = { "Magnificent", "Maple" } }, slot = 1 }).words
	expect.eq(table.concat(c, ","), "Ash,Elm,Fir,Oak,Pear,Pine,Plum,Teak")
	local s = call("names.choices", { kind = "player", parts = { shape = "adj", words = { "Salty", "Maple" } }, slot = 1 }).words
	for _, w in ipairs(s) do
		expect.truthy(w ~= "Walnut" and w ~= "Chestnut", "never pairs are not offered")
	end
end)

test("names.make: the text, or null and why", function()
	expect.eq(call("names.make", { kind = "team", parts = { shape = "the", words = { "Lumberjacks" } } }).text, "The Lumberjacks")
	local function why(kind, shape, ws) return call("names.make", { kind = kind, parts = { shape = shape, words = ws } }).why end
	expect.eq(why("player", "adj", { "Salty", "Walnut" }), "never")
	expect.eq(why("player", "adj", { "Magnificent", "Mahogany" }), "long")
	expect.eq(why("team", "wood", { "Pine", "Pinecones" }), "repeat")
	expect.eq(why("player", "adj", { "Mighty", "Batons" }), "word")
	expect.eq(why("player", "adj", { "Mighty" }), "word")
end)

test("names.valid: generated names pass, typed ones do not, and the engine's defaults are marked", function()
	local v = call("names.valid", { kind = "player", text = "Mighty Maple" })
	expect.eq(v.ok, true)
	expect.eq(v.default, false)
	expect.eq(v.parts.shape, "adj")
	expect.eq(table.concat(v.parts.words, " "), "Mighty Maple")
	expect.eq(call("names.valid", { kind = "team", text = "The Lumberjacks" }).parts.words[1], "Lumberjacks")
	for _, bad in ipairs { "mighty maple", "Mighty  Maple", " Mighty Maple", "Mighty Maple ", "Kim", "Salty Walnut",
		"Magnificent Mahogany", "Pine Pinecones", "Mighty Batons", "The", "" } do
		local r = call("names.valid", { kind = "player", text = bad })
		expect.eq(r.ok, false, bad)
		expect.eq(r.parts, nil, bad)
	end
	expect.eq(call("names.valid", { kind = "team", text = "Mighty Maple" }).ok, false, "a player name is not a team name")
	expect.eq(call("names.valid", { kind = "player", text = 7 }).ok, false, "not a string")
	expect.eq(call("names.valid", { kind = "player" }).ok, false, "no text")
	for _, d in ipairs { "Computer", "Team A", "Team B", "Player 1", "Player 6" } do
		local r = call("names.valid", { kind = "team", text = d })
		expect.eq(r.ok, false, d .. " is not generated")
		expect.eq(r.default, true, d .. " is the engine's own")
	end
	expect.eq(call("names.valid", { kind = "player", text = "Player 7" }).default, false, "six a side")
	expect.truthy(refused("names.valid", { kind = "coach", text = "Mighty Maple" }), "an unknown kind")
end)

test("names.words: the lists, shapes and rules as namegen holds them, hashed", function()
	local w = call("names.words")
	expect.eq(w.version, words.version)
	expect.eq(w.rules, 1)
	expect.eq(w.max.player, namegen.max.player)
	expect.eq(w.max.team, namegen.max.team)
	for _, list in ipairs { "adjectives", "woods", "teams", "never" } do
		local got = list == "never" and w.never or w.lists[list]
		local want = list == "never" and words.never or namegen.words(list)
		expect.eq(table.concat(got, ","), table.concat(want, ","), list)
	end
	expect.eq(#w.shapes.team, 3)
	expect.eq(w.shapes.team[2].prefix, "The")
	expect.eq(#w.defaults, 9)
	-- the hash is of the canonical JSON of every other field
	local text = _G.kubbCall("names.words", "")
	local without = text:gsub('"hash":"%x+",', "")
	expect.eq(fnv(without), w.hash)
	expect.eq(_G.kubbCall("names.words", "{}"), text, "the same bytes every call")
end)

test("names.all: every name, as tests/names holds them", function()
	local here = arg[0]:match("^(.*)/[^/]*$") or "."
	for _, kind in ipairs(namegen.KINDS) do
		local all = call("names.all", { kind = kind }).names
		local f = assert(io.open(here .. "/../names/" .. kind .. ".txt"))
		local file = f:read("a")
		f:close()
		expect.eq(table.concat(all, "\n") .. "\n", file, kind)
	end
end)

test("names calls need no session or tune, and errors come back as other calls' do", function()
	expect.truthy(refused("names.nope", {}):match("unknown call names%.nope"))
	expect.eq(refused("names.roll", { kind = "player", seed = 1.5 }), "names.roll: seed is a whole number")
	expect.eq(refused("names.roll", { kind = "player" }), "names.roll: seed is a whole number")
	expect.truthy(refused("names.roll", { kind = "coach", seed = 1 }))
end)

-- A newer release's names.words with words added (docs/NAMES.md "Words from the host"),
-- hashed as names.words hashes: what the web would serve.
local function newer(change)
	local w = call("names.words")
	w.hash = nil
	w.version = w.version + 1
	table.insert(w.lists.woods, 3, "Zelkova")
	w.lists.adjectives[#w.lists.adjectives + 1] = "Plinky"
	w.lists.teams[#w.lists.teams + 1] = "Pinwheels"
	w.never[#w.never + 1] = "Plinky Pinwheels"
	-- names.words' prefix null is dropped by the plain decode; put it back as the text has it
	for _, kind in ipairs { "player", "team" } do
		for _, s in ipairs(w.shapes[kind]) do if s.prefix == nil then s.prefix = json.null end end
	end
	if change then change(w) end
	local text = json.encode(w)
	if w.hash == nil then w.hash = fnv(text) end
	return w
end

test("names.extend: a newer release's words are taken by every check, never rolled", function()
	local base = call("names.words")
	local baseText = _G.kubbCall("names.words", "")
	local snap = call("names.extend", {})
	expect.eq(snap.served, false)
	expect.eq(snap.hash, base.hash)
	expect.eq(call("names.valid", { kind = "player", text = "Plinky Zelkova" }).ok, false)
	local w = newer()
	local r = call("names.extend", { words = w })
	expect.eq(r.ok, true, tostring(r.why))
	expect.eq(r.served, true)
	expect.eq(r.hash, w.hash)
	expect.eq(r.version, base.version + 1)
	expect.eq(r.added.woods, 1)
	expect.eq(r.added.never, 1)
	local v = call("names.valid", { kind = "player", text = "Plinky Zelkova" })
	expect.eq(v.ok, true)
	expect.eq(v.parts.words[2], "Zelkova")
	expect.eq(call("names.valid", { kind = "team", text = "The Pinwheels" }).ok, true)
	expect.eq(call("names.valid", { kind = "team", text = "Plinky Pinwheels" }).ok, false, "its never names too")
	expect.eq(call("names.make", { kind = "team", parts = { shape = "wood", words = { "Zelkova", "Batons" } } }).text,
		"Zelkova Batons")
	-- names.words stays the bundled words, and generation the bundled lists
	expect.eq(call("names.words").hash, base.hash)
	expect.eq(_G.kubbCall("names.words", ""), baseText)
	for seed = 1, 300 do
		local p = call("names.roll", { kind = "player", seed = seed }).text
		expect.eq(p:find("Zelkova") or p:find("Plinky"), nil, p)
	end
	expect.eq(call("names.roll", { kind = "player", seed = 42 }).text, "Midsummer Myrtle")
	local c = call("names.choices", { kind = "player", parts = { shape = "adj", words = { "Mighty", "Maple" } }, slot = 1 })
	for _, x in ipairs(c.words) do expect.truthy(x ~= "Zelkova", "choices are bundled") end
	-- a locked word that is only served is drawn again, as a word not in its list is
	local k = call("names.roll", { kind = "player", seed = 3, keep = { shape = "adj", words = { json.null, "Zelkova" } } })
	expect.truthy(k.parts.words[2] ~= "Zelkova")
	-- its text, as the web serves the file, is taken the same way
	expect.eq(call("names.extend", { words = json.encode(w) }).ok, true)
	-- back to the bundled words
	local back = call("names.extend", { words = json.null })
	expect.eq(back.served, false)
	expect.eq(back.hash, base.hash)
	expect.eq(call("names.valid", { kind = "player", text = "Plinky Zelkova" }).ok, false)
end)

test("names.extend: words that fail are ignored, and the words before stay", function()
	local good = newer()
	expect.eq(call("names.extend", { words = good }).ok, true)
	local bad = {
		["a wrong hash"] = function(w) w.hash = "00000000" end,
		["no hash"] = function(w) w.hash = false end,
		["a bundled word left out"] = function(w) table.remove(w.lists.woods, 1) end,
		["a bundled never name left out"] = function(w) table.remove(w.never, 1) end,
		["older words"] = function(w) w.version = 0 end,
		["other rules"] = function(w) w.rules = 2 end,
		["another longest name"] = function(w) w.max.player = 20 end,
		["other defaults"] = function(w) w.defaults[#w.defaults + 1] = "Player 7" end,
		["other shapes"] = function(w) w.shapes.team[2].prefix = "A" end,
		["a field it does not know"] = function(w) w.extra = 1 end,
		["a list it does not have"] = function(w) w.lists.birds = { "Robin" } end,
		["a word that is not letters"] = function(w) w.lists.woods[#w.lists.woods + 1] = "Oak2" end,
		["a word in lower case"] = function(w) w.lists.woods[#w.lists.woods + 1] = "elm" end,
		["a word twice"] = function(w) w.lists.woods[#w.lists.woods + 1] = "Zelkova" end,
		["a word in two lists"] = function(w) w.lists.teams[#w.lists.teams + 1] = "Zelkova" end,
		["a typed name as a word"] = function(w) w.lists.adjectives[#w.lists.adjectives + 1] = "Big Bad" end,
		["a never name that is not a name"] = function(w) w.never[#w.never + 1] = "zz" end,
	}
	for what, change in pairs(bad) do
		local r = call("names.extend", { words = newer(change) })
		expect.eq(r.ok, false, what)
		expect.truthy(type(r.why) == "string", what)
		expect.eq(r.hash, good.hash, what .. ": the words before stay")
		expect.eq(call("names.valid", { kind = "player", text = "Plinky Zelkova" }).ok, true, what)
	end
	for what, text in pairs {
		["not JSON"] = "{", ["not an object"] = "[1]", ["a number"] = "5",
		["too long"] = string.rep(" ", 256 * 1024 + 1),
	} do
		expect.eq(call("names.extend", { words = text }).ok, false, what)
	end
	expect.eq(call("names.extend", { words = 5 }).ok, false, "not words")
	-- the bundled words themselves are fine: nothing added
	local same = call("names.extend", { words = _G.kubbCall("names.words", "") })
	expect.eq(same.ok, true, tostring(same.why))
	expect.eq(same.added.woods, 0)
	call("names.extend", {})
end)

test("names.extend: a snapshot's check and the strict doors take the served words", function()
	local nc = tw.web.namecheck
	expect.eq(select(1, nc.judge("player", "Plinky Zelkova", true)), false)
	call("names.extend", { words = newer() })
	expect.eq(select(1, nc.judge("player", "Plinky Zelkova", true)), true)
	call("names.extend", {})
	local ev = call("engineVersion")
	local has = false
	for _, f in ipairs(ev.features) do if f == "servedNames" then has = true end end
	expect.truthy(has, "engineVersion lists servedNames")
end)

-- 2.1: the reels, themes, bots and the fallback (docs/SESSION.md "Names").
test("names.spin and names.parts: the reels, held slots, themes and a surprise", function()
	local p = call("names.parts", { kind = "team", text = "The Knights" })
	expect.eq(#p.reels, 2)
	expect.eq(p.reels[1].word, "The")
	expect.eq(p.reels[1].slot, nil)
	expect.eq(p.reels[2].slot, 0)
	expect.eq(p.reels[2].themes[1], "kings")
	expect.eq(p.reels[2].classic, false)
	expect.eq(call("names.parts", { kind = "player", text = "Kim" }).text, nil)
	expect.eq(call("names.parts", { kind = "player", parts = { shape = "adj", words = { "Mighty", "Maple" } } }).text,
		"Mighty Maple")
	for seed = 1, 200 do
		local s = call("names.spin", { kind = "player", seed = seed })
		expect.truthy(call("names.valid", { kind = "player", text = s.text }).ok, s.text)
		expect.eq(#s.spun, 2)
		local one = call("names.spin", { kind = "player", seed = seed, parts = s.parts, lock = { 0 } })
		expect.eq(one.parts.words[1], s.parts.words[1])
		expect.truthy(one.parts.words[2] ~= s.parts.words[2], one.text)
		expect.eq(table.concat(one.spun, ","), "1")
		local t = call("names.spin", { kind = "team", seed = seed, surprise = true })
		expect.truthy(call("names.valid", { kind = "team", text = t.text }).ok, t.text)
		local w = call("names.spin", { kind = "team", seed = seed, parts = { shape = "adj", words = { "Mighty", "Kings" } },
			lock = { 1 }, theme = "weather" })
		expect.eq(w.parts.words[2], "Kings")
		expect.eq(w.reels[1].themes[1], "weather", w.text)
	end
	expect.eq(call("names.spin", { kind = "player", seed = 9 }).text, call("names.spin", { kind = "player", seed = 9 }).text)
	expect.truthy(refused("names.spin", { kind = "player", seed = 1, theme = "space" }))
	expect.truthy(refused("names.spin", { kind = "player", seed = 1, lock = { 0 } }), "a lock needs parts")
	expect.truthy(refused("names.spin", { kind = "player", seed = 1, parts = { shape = "adj", words = {} }, lock = { 2 } }))
	local th = call("names.themes")
	expect.eq(th.version, words.version)
	expect.eq(#th.themes, #namegen.themes())
	expect.eq(type(th.themes[1].lists.woods), "table")
	-- the builder's lists offer the themes' words; the old calls stay classic
	local c = call("names.choices", { kind = "player", parts = { shape = "adj", words = { "Mighty", "Maple" } }, slot = 1 })
	local cw = call("names.choices", { kind = "player", parts = { shape = "adj", words = { "Mighty", "Maple" } }, slot = 1, whole = true })
	expect.truthy(#cw.words > #c.words)
	expect.eq(cw.words[#cw.words], "Tupelo")
	local st = call("names.step", { kind = "player", parts = { shape = "adj", words = { "Mighty", "Willow" } }, slot = 1, whole = true })
	expect.eq(st.parts.words[2], "Catalpa", "after the classic woods, the themes'")
end)

test("names.bot: the same bot everywhere, a new one each match, a king of the nine", function()
	local kings = {}
	for _, s in ipairs(tw.scenes.list) do kings[s.id] = true end
	for _, code in ipairs { "HOUSE-BEGINNER", "HOUSE-CLUB", "HOUSE-PRO", "abc123" } do
		local prev = {}
		for m = 1, 60 do
			local here = {}
			for seat = 1, 12 do
				local b = call("names.bot", { pitch = code, match = m, seat = seat })
				expect.eq(call("names.bot", { pitch = code, match = m, seat = "cpu:" .. seat }).name, b.name)
				expect.truthy(call("names.valid", { kind = "player", text = b.name }).ok, b.name)
				expect.truthy(kings[b.king], b.king)
				expect.eq(here[b.name], nil, "two seats share a name: " .. b.name)
				here[b.name] = true
				expect.eq(prev[b.name], nil, "a bot of the match before: " .. b.name)
				if prev[seat] then expect.truthy(prev[seat] ~= b.king, "the seat's king changes") end
				here[seat] = b.king
			end
			prev = here
		end
	end
	expect.truthy(call("names.bot", { pitch = "A", match = 1, seat = 1 }).name ~= call("names.bot", { pitch = "B", match = 1, seat = 1 }).name)
	expect.truthy(refused("names.bot", { pitch = "A", match = 1, seat = 0 }))
	expect.truthy(refused("names.bot", { pitch = "", match = 1, seat = 1 }))
	expect.truthy(refused("names.bot", { pitch = "A", match = 1.5, seat = 1 }))
end)

test("names.fallback: a themed name in classic words, a classic name as it is", function()
	local f = call("names.fallback", { kind = "player", text = "Gusty Ironwood" })
	expect.eq(f.changed, true)
	local p = call("names.parts", { kind = "player", text = f.text })
	expect.truthy(p.reels[1].classic and p.reels[2].classic, f.text)
	expect.eq(call("names.fallback", { kind = "player", text = "Gusty Ironwood" }).text, f.text)
	local same = call("names.fallback", { kind = "team", text = "The Lumberjacks" })
	expect.eq(same.text, "The Lumberjacks")
	expect.eq(same.changed, false)
	expect.eq(call("names.fallback", { kind = "player", text = "Kim!" }).text, nil)
	expect.eq(call("names.fallback", { kind = "team", text = "Kim" }).text, nil, "a team name is never typed")
end)

test("names.spin, names.bot and pitch.name: the fingerprint tests/node/names.test.mjs checks", function()
	local L = {}
	for seed = 1, 300 do
		L[#L + 1] = call("names.spin", { kind = "player", seed = seed }).text
		L[#L + 1] = call("names.spin", { kind = "team", seed = seed, surprise = true }).text
		L[#L + 1] = call("names.bot", { pitch = "HOUSE-CLUB", match = seed, seat = seed % 12 + 1 }).name
		L[#L + 1] = call("pitch.name", { scene = tw.scenes.list[seed % 9 + 1].id, seed = seed }).value.name
	end
	expect.eq(fnv(table.concat(L, "\n")), "a2d14c67")
end)
