-- The 2.1 words against the engines already released (docs/NAMES.md "Themes", "Older
-- clients"). tests/fixtures/names-1.13/ holds 1.13.10's and 1.13.13's name files verbatim;
-- each is loaded here in a Lua environment of its own, beside this tree's other modules, as
-- a client carrying that engine runs it.
import "session/api"
import "session/json"
import "core/namegen"
local json, namegen = tw.web.json, tw.namegen

local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "tests/lua/session"
local root = here .. "/../../.."
local fixtures = root .. "/tests/fixtures/names-1.13/"

-- An engine whose name files are the fixtures `map` names (module -> file), every other
-- module this tree's: its own `tw`, its own imports.
local function engine(map)
	local env = setmetatable({}, { __index = _G })
	env._G = env
	env.tw = {} -- its own, never this state's (core/tw keeps a tw it finds)
	local done = {}
	env.import = function(name)
		if done[name] then return nil end
		done[name] = true
		local path = map[name] and (fixtures .. map[name]) or (root .. "/" .. name .. ".lua")
		return assert(loadfile(path, "t", env))()
	end
	return env
end

test("1.13.13 takes the 2.1 words served (names.extend), every themed name with them", function()
	local old = engine {
		["core/namegen"] = "namegen-1.13.13.lua",
		["core/namewords"] = "namewords-1.lua",
		["session/names"] = "names-1.13.13.lua",
	}
	old.import "session/names"
	local names = old.tw.web.names
	local function call(m, a) return json.decode(names.call(m, json.encode(a or {}))) end
	expect.eq(call("valid", { kind = "player", text = "Gusty Ironwood" }).ok, false, "not a word of 1.13's")
	local served = _G.kubbCall("names.words", "")
	local r = call("extend", { words = served })
	expect.eq(r.ok, true, tostring(r.why))
	expect.eq(r.served, true)
	local ws = json.decode(served)
	expect.eq(r.hash, ws.hash)
	for _, kind in ipairs(namegen.KINDS) do
		for _, s in ipairs(namegen.all(kind)) do
			expect.eq(call("valid", { kind = kind, text = s }).ok, true, kind .. ": " .. s)
		end
	end
end)

test("1.13.10 (the App Store's 2.0) takes no served words, but takes every name's fallback", function()
	local old = engine { ["core/namegen"] = "namegen-1.13.10.lua", ["core/namewords"] = "namewords-1.lua" }
	old.import "core/namegen"
	local ng = old.tw.namegen
	expect.eq(ng.extend, nil, "1.13.10 has no names.extend")
	expect.eq(ng.valid("player", "Gusty Ironwood"), false)
	local function call(m, a)
		local out = json.decode(_G.kubbCall(m, json.encode(a)))
		if out.error then error(m .. ": " .. out.error, 2) end
		return out
	end
	local themed = 0
	for _, kind in ipairs(namegen.KINDS) do
		for _, s in ipairs(namegen.all(kind)) do
			local f = call("names.fallback", { kind = kind, text = s })
			expect.truthy(type(f.text) == "string", kind .. ": " .. s)
			expect.truthy(ng.valid(kind, f.text), kind .. ": " .. s .. " -> " .. tostring(f.text))
			if f.changed then themed = themed + 1 else expect.eq(f.text, s) end
			if ng.valid(kind, s) then expect.eq(f.changed, false, s) end
		end
	end
	expect.truthy(themed > 1000, "the themed names are many: " .. themed)
end)

test("1.13.10 takes a typed player name's fallback (3.0.1), the same on every call", function()
	local old = engine { ["core/namegen"] = "namegen-1.13.10.lua", ["core/namewords"] = "namewords-1.lua" }
	old.import "core/namegen"
	local ng = old.tw.namegen
	local typed = { "Ann", "Zoë Ångström", "O'Brien", "Mary-Kate", "Sam & Max", "J.R. Smith", "Team 2026",
		"Kubb Queen", "Lars Ølstad", "Nguyễn Văn An" }
	for i = 1, 200 do typed[#typed + 1] = "Player Name " .. i end
	for _, s in ipairs(typed) do
		local f = json.decode(_G.kubbCall("names.fallback", json.encode { kind = "player", text = s }))
		expect.eq(f.typed, true, s)
		expect.eq(f.changed, true, s)
		expect.truthy(ng.valid("player", f.text), s .. " -> " .. tostring(f.text))
		local again = json.decode(_G.kubbCall("names.fallback", json.encode { kind = "player", text = s }))
		expect.eq(again.text, f.text, s)
	end
end)
