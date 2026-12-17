-- A lean must persist between drills, not turn into a planted upright.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local B, W, O, R = tw.body, tw.world, tw.outcome, tw.raising
local S, J = tw.web.session, tw.web.json
local function trial(name, run)
	test("propped drill: "..name,function()
		local rounded, lean, place = B.tune.rounded, O.tune.inkastLean, R.tune.clearPlacements
		B.tune.rounded, O.tune.inkastLean, R.tune.clearPlacements = 1,1,1
		local ok,err = pcall(run)
		B.tune.rounded, O.tune.inkastLean, R.tune.clearPlacements = rounded,lean,place
		if not ok then error(err,0) end
	end)
end

-- Local z points along x at zero elevation. The lower corner just
-- touches the ground. An actual stable end has elevation +/-90 degrees.
local function tipped(id, elevation)
	local b = B.new("kubb",id)
	B.setPose(b,1,5,0,tw.quat.fromAxisAngle(0,1,0,math.rad(90-elevation)))
	b.z = -B.lowestZ(b)
	return b
end

trial("a lean on either side of 45 degrees has the same ground-end rule",function()
	for _,side in ipairs{"A","B"} do
		for _, elevation in ipairs{44.99,45.01,52,-44.99,-45.01,-52} do
			local b = tipped("a1",elevation)
			local p = O.inkastPose(side,b)
			expect.truthy(B.wouldFall(b))
			expect.eq(p.standing,false)
			expect.near(p.lean,b.r33,1e-12)
			local ctx = {half=tw.pitch.other(side)}
			local dec = R.options(p,ctx)
			expect.eq(#dec.choices,1)
			expect.eq(dec.choices[1].which, elevation>0 and 2 or 1)
			local x,y = tw.frame.point(side,dec.choices[1].pose.x,dec.choices[1].pose.y)
			-- Raise on the nominal two-corner edge (II.D.1).
			local pivot = b.hz*math.cos(math.rad(elevation))-b.hx*math.abs(b.r33)
			local sign = elevation>0 and -1 or 1
			expect.near(x,b.x+sign*(pivot+b.hx),1e-9)
			expect.near(y,b.y,1e-9)
			local flat = R.flat(p)
			local rect = R.kubbRect(p)
			expect.eq(rect.x,flat.x)
			expect.eq(rect.y,flat.y)
		end
	end
end)

trial("a flat side, a self-supporting end and a horizontal bridge are distinct",function()
	for _, elevation in ipairs{0,90,-90} do
		local b = tipped("a1",elevation)
		local p = O.inkastPose("A",b)
		expect.eq(p.standing,elevation~=0)
		expect.eq(p.lean,nil)
	end
	local b = tipped("a1",0)
	b.z = 3*b.hx
	local a = tipped("a2",0)
	local o = O.toss({bodies={a1=b,a2=a},touched={}},{{id="a2",role="field",half="B",
		x=a.x,y=a.y,qw=a.qw,qx=a.qx,qy=a.qy,qz=a.qz}},"A","a1")
	expect.eq(o.rest.onTop,"a2")
	expect.eq(o.rest.lean,nil)
end)

trial("sub-threshold shifts stay in the group without a new own-half foul",function()
	local a,b = tipped("a1",0),tipped("a2",0.3)
	b.touched=true
	local body = {id="a2",role="field",half="B",x=b.x-0.0015,y=b.y,qw=a.qw,qx=a.qx,qy=a.qy,qz=a.qz}
	local res = {bodies={a1=a,a2=b},touched={"a2"}}
	local o = O.toss(res,{body},"A","a1")
	expect.near(o.moved.a2.lean,b.r33,1e-12)
	expect.eq(o.moved.a2.x,b.x)
	expect.eq(#o.ownHalfHit,0)
	body.half="A"
	local own = O.toss(res,{body},"A","a1")
	expect.eq(own.moved.a2,nil)
	expect.eq(own.ownHalfHit[1],"a2")
end)

local function leaningSession()
	local s = S.new{mode="match",seed=7,first="A",start={year=2026,month=12,day=16,hour=9,min=0}}
	local g = s.m.game
	local b = tipped("b3",50)
	local k = g.kubbs[b.id]
	k.kind,k.pose = "field",O.inkastPose("A",b)
	tw.debris.recordExact(s.m.debris,g,{bodies={b3=b}},"A")
	return s,b
end

trial("strict restore checks the asserted ground end against the physical pose",function()
	local s,b = leaningSession()
	local snapshot = s:snapshot()
	local d = J.decode(snapshot)
	expect.eq(tw.web.shape.snapshot(d,true),nil)
	local k = d.save.game.kubbs.b3
	expect.near(k.pose.lean,b.r33,1e-12)
	k.pose.lean = -b.r33
	expect.truthy(tw.web.shape.snapshot(d,true))
	k.pose.lean = b.r33
	d.save.debris.exact.b3=nil
	expect.truthy(tw.web.shape.snapshot(d,true))
end)

trial("removing a support lets a loose Kubb fall, preserving its final attitude",function()
	local s,b = leaningSession()
	local m = s.m
	local setup = {side="A",surface="grass",pieces=O.pieces(m.game,"A"),debris={}}
	tw.debris.applyExact(m.debris,setup.pieces,"A")
	local before = W.new{pieces=setup.pieces}
	expect.near(before.byId.b3.r33,b.r33,1e-12)
	expect.near(before.byId.b3.z,b.z,1e-12)
	expect.eq(tw.match.settleStanding(m,setup),1)
	local after = W.new{pieces=setup.pieces}
	expect.eq(m.game.kubbs.b3.pose.lean,nil)
	expect.near(after.byId.b3.z,b.hx,0.0005)
	expect.truthy(not after.byId.b3.seated)
end)

trial("a home Kubb is restored clear of the fouled drill until judgment",function()
	for _, side in ipairs{"A","B"} do
		local m=tw.match.new{first=side}
		local g=m.game
		local prefix = side=="A" and "a" or "b"
		for _=1,2 do g:throwBaton{} end
		for i=1,2 do g:throwBaton{toppled={prefix..i}} end
		for _=1,2 do g:throwBaton{} end
		local home=g.kubbs[prefix.."3"]
		home.kind="field"
		home.pose=tw.frame.pose(side,R.pose(1,3.4,true))
		local s=tw.match.setup(m)
		local w=W.new{side=s.side,pieces=tw.match.worldPieces(s)}
		local b=w.byId[home.id]
		tw.body.setPose(b,0.8,3.4,b.hx,O.quatOf(R.pose(0,0,false)))
		b.touched,b.toppled=true,true
		W.addPiece(w,{id=s.kubb,kind="kubb",x=1,y=3.4,yaw=0})
		local a=w.byId[s.kubb]
		B.setPose(a,1,3.4,a.hx,O.quatOf(R.pose(0,0,false)))
		a.toppled=true
		tw.match.resolve(m,W.result(w))
		local drill=g.kubbs[s.kubb]
		expect.truthy(drill.fouled)
		expect.eq(drill.where,"pitch")
		expect.eq(g.judgment,nil)
		local nextThrow=tw.match.setup(m)
		local before=W.new{side=side,pieces=tw.match.worldPieces(nextThrow)}
		b,a=before.byId[home.id],before.byId[drill.id]
		expect.near(b.x,1,1e-12)
		expect.near(b.y,3.4,1e-12)
		expect.eq(tw.collide.depth(a,b),0)
		g:toss{rest=tw.frame.pose(side,R.pose(0,6,false))}
		expect.eq(g.judgment.rethrow,1)
		expect.eq(g.rethrowQueue[1],drill.id)
	end
end)
