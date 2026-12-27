-- A race on a server (4.2.0, modes/speed/served.lua): the server's session plays the game, and every
-- app plays its own lane and is told the rest, over a connection that takes its time.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local game, agree = servedGame, servedAgree

test("two phones on slow connections, computers and somebody watching: all end with the server's game", function()
	local G = game { lanes = 4, people = 2, late = { 40, 400 }, watcher = true, seed = 5,
		-- (they stop throwing after a while, so the race ends)
		idle = function(_, now) return now > 40000 end }
	agree(G)
	expect.truthy(G.own > 20, G.own .. " throws")
	expect.eq(G.refused, 0, tostring(G.why))
	-- a player is hardly ever told their pitch is not what they saw
	expect.truthy(G.changed * 20 <= G.mine, G.changed .. " of " .. G.mine)
end)
