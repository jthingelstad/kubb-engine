-- Rules can move a piece after the last physics step. Check the next
-- throw's starting bodies, not just the scoring token.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local M, W, R, C = tw.match, tw.world, tw.raising, tw.collide
local function trial(name, fn)
	test("placement: "..name, function()
		local enabled, rounded = R.tune.clearPlacements, tw.body.tune.rounded
		R.tune.clearPlacements, tw.body.tune.rounded = 1, 1
		local ok, err = pcall(fn)
		R.tune.clearPlacements, tw.body.tune.rounded = enabled, rounded
		C.reset()
		if not ok then error(err, 0) end
	end)
end

local function pitch(side)
	local m = M.new{first=side}
	local prefix = side == "A" and "b" or "a"
	local target, other = m.game.kubbs[prefix.."1"], m.game.kubbs[prefix.."2"]
	for i, k in ipairs{target, other} do
		k.kind = "field"
		k.pose = tw.frame.pose(side, R.pose(i == 1 and 2.48 or 2.35, 5, true))
	end
	local s = M.setup(m)
	local w = W.new{side=side, pieces=M.worldPieces(s)}
	return m, w, target, other
end

trial("a put-back onto fallen wood preserves the ruling in both pitch frames", function()
	for _, side in ipairs{"A","B"} do
		local m, w, target, other = pitch(side)
		local b, a = w.byId[target.id], w.byId[other.id]
		tw.body.setPose(b, 2.53, 5, b.hz)
		tw.body.setPose(a, 2.44, 5, a.hx, tw.outcome.quatOf(R.pose(0,0,false,math.pi/2)))
		a.toppled = true
		local res = W.result(w)
		M.resolve(m, res)
		expect.eq(m.ruling.parts[1].code, "field")
		expect.eq(m.ruling.parts[2].code, "pushedOut")
		expect.eq(other.where, "hand")
		expect.near(res.bodies[other.id].x, 2.44, 1e-12, "unchanged recording")
		local s = M.setup(m)
		w = W.new{side=side, pieces=M.worldPieces(s)}
		a, b = w.byId[other.id], w.byId[target.id]
		expect.near(b.x, 2.48, 1e-12)
		expect.near(b.y, 5, 1e-12)
		expect.near(a.x, 2.41, 2e-6)
		expect.near(tw.body.lowestZ(a), 0, 1e-10)
		C.reset()
		C.boxBox(a,b,0)
		expect.eq(C.C.n, 0)
	end
end)

trial("Z clears the new baton only and leaves the earlier debris untouched", function()
	local m, w, target = pitch("A")
	local b = w.byId[target.id]
	W.addPiece(w, {kind="baton",id="first",x=1,y=6})
	tw.debris.add(m.debris, "first", "baton", W.result(w), "A")
	w.byId.first.x = 0.5
	W.addPiece(w, {kind="baton",id=m.setup.batonId,x=b.x,y=b.y})
	tw.body.setPose(b, 2.3, 5.4, b.hz)
	M.resolve(m, W.result(w), true)
	local s = M.setup(m)
	w = W.new{side=s.side, pieces=M.worldPieces(s)}
	expect.eq(w.byId.first.x,1)
	expect.eq(w.byId[target.id].x,2.48)
	C.reset()
	C.capsuleBox(w.byId.baton1,w.byId[target.id],0)
	expect.eq(C.C.n,0)
end)

trial("a bridge lowers against one support without entering the other", function()
	for _, side in ipairs{"A","B"} do
		local g = M.new{first=side}.game
		for _=1,2 do g:throwBaton{} end
		local p = side=="A" and "a" or "b"
		for i=1,4 do g:throwBaton{toppled={p..i}} end
		local function pose(x,y,a)
			return tw.frame.pose(side,R.pose(x,y,false,a))
		end
		local a = pose(-1.709,4.629,-1.231)
		local b = pose(-1.783,4.765,-1.263)
		local upper = pose(-1.748,4.686,-0.969)
		upper.onTop = p.."1"
		g:toss{rest=a}
		g:toss{rest=b}
		g:toss{rest=upper}
		expect.eq(g.judgment,nil)
		g:toss{rest=pose(0,3,0)}
		local q = g.kubbs[p.."3"].pose
		expect.eq(g.judgment.lowered,1)
		expect.eq(g.judgment.rethrow,1)
		expect.eq(g.judgment.loweredIds[1],p.."3")
		expect.near(q.angle,upper.angle,1e-10)
		expect.near(tw.rect.distance(R.kubbRect(q),R.kubbRect(a)),0,2e-6)
		expect.eq(R.obstruction(q,g:context(g.defender,p.."3")),nil)
		expect.eq(g.kubbs[p.."1"].pose.x,a.x)
		expect.eq(g.kubbs[p.."2"].pose.x,b.x)
	end
end)

trial("when lowering against a boundary, use a clear in-bounds placement",function()
	local p = R.pose(2.49, 6, false, math.pi/2)
	local upper = R.pose(2.51, 6, false, math.pi/2, "a1")
	local ctx = {half="B", others={{id="a1",pose=p}}}
	local placed = R.lower(upper,p,ctx)
	expect.truthy(R.canRaise(placed,"B"))
	expect.eq(R.obstruction(placed,ctx),nil)
	expect.near(tw.rect.distance(R.kubbRect(placed),R.kubbRect(p)),0,2e-6)
end)

trial("only piece IDs can occur in a saved lowering or support removal", function()
	local session, json = tw.web.session, tw.web.json
	local s = session.new{mode="match", seed=72, start={year=2026,month=12,day=17,hour=9,min=0}}
	local d = json.decode(s:snapshot())
	local j = {loweredIds={"a1"}, lifted={"b4"}}
	d.save.game.judgment = j
	expect.truthy(tw.web.namecheck.snapshot(d).allowed)
	for _, key in ipairs{"loweredIds","lifted"} do
		local id = j[key][1]
		j[key][1] = "stray text"
		expect.eq(tw.web.namecheck.snapshot(d).allowed,false)
		j[key][1] = id
	end
end)

trial("returning a pushed-out Kubb clears the standing neighbor it displaced",function()
	for _,side in ipairs{"A","B"} do
		local m,w,target,other=pitch(side)
		local b,a=w.byId[target.id],w.byId[other.id]
		-- The result is physically clear. Only the mandatory return of
		-- the outside Kubb creates the 10 mm overlap.
		tw.body.setPose(b,2.53,5,b.hz)
		tw.body.setPose(a,2.42,5,a.hz)
		local res=W.result(w)
		M.resolve(m,res)
		local s=M.setup(m)
		w=W.new{side=side,pieces=M.worldPieces(s)}
		b,a=w.byId[target.id],w.byId[other.id]
		expect.near(b.x,2.48,1e-12)
		expect.near(res.bodies[other.id].x,2.42,1e-12)
		expect.near(a.x,2.41,2e-6)
		expect.near(a.y,5,2e-6)
		expect.eq(C.depth(a,b),0)
		expect.eq(a.toppled,false)
		expect.eq(other.where,"pitch")
		local ex=m.debris.exact[other.id]
		expect.eq(ex.x,other.pose.x)
		expect.eq(ex.y,other.pose.y)
		expect.truthy(tw.pitch.onPitch(ex.x,ex.y))
	end
end)
