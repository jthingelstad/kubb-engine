-- core/matchopts: the match options chosen before each match.
import "core/matchopts"
import "core/match"
import "core/save"
local matchopts, match, save = tw.matchopts, tw.match, tw.save

test("matchopts: defaults are grass, 2-4-6 and raising by hand", function()
	local c = matchopts.defaults()
	local o = matchopts.apply({}, c)
	expect.eq(o.surface, "Grass"); expect.eq(o.opening, "2-4-6"); expect.eq(o.autoSettle, nil)
end)

test("matchopts: left and right step through a row's values and wrap", function()
	local c = matchopts.defaults()
	-- (1.10.0) Black & White is grass alone: the Surface row has one value
	expect.eq(matchopts.step(c, "surface", 1), 1); expect.eq(matchopts.value(c, "surface"), "Grass")
	matchopts.step(c, "surface", -1); expect.eq(matchopts.value(c, "surface"), "Grass")
	expect.eq(matchopts.step(c, "wind", 1), 2); expect.eq(matchopts.value(c, "wind"), "light")
	matchopts.step(c, "wind", 1); matchopts.step(c, "wind", 1); expect.eq(matchopts.value(c, "wind"), "off")
	matchopts.step(c, "opening", 1); matchopts.step(c, "raising", -1)
	local o = matchopts.apply({ vs = "B" }, c)
	expect.eq(o.surface, "Grass"); expect.eq(o.opening, "six"); expect.eq(o.autoSettle, true); expect.eq(o.vs, "B")
	expect.eq(matchopts.shown(c, "opening"), "SIX FROM THE START")
end)

test("matchopts: a kept choice is read back, anything odd falls back to the defaults", function()
	expect.eq(matchopts.valid({ surface = 1, opening = 2, raising = 2 }).opening, 2)
	expect.eq(matchopts.valid({ surface = 3, opening = 2, raising = 2 }).surface, 1, "a kept sand or snow reads back as grass")
	local bad = matchopts.valid({ surface = 9, opening = "x", raising = 1.5 })
	expect.eq(bad.surface, 1); expect.eq(bad.opening, 1); expect.eq(bad.raising, 1)
	expect.eq(matchopts.valid(nil).surface, 1)
end)

test("matchopts: the options reach the engine, and a save keeps the raising", function()
	local o = matchopts.apply({}, { surface = 1, opening = 2, raising = 2 })
	local m = match.new { start = { year = 2026, month = 11, day = 14, hour = 9, min = 0 }, surface = o.surface,
		opening = o.opening }
	expect.eq(m.game.surface, "Grass"); expect.eq(m.game.opening, "six")
	expect.eq(match.setup(m).surface, "grass")
	local d = save.pack(m, { autoSettle = o.autoSettle })
	local back, opts = save.unpack(d)
	expect.eq(opts.autoSettle, true)
	expect.eq(back.game.surface, "Grass"); expect.eq(back.game.opening, "six")
end)

test("matchopts: no kubb set row (a web and iPhone look); an older choice or save with one still loads", function()
	for _, row in ipairs(matchopts.list) do
		expect.truthy(row.key ~= "set" and row.key ~= "scene", "no " .. row.key .. " row on the Playdate")
	end
	local c = matchopts.defaults()
	expect.eq(c.set, nil)
	expect.eq(matchopts.apply({}, c).set, nil, "apply sets no kubb set")
	expect.eq(matchopts.apply({ set = "usa" }, c).set, "usa", "nor clears one the caller had")
	local kept = matchopts.valid({ surface = 1, set = 3, wind = 2 })
	expect.eq(kept.surface, 1); expect.eq(kept.wind, 2); expect.eq(kept.set, nil)
	local m = match.new { start = { year = 2026, month = 11, day = 14, hour = 9, min = 0 } }
	local _, opts = save.unpack(save.pack(m, { set = "sweden" }))
	expect.eq(opts.set, "sweden", "a save that carries a set gives it back")
end)

test("matchopts: the wind row, and a save keeps the wind", function()
	local c = matchopts.defaults()
	expect.eq(matchopts.value(c, "wind"), "off")
	matchopts.step(c, "wind", -1)
	expect.eq(matchopts.value(c, "wind"), "strong")
	expect.eq(matchopts.apply({}, c).wind, "strong")
	local m = match.new { start = { year = 2026, month = 11, day = 14, hour = 9, min = 0 } }
	local _, opts = save.unpack(save.pack(m, { wind = "light" }))
	expect.eq(opts.wind, "light")
end)

test("save: automatic raising for the rest of the match is kept, and back to by hand", function()
	local m = match.new { start = { year = 2026, month = 11, day = 20, hour = 9, min = 0 } }
	local opts = { autoSettle = nil }
	expect.eq(select(2, save.unpack(save.pack(m, opts))).autoRaise, nil, "by hand: nothing written")
	opts.autoRaise = true
	local d = save.pack(m, opts)
	expect.eq(d.opts.autoRaise, true)
	local back, o = save.unpack(d)
	expect.eq(o.autoRaise, true, "a resumed match goes on raising itself")
	expect.eq(o.autoSettle, nil, "the match's own Raising option is untouched")
	opts.autoRaise = false
	expect.eq(select(2, save.unpack(save.pack(back, opts))).autoRaise, nil, "and back to by hand")
	-- the session's snapshot packs with no options, so it never holds it (no hash moves)
	expect.eq(save.pack(m, nil).opts.autoRaise, nil)
end)
