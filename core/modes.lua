-- Game modes (4.0.0): the registry. Kubb needs nothing from it: a match with no
-- `variant` never reaches a definition, and every Kubb snapshot, hash, document and
-- record stays what it was. A mode is a definition in its own folder, `modes/<id>/`,
-- outside core/ (the Playdate carries core/ only), listed once in `modes/list.lua`.
-- Removing a mode is deleting its folder and its line there. Shared code never asks
-- which mode is playing: it asks the definition for a hook (docs/MODES.md).
--
--   tw.modes.define(def)    registers a definition; returns it
--   tw.modes.get(id)        the definition, or nil
--   tw.modes.of(g)          the definition of game g's mode (g.variant.id), or nil for Kubb
--   tw.modes.hook(g, name)  the definition's hook `name` for game g, or nil (Kubb: nil)
--   tw.modes.ids()          every registered id, sorted
--   tw.modes.offered()      { { id, name, rev, preview, seats, scenes } } sorted by id: what a
--                           client may ask to play (the API's `modes`)
--
-- A definition (every hook optional; MODES.md "Definition"):
--   id        a short lower-case word, the `variant` value on the wire and in storage
--   name      what players see
--   preview   true while the mode is a preview: a rule or number change raises `rev`
--   rev       a whole number >= 1; a saved or shared game of another rev is refused
--   scenes    the mode's own scenes, the first the default: entries of core/scenes's shape
--             (`surface` and `set` default to the first of each). A scene belongs to one
--             mode: no other mode, and not Kubb, plays in it. None: Kubb's default ground
--   togo      true: the match opens with the throw to go
--   seats     players a side (1)
--   batons    the most batons a turn may hold (6), for the snapshot's shape
--   words     a set of every fixed string the mode writes into the saved game (its state's
--             values, a `how`, a ruling m.text): session/namecheck allows these and no others
--   Game      a table of rules.Game methods the mode overrides (it inherits the rest)
--   options(o)            the mode's own match options from newMatch's `variantOptions`,
--                         checked and normalized (a plain table, kept in the snapshot), or
--                         error("...", 0) to refuse them
--   begin(g, opts)        fills g.variant (it holds { id, rev } already) before turn 1;
--                         called again when the throw to go makes the game again with the
--                         winner's side first (core/match.setFirst)
--   shape(g)              nil, or why a restored game is not one this mode writes
--   firstDecided(s, side) who throws first is decided (the throw to go, or the options' own
--                         when there is none), before the first throw; may open a choice
--   setup(m, setup)       adjusts the throw about to be made (core/match.setup). It may run
--                         more than once for one throw (a restore, an action), so it
--                         changes `setup` and nothing else
--   resolved(m, res, o, setup)  after a throw is resolved (core/match.resolve: the physics
--                         result, the engine's outcome record, the throw's set-up); may set
--                         m.text and m.ruling
--   act(s, a)             the mode's own action { type = "variant", act = ... }: true, or
--                         false and why (then nothing may have changed)
--   cpu(s, rng)           an action the computer takes before its throw (or for a choice it
--                         owes), or nil to throw. It reads only what a snapshot holds and
--                         draws only from rng, so every client makes the same one
--   view(s)               what need().variant shows (id, rev and name are added)
--   over(s)               { winner, how, title, lines } in place of a game file
--   facts(s, side)        what a finished game says of a seat, a flat table for its chips and
--                         badges (the API's `modeFacts`), or nil before the end
--
-- State is one plain table, g.variant = { id, rev, ... }: numbers, texts in `words`, booleans,
-- lists without holes and tables with text keys (core/save.plain). `g.variant.wait`, "A" or
-- "B", is the one field shared code reads: that side owes an action of the mode before
-- anything is thrown (need().kind is "variant"); the mode clears it.
import "core/tw"
import "core/rules"
import "core/scenes"

local modes = {}
local byId, ids = {}, {}

local function fail(msg) error("modes: " .. msg, 3) end

local HOOKS = { "options", "begin", "shape", "firstDecided", "setup", "resolved", "act", "cpu", "view", "over", "facts" }

function modes.define(def)
	if type(def) ~= "table" then fail("a definition is a table") end
	local id = def.id
	if type(id) ~= "string" or not id:match("^[a-z][a-z0-9]*$") or #id > 24 then
		fail("a mode's id is a short lower-case word")
	end
	if byId[id] and byId[id] ~= def then fail("mode " .. id .. " is defined twice") end
	if type(def.name) ~= "string" or def.name == "" then fail("mode " .. id .. " has no name") end
	if type(def.rev) ~= "number" or math.tointeger(def.rev) == nil or def.rev < 1 then
		fail("mode " .. id .. "'s rev is a whole number from 1")
	end
	def.preview = def.preview == true
	def.seats = def.seats or 1
	def.batons = def.batons or 6
	def.words = def.words or {}
	def.scenes = def.scenes or {}
	for _, e in ipairs(def.scenes) do tw.scenes.define(e, id) end
	def.togo = def.togo == true
	for _, h in ipairs(HOOKS) do
		if def[h] ~= nil and type(def[h]) ~= "function" then fail("mode " .. id .. "'s " .. h .. " is not a function") end
	end
	-- the mode's Game inherits rules.Game: a method it does not override is Kubb's
	local G = def.Game or {}
	G.__index = G
	setmetatable(G, { __index = tw.rules.Game })
	def.Game = G
	if not byId[id] then
		ids[#ids + 1] = id
		table.sort(ids)
	end
	byId[id] = def
	return def
end

function modes.get(id)
	return byId[id]
end

-- Why a game of mode `id` at revision `rev` cannot be played here, or nil when it can. The
-- words are for a player.
function modes.refusal(id, rev)
	local def = type(id) == "string" and byId[id] or nil
	if not def then return "this game is a mode this version does not have" end
	if rev ~= nil and rev ~= def.rev then
		return "this game was started on another version of " .. def.name
			.. ", which is still changing: start a new one"
	end
	return nil
end

function modes.of(g)
	local v = g and g.variant
	return v and byId[v.id] or nil
end

function modes.hook(g, name)
	local v = g and g.variant
	if not v then return nil end
	local def = byId[v.id]
	return def and def[name] or nil
end

function modes.ids()
	local out = {}
	for i, id in ipairs(ids) do out[i] = id end
	return out
end

function modes.offered()
	local out = {}
	for i, id in ipairs(ids) do
		local d = byId[id]
		local list = {}
		for j, e in ipairs(d.scenes) do
			list[j] = { id = e.id, name = e.name, surfaces = e.surfaces, surface = e.surface, sets = e.sets, set = e.set,
				dark = e.dark, ring = e.ring, mono = e.mono }
		end
		out[i] = { id = id, name = d.name, rev = d.rev, preview = d.preview, seats = d.seats, scenes = list }
	end
	return out
end

-- Tests only: forget a definition (a test-only mode registered for one file).
function modes._forget(id)
	if not byId[id] then return end
	for _, e in ipairs(byId[id].scenes) do tw.scenes.byId[e.id] = nil end
	byId[id] = nil
	for i, x in ipairs(ids) do if x == id then table.remove(ids, i) break end end
end

tw.modes = modes
