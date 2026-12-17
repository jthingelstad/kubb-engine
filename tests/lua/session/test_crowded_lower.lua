-- II.D.6. Check the pitch before asking the defender for another
-- decision, then replay the remaining raises from a checkpoint.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local R,S,J = tw.raising,tw.web.session,tw.web.json
local function both(name,fn)
	test("crowded lowering: "..name,function()
		local was = R.tune.clearPlacements
		R.tune.clearPlacements = 1
		local ok,err = pcall(function()
			for _,side in ipairs{"A","B"} do fn(side) end
		end)
		R.tune.clearPlacements = was
		if not ok then error(err,0) end
	end)
end

both("a 2 mm opening is usable without disturbing the support",function(side)
	local function at(x,y) return tw.frame.pose(side,R.pose(x,6+y,false)) end
	local function fixed(x,y,hx,hy)
		local q = at(x,y)
		return {id="fixed",x=q.x,y=q.y,hx=hx,hy=hy}
	end
	local lower,upper = at(0,0),at(0,0.005)
	upper.onTop = "a1"
	-- The only open centers along the top edge are 22 to 24 mm from
	-- the middle. None of the old 32 rays crossed this interval.
	local ctx = {half=tw.pitch.other(side),others={{id="a1",pose=lower}},obstacles={
		fixed(-0.078,0,0.002,0.035),fixed(0.078,0,0.002,0.035),fixed(0,-0.039,0.074,0.003),
		fixed(-0.065,0.041,0.012,0.005),fixed(0.106,0.041,0.007,0.005)}}
	local q,moves = R.lower(upper,lower,ctx)
	local x,y = tw.frame.point(side,q.x,q.y)
	expect.near(x,0.022,1e-9)
	expect.near(y,6.07,1e-9)
	expect.eq(moves,nil)
	expect.eq(R.obstruction(q,ctx),nil)
end)

both("try each single blocker before searching combinations",function(side)
	local function at(x,y,a) return tw.frame.pose(side,R.pose(x,6+y,false,a)) end
	local lower,upper = at(0,0,0),at(0,0,math.pi/4)
	upper.onTop = "support"
	local ctx = {half=tw.pitch.other(side),others={{id="support",pose=lower}},resolve={}}
	-- The two blockers along the long sides cannot make enough room
	-- alone. Either short side works. Keep the first in pitch order.
	for i,v in ipairs{{0,0.111},{0,-0.111},{0.111,0},{-0.111,0},
			{0.111,0.151},{-0.111,0.151},{0.111,-0.151},{-0.111,-0.151}} do
		local p = at(v[1],v[2],math.pi/2)
		expect.eq(R.obstruction(p,ctx),nil)
		ctx.others[#ctx.others+1] = {id=i,pose=p}
		ctx.resolve[i] = true
	end
	local probe,depth = R.probe,0
	R.probe = function()
		local n = 0
		for _,o in ipairs(ctx.others) do if o.pose.standing then n=n+1 end end
		depth = math.max(depth,n)
	end
	local ok,q,moves = pcall(R.lower,upper,lower,ctx)
	R.probe = probe
	if not ok then error(q,0) end
	expect.eq(depth,1)
	expect.eq(#moves,1)
	expect.eq(moves[1].id,3)
	expect.eq(ctx.others[4].pose.standing,false)
	local old = ctx.others[4].pose
	ctx.others[4].pose = moves[1].pose
	expect.eq(R.obstruction(q,ctx),nil)
	expect.near(tw.rect.distance(R.kubbRect(q),R.kubbRect(lower)),0,tw.rect.eps)

	-- With both short sides fixed, the first legal sequence raises
	-- blocker 1 then 5. The caller applies moves in reverse order.
	ctx.others[4].pose = old
	ctx.resolve[3],ctx.resolve[4] = nil,nil
	local _,pair = R.lower(upper,lower,ctx)
	expect.eq(#pair,2)
	expect.eq(pair[2].id,1)
	expect.eq(pair[1].id,5)
end)

both("a surrounded support stays down while a legal blocker is raised",function(side)
	local prefix = side=="A" and "a" or "b"
	local s = S.new{mode="match",first=tw.pitch.other(side),opening="six",seed=1,
		start={year=2026,month=12,day=17,hour=9,min=0}}
	local g = s.m.game
	for i=1,6 do
		tw.match.resolve(s.m,{toppled=i<6 and {prefix..i} or {},kingToppled=false,touched={},bodies={}},false)
		s:advance()
	end
	-- Give the match physical rests in the thrower's frame. The fifth
	-- bridges the first. The other three and the sideline surround it.
	local function at(x,y,a) return R.pose(2.49+x,6+y,false,a) end
	local poses = {at(0,0),at(0,0.071),at(0,-0.071),at(-0.111,0,math.pi/2),at(0.01,0.015)}
	for i,p in ipairs(poses) do
		local w = tw.world.new{side=side,pieces=tw.match.worldPieces(s.setup)}
		local qw,qx,qy,qz = tw.outcome.quatOf(p)
		tw.world.addPiece(w,{kind="kubb",id=s.setup.kubb,x=p.x,y=p.y,z=i==5 and 0.105 or 0.035,
			qw=qw,qx=qx,qy=qy,qz=qz})
		tw.match.resolve(s.m,tw.world.result(w),false)
		s:advance()
	end
	local support,upper = g.kubbs[prefix.."1"].pose,g.kubbs[prefix.."5"].pose
	expect.eq(g.judgment.lowered,1)
	expect.eq(g.judgment.rethrow,0)
	local original = tw.frame.pose(side,poses[1])
	expect.eq(support.x,original.x)
	expect.eq(support.y,original.y)
	expect.eq(support.standing,false)
	expect.near(math.cos(upper.angle-original.angle),1,1e-12)
	expect.eq(upper.standing,false)
	expect.near(tw.rect.distance(R.kubbRect(upper),R.kubbRect(support)),0,tw.rect.eps)
	expect.eq(#g:lyingKubbs(),4)
	for _,k in ipairs(g:fieldKubbs(g.defender)) do
		expect.truthy(R.canRaise(k.pose,g.defender))
		expect.eq(R.obstruction(k.pose,g:context(g.defender,k.id)),nil)
		if k.pose.standing or k.pose==upper then expect.eq(s.m.debris.exact[k.id],nil) end
	end
	local text = s:snapshot()
	expect.eq(tw.web.shape.snapshot(J.decode(text),true),nil)
	local copy = S.restore(text)
	for _=1,4 do
		local n = s:need()
		expect.eq(n.kind,"raise")
		local a = {type="raise",kubb=n.kubb,choice=n.default}
		expect.truthy(s:apply(a).ok and copy:apply(a).ok)
		expect.eq(s:hash(),copy:hash())
	end
	expect.eq(s:need().kind,"throw")
end)
