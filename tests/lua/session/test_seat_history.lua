import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local session,throw,json = tw.web.session,tw.web.throw,tw.web.json
local W,D = tw.world,tw.debris

local function trial(label, run)
	test("base grip: "..label, function()
		local old = W.tune.seatHistory
		W.tune.seatHistory = 1
		local ok,err = pcall(run)
		W.tune.seatHistory = old
		if not ok then error(err,0) end
	end)
end

local function setup(m, side)
	local pieces = tw.outcome.pieces(m.game, side)
	D.applyExact(m.debris,pieces,side)
	return W.new{surface="grass", side=side, pieces=pieces, ground=tw.ground.build(0)}
end

trial("preserve an unplanted end, but plant a freshly raised piece",function()
	for _,side in ipairs{"A","B"} do
		local m = tw.match.new{first=side}
		local k = m.game.kubbs.b3
		local x,y = tw.frame.point(side,k.pose.x,k.pose.y)
		local w = W.new{surface="grass",side=side}
		-- A drill standing on either end did not get pressed into the grass.
		for _,inverted in ipairs{false,true} do
			local q = inverted and 0 or 1
			local b = W.launch(w,"kubb","b3",x,y,0.075,q,1-q,0,0,0,0,0,0,0,0)
			D.recordExact(m.debris,m.game,W.result(w),side)
			local other = side=="A" and "B" or "A"
			local rebuilt = setup(m,other)
			expect.eq(rebuilt.byId.b3.r33,b.r33)
			expect.truthy(not rebuilt.byId.b3.seated)
			expect.truthy(rebuilt.byId.b2.seated)
			w = W.new{surface="grass",side=side}
		end
		-- A new placement no longer matches the saved pose.
		k.pose.x = k.pose.x+0.1
		expect.truthy(setup(m,side).byId.b3.seated)
	end
end)

trial("accumulate small slides through a save, a change of ends and a put-back",function()
	local m = tw.match.new{first="A"}
	local w = setup(m,"A")
	local b = w.byId.b3
	local x = b.seatX
	for i=1,6 do
		-- Each individual shift is below the rules' 2 mm reporting threshold.
		local sign = i%2==1 and 1 or -1
		local side = sign==1 and "A" or "B"
		b.x = b.x+sign*0.0009
		W.wake(b)
		W.step(w)
		local finalX,finalY = b.x,b.y
		local res = W.result(w)
		D.recordExact(m.debris,m.game,res,side)
		m = assert(tw.save.unpack(json.decode(json.encode(tw.save.pack(m)))))
		w = setup(m,sign==1 and "B" or "A")
		b = w.byId.b3
		expect.near(b.x,-finalX,1e-10)
		expect.near(b.y,tw.pitch.length-finalY,1e-10)
		if i<6 then
			expect.truthy(b.seated)
			expect.near(b.seatX,-sign*x,1e-10)
		else expect.truthy(not b.seated) end
		if i==3 then
			local ignored = W.result(w)
			ignored.bodies.b3.seatAnchor=false
			tw.match.carryDebris(m,{kind="baton",side="B"},ignored,m.game.turn,{token="Z"})
			expect.truthy(setup(m,"A").byId.b3.seated)
		end
	end
end)

trial("toss rulings restore bases and own wood even after a small slide",function()
	local m = tw.match.new{first="A"}
	m.game.kubbs.a2.kind = "field"
	m.game.kubbs.b2.kind = "field"
	local w = setup(m,"A")
	D.recordExact(m.debris,m.game,W.result(w),"A")
	for _,id in ipairs{"a2","a3","b2","b3"} do
		local b = w.byId[id]
		b.seated,b.x = false,b.x+0.001
	end
	tw.match.carryDebris(m,{kind="toss",side="A",pieces=tw.outcome.pieces(m.game,"A")},W.result(w),m.game.turn)
	local nextWorld = setup(m,"A")
	for _,id in ipairs{"a2","a3","b3"} do
		expect.truthy(nextWorld.byId[id].seated)
		expect.near(nextWorld.byId[id].x,w.byId[id].x-0.001,1e-12)
	end
	expect.truthy(not nextWorld.byId.b2.seated)
	expect.near(nextWorld.byId.b2.x,w.byId.b2.x,1e-12)
end)

trial("an early base raised in place is a new planting",function()
	local m = tw.match.new{first="A"}
	local w = setup(m,"A")
	w.byId.b3.seated = false
	D.recordExact(m.debris,m.game,W.result(w),"A")
	expect.truthy(not setup(m,"A").byId.b3.seated)
	w.byId.b3.toppled = true
	tw.match.carryDebris(m,{kind="baton",side="A",pieces=tw.outcome.pieces(m.game,"A")},W.result(w),m.game.turn,{token="-"})
	expect.truthy(setup(m,"A").byId.b3.seated)
end)

trial("loose upright pieces keep their height and grip in practice and replay",function()
	local s = session.new{mode="practice",surface="grass"}
	local ts = s.ts
	local it = ts.items[1]
	it.seatAnchor = false
	s:setSurface("grass")
	expect.eq(ts.items[1].seatAnchor,false)
	local input = {}
	for k,v in pairs(throw.CLEAN) do input[k]=v end
	input.back,input.releaseAngle = ts.sol.back,ts.sol.release
	local L,how = throw.playerLaunch(ts,input)
	local action = s:throwAction(L,how,{back=input.back,stop=input.releaseAngle,verdicts=L})
	local actual = s:apply(action)
	expect.eq(ts.items[1].seatAnchor,false)
	local replay = session.restorePractice(s.practiceBefore)
	local got = replay:apply(action)
	expect.eq(json.encode(actual.recording),json.encode(got.recording))
	expect.eq(json.encode(ts.items),json.encode(replay.ts.items))
	local bad = json.decode(s.practiceBefore)
	bad.items[1].seatAnchor={x=0}
	expect.truthy(not pcall(session.restorePractice,json.encode(bad)))
	bad.items[1].kind,bad.items[1].seatAnchor="king",false
	expect.truthy(not pcall(session.restorePractice,json.encode(bad)))
	bad.items[1].kind,bad.items[1].toppled="kubb",true
	expect.truthy(session.restorePractice(json.encode(bad)))
	throw.setPieces(ts,{{id="k",kind="kubb",x=1,y=4,z=0.145,seatAnchor=false}})
	expect.eq(ts.items[1].z,0.145)
	local w = W.new{surface="grass",pieces=ts.items,ground=tw.ground.build(0)}
	expect.eq(w.byId.k.z,0.145)
	expect.truthy(not w.byId.k.seated)
	s:reset()
	expect.eq(ts.items[1].seatAnchor,nil)
end)

trial("saved grips must belong to a standing Kubb and reach its foot",function()
	local s = session.new{mode="match",seed=7,cpu="B",
		start={year=2026,month=12,day=16,hour=9,min=0}}
	local w = setup(s.m,"B")
	D.recordExact(s.m.debris,s.m.game,W.result(w),"B")
	local snap = s:snapshot()
	local function reject(change)
		local d = json.decode(snap)
		local exact = d.save.debris.exact
		change(exact.b3,exact)
		local ok,why = pcall(session.restore,json.encode(d),nil,{strict=true})
		expect.truthy(not ok and tostring(why):find("seat anchor",1,true))
	end
	reject(function(_,e) e.king.seatAnchor=false; e.king.z=0.25 end)
	reject(function(k) k.standing=false end)
	reject(function(k) k.seatAnchor.z=100000 end)
	reject(function(k) k.z=k.z+W.tune.seatLift+0.0001 end)
	reject(function(k) k.seatAnchor.x=k.x+W.tune.seatSlide+0.0001 end)
	reject(function(k) k.qw=2 end)
	-- The boundary itself is still held, even in the opposite frame.
	local d = json.decode(snap)
	local k = d.save.debris.exact.b3
	k.z,k.seatAnchor.y=k.z+W.tune.seatLift,k.y+W.tune.seatSlide
	expect.truthy(session.restore(json.encode(d),nil,{strict=true}))
	local king = W.addPiece(w,{kind="king",id="extra",z=0.25,seatAnchor=false})
	expect.eq(king.z,king.hz)
end)

trial("match snapshots preserve grip and reject incomplete anchors",function()
	local s = session.new{mode="match",seed=7,cpu="B",
		start={year=2026,month=12,day=16,hour=9,min=0}}
	local w = setup(s.m,"A")
	w.byId.b3.seated=false
	D.recordExact(s.m.debris,s.m.game,W.result(w),"A")
	local snap = s:snapshot()
	local restored = session.restore(snap,nil,{strict=true})
	expect.eq(restored:snapshot(),snap)
	expect.truthy(not setup(restored.m,"B").byId.b3.seated)
	local d = json.decode(snap)
	d.save.debris.exact.b3.seatAnchor={x=0,y=0}
	expect.truthy(not pcall(session.restore,json.encode(d)))
end)
