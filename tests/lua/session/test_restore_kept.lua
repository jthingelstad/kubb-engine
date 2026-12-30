-- A restore, or another call that puts a new game in place, that fails leaves the game there was.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")

local json = tw.web.json
local function call(m, a) return json.decode(kubbCall(m, a and json.encode(a))) end

test("a damaged save that fails leaves the game that was there", function()
	expect.eq(call("new", { mode = "match", seed = 42 }).error, nil)
	local d = call("snapshot")
	local turns = d.save.game.sheet.turns
	turns[#turns].inkast = nil
	expect.eq(call("new", { mode = "match", seed = 2003 }).error, nil)
	local before = call("hash").hash
	assert(call("restore", { snap = json.encode(d), strict = true }).error, "the damaged save was taken")
	expect.eq(call("hash").hash, before)
	expect.eq(call("snapshot").opts.seed, 2003)
	expect.eq(call("sheet").error, nil)
end)

test("a sound save still takes its place", function()
	call("new", { mode = "match", seed = 42 })
	local d, hash = call("snapshot"), call("hash").hash
	call("new", { mode = "match", seed = 2003 })
	expect.eq(call("restore", { snap = json.encode(d), strict = true }).error, nil)
	expect.eq(call("hash").hash, hash)
end)
