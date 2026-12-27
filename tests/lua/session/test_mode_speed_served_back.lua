-- A race on a server (4.2.0, modes/speed/served.lua): a throw worked out over several frames, and
-- a phone whose connection drops.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local game, agree = servedGame, servedAgree

test("a throw worked out over several frames, and a phone that comes back", function()
	local G = game { lanes = 3, people = 2, late = { 80, 150 }, slice = true, back = { id = "m2", at = 40000 }, seed = 7 }
	agree(G)
	expect.truthy(G.held and G.held > 0, "something came while a throw was worked out")
	expect.truthy(G.came)
end)
