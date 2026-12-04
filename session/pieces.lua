-- The pieces' models behind the session's door (core/pieces.lua, docs/SESSION.md
-- "Pieces"): kubbCall("pieces.<name>", argsJson) -> resultJson. Needs no session, tune or
-- match.
--
--   pieces.model { kind, set?, team?, segments?, steps? } -> { shape, mesh, paint }
--   pieces.sets  {}                                         -> { sets, king, team, wood }
--
-- kind is "kubb", "king" or "baton"; set a kubb set's id (none or an unknown one is plain
-- wood); team "A" or "B" rings a kubb's foot. mesh is flat arrays (core/pieces.lua).
import "core/tw"
import "core/pieces"
import "session/json"

local pieces, json = tw.pieces, tw.web.json

local calls = {}

function calls.model(a)
	local kind = a.kind
	if kind ~= "kubb" and kind ~= "king" and kind ~= "baton" then
		error("pieces.model: kind must be kubb, king or baton", 0)
	end
	if a.team ~= nil and a.team ~= "A" and a.team ~= "B" then error("pieces.model: team must be A or B", 0) end
	local m = pieces.mesh(kind, a.segments, a.steps)
	return {
		shape = pieces.shape(kind),
		mesh = m,
		paint = pieces.paint(kind, a.set, a.team),
	}
end

function calls.sets()
	local sets = json.object()
	for id, s in pairs(pieces.sets) do if s then sets[id] = s end end
	return { sets = sets, king = pieces.king, team = pieces.team, wood = pieces.wood }
end

local api = {}

function api.call(name, arg)
	local f = calls[name]
	if not f then error("unknown call pieces." .. tostring(name), 0) end
	local a = (arg and arg ~= "") and json.decode(arg) or {}
	return json.encode(f(a))
end

tw.web.pieces = api
