-- A race on a server (4.2.0, modes/speed/served.lua): who never throws, who leaves, and what is
-- refused.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local bots, many = manyBots, manyRace -- helpers.lua
local game, agree = servedGame, servedAgree

test("a phone that never throws is put out by the server", function()
	local G = game { lanes = 2, people = 2, late = { 60, 60 }, idle = function(A) return A.id == "m2" end }
	agree(G)
	expect.eq(G.server.race.winner, "A")
	expect.eq(G.server.race.rec.B.batons, 0)
end)

test("a player who has gone leaves, and the race goes on without them", function()
	local G = game { lanes = 3, people = 2, late = { 60, 60 }, gone = { lane = "B", at = 20000 } }
	agree(G)
	expect.truthy(G.left.ok)
	expect.eq(G.server.race.rec.B.out, "left")
	expect.eq(G.server:serveGone({ lane = "C", now = 30000 }).ok, false, "a computer does not go")
end)

test("the server refuses what is not a player's to send, and changes nothing", function()
	local p = bots(3)
	p[1], p[2] = { name = "P1", key = "m1" }, { name = "P2", key = "m2" }
	local s = many(p, 5)
	s:setControl { server = true }
	s:serve { now = 0 }
	local h = s:hash()
	local function no(a, from, refused)
		local r = s:serveAct { a = a, from = from, ctx = { host = "server" }, now = 1000 }
		expect.eq(r.ok, false)
		expect.eq(r.refused, refused)
		expect.eq(#r.acts, 0)
		expect.eq(s:hash(), h)
	end
	no("a throw", "m1", "engine")
	no({ type = "throw", lane = "Z", t = 900 }, "m1", "engine")
	no({ type = "throw", lane = "B", t = 900 }, "m1", "sender")
	no({ type = "throw", lane = "C", t = 900 }, "m1", "sender")
	no({ type = "variant", act = "land", lane = "A", t = 900, got = 1 }, "m1", "sender")
	no({ type = "variant", act = "close", t = 900 }, "m1", "sender")
	no({ type = "variant", act = "leave", lane = "B", t = 900 }, "m1", "sender")
	expect.truthy(s:serveAct({ a = { type = "resign", side = "B" }, from = "m2", ctx = { host = "server" }, now = 1000 }).ok)
	expect.eq(s.race.rec.B.out, "left")
end)
