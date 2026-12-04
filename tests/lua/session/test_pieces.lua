-- The pieces' models through the session's door (core/pieces.lua, docs/SESSION.md
-- "Pieces"): kubbCall("pieces.<name>"), with no session, tune or match.
import "session/api"
import "session/json"
import "core/body"
local json, body = tw.web.json, tw.body

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end
local function refused(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""))
	return type(out) == "table" and out.error
end

test("pieces.model: a kubb's shape, mesh and paint, with no session", function()
	local m = call("pieces.model", { kind = "kubb", set = "usa", team = "B" })
	expect.near(m.shape.width, 2 * body.kinds.kubb.hx, 1e-12)
	expect.eq(#m.mesh.positions % 3, 0)
	expect.eq(#m.mesh.parts * 3, #m.mesh.indices)
	expect.eq(m.paint.top.base, "#1f3a7a")
	expect.eq(m.paint.side.regions[1].paint, "#8e44ad")
	local b = call("pieces.model", { kind = "baton", segments = 12, steps = 2 })
	expect.eq(#b.mesh.uvs / 2, #b.mesh.positions / 3)
	expect.eq(#b.paint.side.regions, 0)
end)

test("pieces.sets: every painted set, the king's marks and the team rings", function()
	local s = call("pieces.sets")
	expect.eq(s.sets.usa.name, "USA")
	expect.eq(s.sets.classic, nil)
	expect.eq(s.king.mark, "#2a2118")
	expect.eq(s.team.A, "#f2b705")
end)

test("pieces: a wrong piece, team or call is refused", function()
	expect.truthy(refused("pieces.model", { kind = "stake" }))
	expect.truthy(refused("pieces.model", { kind = "kubb", team = "C" }))
	expect.truthy(refused("pieces.nothing", {}))
end)
