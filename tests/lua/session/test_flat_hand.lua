import "session/api"
import "session/session"
import "session/check"
tw.web.session.useTune("pointer")
local P, T = tw.plan, tw.web.throw
local function trial(title,run)
	test("short hand: "..title,function()
		local hand,shape = P.tune.flatHand,tw.body.tune.rounded
		P.tune.flatHand,tw.body.tune.rounded = 1,1
		local ok,err = pcall(run)
		P.tune.flatHand,tw.body.tune.rounded = hand,shape
		if not ok then error(err,0) end
	end)
end

local function solve(d, arc, target, meter)
	return P.solve({ px=0,py=0,tx=0,ty=d,meter=P.meter(meter),surface="grass",
		aimZ=P.aimZFor(target),release=arc or P.arcFor("baton",d) },{})
end

local function launch(s,power,offset)
	return P.launch(s,{back=power or s.back,releaseAngle=s.release+(offset or 0),
		flickFrac=1,pull=1,smoothness=1,how="stopped"},{arcOnly=true},{})
end

trial("a blast is level through impact at any power, tap and meter",function()
	for _,level in ipairs{"easy","standard","hard"} do
		local s=solve(1,nil,"kubb",level)
		local touch=solve(1,45,"kubb",level)
		expect.truthy(touch.loft>s.loft and touch.speed<s.speed)
		for _,power in ipairs{s.back-15,s.back,s.back+15} do
			local early,late=launch(s,power,-5),launch(s,power,5)
			expect.truthy(early.swivel>late.swivel)
			for _,L in ipairs{early,late} do
				expect.near(L.tip,math.pi/2,1e-12)
				expect.eq(L.tumble,0)
				expect.eq(L.loft,s.loft)
			end
		end
	end
end)

trial("checking a weak throw at the wrist cannot spin the baton backwards",function()
	for _,d in ipairs{1,1.1,1.35,1.8,1.999,2,2.001,4,8} do
		for _,arc in ipairs{false,45,89,90,135} do
			local s=solve(d,arc,"kubb","standard")
			for _,power in ipairs{35,50,s.back} do
				local L=launch(s,power)
				expect.truthy(L.tumble>=P.tune.tumbleMin,"backspin at "..d.." m, "..L.tumble)
				expect.eq(L.tumble,P.launchRate(s,L.speed))
			end
		end
	end
end)

trial("ARC never adds a half-turn at a fixed stance and target",function()
	-- The old selector changed branches wherever the requested lean
	-- plus turns per metre crossed a multiple of 180 degrees.
	for _,d in ipairs{1,1.2,1.5,1.8,1.999,2,2.001,2.5,3,3.6,3.75,4,5,6,6.7,7.1,8,9} do
		local boundary=(-360*P.tune.squareTurnsPerM*math.max(d,tw.flight.tune.nearM))%180
		for _,arc in ipairs{90,boundary} do
			if arc>0 and arc<P.tune.releaseMaxDeg then
				for _,target in ipairs{"kubb","king",false} do
					local a=solve(d,arc-0.001,target or nil)
					local b=solve(d,arc+0.001,target or nil)
					for _,power in ipairs{false,100} do
						local l,r=launch(a,power),launch(b,power)
						for _,key in ipairs{"tip","loft","speed","tumble"} do
							expect.near(l[key],r[key],0.01,tostring(d).." m at ARC "..arc.." "..key)
						end
					end
				end
			end
		end
	end
end)

trial("neither the old turn switch nor the hand joins jump in two millimetres",function()
	for _,target in ipairs{"kubb","king",false} do
		for _,arc in ipairs{false,1,6,8,15,45,90,135,165} do
			for _,d in ipairs{0.97,P.tune.flatUntil,1.5,1.808,tw.flight.tune.nearM} do
				local a,b = solve(d-0.001,arc,target or nil),solve(d+0.001,arc,target or nil)
				for _,back in ipairs{false,100} do
					local l,r=launch(a,back),launch(b,back)
					for k,epsilon in pairs{tip=0.02,loft=0.08,speed=0.06,tumble=0.10} do
						expect.near(l[k],r[k],epsilon,table.concat({tostring(target),tostring(arc),d,k},"/"))
					end
				end
			end
		end
	end
end)

trial("one metre reaches wood before ground in both frames",function()
	for _,side in ipairs{"A","B"} do
		for _,offset in ipairs{-0.03,0,0.03} do
			local s=T.new{surface="grass"}
			T.prepare(s,{side=side,lineY=0,forwardY=3.15,advY=3.15,projectile="baton",
				batonId="b",targets={"k"},pieces={{kind="kubb",id="k",x=1.32,y=4.15,half="B",role="field"}}})
			T.setTarget(s,1.32+offset,4.15,false)
			T.setStance(s,1.32,3.15)
			local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
				flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
			local _,result=T.fire(s,L,how)
			expect.eq(result.firstContact.with,"k")
			expect.eq(result.completion,"rest")
			expect.truthy(result.bodies.k.toppled)
		end
	end
end)

trial("even at point blank the real baton travels before first contact",function()
	local b,k=tw.body.kinds.baton,tw.body.kinds.kubb
	for _,side in ipairs{"A","B"} do
		for _,d in ipairs{0.20,0.25,0.35,0.45,0.50} do
			local s=T.new{surface="grass"}
			local line=4.15-d
			T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
				batonId="b",targets={"k"},pieces={{kind="kubb",id="k",x=1.32,y=4.15,half="B",role="field"}}})
			T.setTarget(s,1.32,4.15,false)
			T.setStance(s,1.32,line)
			local gap=d-s.sol.handFwd-b.length/2-k.hx
			expect.truthy(gap>=0.1-1e-9,"gap at "..d.." m was "..gap)
			local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
				flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
			local _,r=T.fire(s,L,how)
			expect.eq(r.firstContact.with,"k")
			expect.near(L.speed,tw.flight.tune.nearDriveSpeed,1e-4)
			expect.near(r.firstContact.t,gap/(L.speed*math.cos(math.rad(L.loft))),0.003)
			expect.eq(r.completion,"rest")
		end
	end
end)

trial("aiming through a row does not start a throw in the front Kubb",function()
	for _,side in ipairs{"A","B"} do
		for _,line in ipairs{3.8,3.9,3.99} do
			local pieces,ids={},{}
			for i=1,5 do
				ids[i]="k"..i
				pieces[i]={kind="kubb",id=ids[i],x=1.32,y=4.15+(i-1)*0.08,
					half=side=="A" and "B" or "A",role="field"}
			end
			for _,index in ipairs{1,3,5} do
				local s=T.new{surface="grass"}
				T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
					batonId="b",targets=ids,pieces=pieces})
				T.setTarget(s,1.32,pieces[index].y,false)
				T.setStance(s,1.32,line)
				expect.eq(s.markerY,pieces[index].y)
				local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
					flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
				-- Measure the clear flight explicitly, including when aiming
				-- above the first block at the far end of the row.
				local gap=pieces[1].y-tw.body.kinds.kubb.hy
					-(s.playerY+s.sol.handFwd+tw.body.kinds.baton.length/2)
				expect.near(gap,0.26,1e-9)
				local _,r=T.fire(s,L,how)
				expect.truthy(r.firstContact.t>=gap/L.speed-0.001,"early contact aiming at "..ids[index])
				expect.eq(r.completion,"rest")
				if line==3.9 and index==5 then
					-- The level shaft grazes k1 as the lip reaches k2. In the
					-- ordinary step only k2 retains pressure. Refining the
					-- interval resolves k1 first, less than 0.2 ms apart.
					expect.eq(r.firstContact.with,"k2")
					expect.near(r.firstContact.z,2*tw.body.kinds.kubb.hz,0.001)
					local t=tw.world.tune
					local dt=t.dt
					t.dt=dt/8
					local ok,rec,fine=pcall(T.fire,s,L,how)
					t.dt=dt
					if not ok then error(rec,0) end
					expect.eq(fine.firstContact.with,"k1")
					expect.near(fine.firstContact.t,r.firstContact.t,0.0002)
					expect.eq(fine.completion,"rest")
				else
					expect.eq(r.firstContact.with,"k1")
				end
			end
		end
	end
end)

trial("a retracted hand must pass our own line Kubb after release",function()
	for _,side in ipairs{"A","B"} do
		local x=side=="A" and 1.32 or -1.32
		local other=side=="A" and "B" or "A"
		for _,line in ipairs{3.8,3.9,3.99} do
			for _,aim in ipairs{4.15,4.31,4.85} do
				local s=T.new{surface="grass"}
				s.kingGuard=true
				T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
					batonId="b",targets={"k1","k2","k3"},pieces={
						{kind="kubb",id="own",x=x,y=line,half=side,role="field"},
						{kind="kubb",id="k1",x=x,y=4.15,half=other,role="field"},
						{kind="kubb",id="k2",x=x,y=4.23,half=other,role="field"},
						{kind="kubb",id="k3",x=x,y=math.max(aim,4.31),half=other,role="field"},
					}})
				T.setTarget(s,x,aim,false)
				T.freeStance(s)
				expect.eq(s.markerX,x)
				expect.eq(s.markerY,aim)
				-- A longer throw clears the line without the step.
				expect.near(math.abs(s.playerX),aim==4.85 and 1.32 or 0.82,1e-8)
				local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
					flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
				local _,r=T.fire(s,L,how)
				local hit=r.firstContact.with
				expect.truthy(hit=="k1" or hit=="k2" or hit=="k3","hit "..tostring(hit))
				expect.eq(r.completion,"rest")
				T.setStance(s,x,line)
				expect.eq(s.playerX,x)
			end
		end
	end
end)

trial("a blocked inward step cannot leave the baton inside our line Kubb",function()
	for _,side in ipairs{"A","B"} do
		local sign=side=="A" and 1 or -1
		local other=side=="A" and "B" or "A"
		-- The first inward step crosses the King's line. In the second
		-- case even the target lies inside the warning radius. The third
		-- throw starts clear with its centre 5 mm ahead of the line, but
		-- the trailing end would hit the rotated corner on the way down.
		for _,case in ipairs{{0.30,3.9,4.15,0,0.80},{0.13,3.9,4.15,0,0.63},
			{1.32,3.7,4.28,0.060,0.82},{1.32,3.7,4.28,0.080,1.32}} do
			local x,line,y,offset,want=table.unpack(case)
			local s=T.new{surface="grass"}
			s.kingGuard=true
			T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
				batonId="b",targets={"k"},pieces={
					{kind="kubb",id="own",x=sign*(x+offset),y=line,half=side,role="field",
						qw=math.cos(math.pi/8),qx=0,qy=0,qz=sign*math.sin(math.pi/8)},
					{kind="king",id="king",x=0,y=4},
					{kind="kubb",id="k",x=sign*x,y=y,half=other,role="field"}
				}})
			T.setTarget(s,sign*x,y,false)
			T.freeStance(s)
			expect.near(s.playerX,sign*want,1e-9)
			expect.eq(s.playerY,line)
			expect.eq(s.markerX,sign*x)
			expect.eq(s.markerY,y)
			expect.eq(T.kingInLine(s),x==0.13)
			local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
				flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
			local _,r=T.fire(s,L,how)
			expect.eq(r.firstContact.with,"k")
			expect.truthy(r.firstContact.t>0)
			expect.eq(r.completion,"rest")
			T.setStance(s,sign*x,line)
			expect.eq(s.playerX,sign*x)
		end
	end
end)

trial("changing grip leaves the blast line at the same height",function()
	local b,k=tw.body.kinds.baton,tw.body.kinds.kubb
	local high=2*k.hz-b.rim
	local usual=2*k.hz*P.tune.squareMidShare
	for _,d in ipairs{1,1.1,1.25,1.5,1.75,1.8,1.999,2} do
		local s=solve(d,nil,"kubb")
		expect.near(s.aimZ,high,1e-8,d.." m height")
		expect.near(s.speed,tw.flight.tune.nearDriveSpeed,0.1,d.." m pace")
	end
	local last=high
	for n=201,300 do
		local s=solve(n/100,nil,"kubb")
		expect.truthy(s.aimZ<=last+1e-8 and s.aimZ>=usual-1e-8)
		expect.truthy(last-s.aimZ<0.001)
		last=s.aimZ
	end
	expect.near(last,usual,1e-8)
	expect.near(solve(2,nil,"king").aimZ,2*tw.body.kinds.king.hz*P.tune.squareMidShare,1e-8)
end)

trial("the leading end meets the face throughout the arm transition",function()
	-- A wood-first check alone also accepts a glancing touch above the top.
	-- Test the contact on the actual piece, without requiring a score.
	local k=tw.body.kinds.kubb
	for _,side in ipairs{"A","B"} do
		for _,d in ipairs{1,1.1,1.25,1.5,1.75,1.8,1.999,2.001} do
			for _,arc in ipairs{false,45} do
				local s=T.new{surface="grass"}
				local line=4.15-d
				T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
					batonId="b",targets={"k"},pieces={{kind="kubb",id="k",x=1.32,y=4.15,half="B",role="field"}}})
				T.setTarget(s,1.32,4.15,false)
				T.setStance(s,1.32,line)
				if arc then T.setArc(s,arc) end
				local L,how=T.playerLaunch(s,{back=s.sol.back,releaseAngle=s.sol.release,
					flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
				if not arc then expect.near(L.speed,tw.flight.tune.nearDriveSpeed,0.1) end
				local _,r=T.fire(s,L,how)
				expect.eq(r.firstContact.with,"k")
				expect.truthy(r.firstHit.z>k.hz and r.firstHit.z<2*k.hz-k.endRadius)
				expect.eq(r.completion,"rest")
			end
		end
	end
end)

trial("the default keeps the low hand through two metres without adding power",function()
	local ft=tw.flight.tune
	local low=solve(P.tune.flatUntil,nil,"kubb").handZ
	local last=low
	for cm=111,300 do
		local d=cm/100
		local p=solve(d,nil,"kubb")
		local touch=solve(d,45,"kubb")
		expect.near(p.handZ,touch.handZ,1e-10,"ARC moved the hand")
		expect.near(touch.loft,P.loftFor(45)*p.loftShare,1e-10,"ARC lost control of loft")
		expect.truthy(p.handZ>=last-1e-8 and p.handZ-last<0.006)
		last=p.handZ
		if cm<=200 then
			expect.near(p.handZ,low,1e-8)
			expect.near(p.speed,ft.nearDriveSpeed,0.1)
			expect.truthy(touch.loft>p.loft and touch.speed<p.speed)
			expect.near(P.wrapArrival(p.arrival),0,1e-8)
		end
	end
	expect.near(last,ft.handHeight,1e-8)
end)

trial("a low grip clears an own line Kubb with manual or automatic feet",function()
	for _,side in ipairs{"A","B"} do
		local sign=side=="A" and 1 or -1
		local x,line=sign*1.32,2.75
		local other=side=="A" and "B" or "A"
		for _,c in ipairs{{1.5,0,0},{1.8,0,0},{2,0.08,-20},{2.001,0,0},{2.1,-0.08,20}} do
			local d,dx,tilt=table.unpack(c)
			local s=T.new{surface="grass"}
			s.kingGuard=true
			T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
				batonId="b",targets={"k"},pieces={
					{id="own",kind="kubb",role="field",half=side,x=x+sign*dx,y=line},
					{id="k",kind="kubb",role="field",half=other,x=x,y=line+d},
				}})
			T.setTarget(s,x,line+d,false)
			T.freeStance(s)
			local auto=s.playerX
			T.setTilt(s,sign*tilt)
			expect.eq(s.playerX,auto)
			-- A clear automatic stance must not need a step. An explicit
			-- stance on this line must be physically possible too.
			expect.eq(auto,x)
			T.setStance(s,x,line)
			local p=s.sol
			local L,how=T.playerLaunch(s,{back=p.back,releaseAngle=p.release,
				flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
			local _,r=T.fire(s,L,how)
			expect.eq(r.firstContact.with,"k")
			expect.truthy(r.firstContact.t>0)
			expect.eq(r.completion,"rest")
		end
	end
end)

trial("the recorded cant can only tilt a turning baton on the advantage line",function()
	local session,check = tw.web.session,tw.web.check
	local function at(d,role)
		local s = session.new{mode="match",seed=7,cpu="B",
			start={year=2026,month=12,day=16,hour=9,min=0}}
		local setup = s.setup
		setup.forwardY,setup.advY = 4.15-d,4.15-d
		setup.targets = {"k"}
		setup.pieces = {{id="k",kind="kubb",role=role,half="B",x=1.32,y=4.15}}
		T.prepare(s.ts,setup)
		s:setStance(1.32,setup.forwardY)
		s:setTarget(1.32,4.15,false)
		s:setTilt(20)
		return s
	end
	-- On a high arc a rotating grip can also deliver zero rotation.
	-- Extra power can start the turn again.
	for _,c in ipairs{{1,false,0,true},{1.5,false,0,false},
		{1.5,90,-5,true},{1.5,90,0,true},{1.5,90,5,false}} do
		local d,arc,power,straight=table.unpack(c)
		local s=at(d,"field")
		if arc then s:setArc(arc) end
		local p=s.ts.sol
		local back=p.back+power
		local L,how=T.playerLaunch(s.ts,{back=back,releaseAngle=p.release,flickFrac=1,
			smoothness=1,pull=1,how="stopped",cantDeg=11})
		expect.eq(L.tilt,31)
		expect.eq(L.tumble==0,straight)
		expect.eq(L.legal,straight)
		expect.eq(s:aimView().plan.flatBaton,d==1 or arc==90)
		local a=s:throwAction(L,how,{back=back,stop=p.release,input="touch",cant=L.cant,verdicts=L})
		local peer=at(d,"field")
		local r=check.throw(peer,a)
		expect.truthy(r.ok,tostring(r.why))
		if straight then
			expect.eq(check.throw(at(d,"base"),a).ok,false)
			local setup=peer.setup
			setup.forwardY=setup.lineY
			expect.eq(P.batonLegal(p,L,setup),false)
			a.swing.cant=2
			expect.eq(check.throw(peer,a).ok,false)
			a.swing.cant=L.cant
			-- Within the usual real-number tolerance, but enough to
			-- change the contact frame and turn a legal throw into a foul.
			a.launch.legal=false
			a.launch.tumble=1e-8
			expect.eq(check.throw(peer,a).ok,false)
			a.launch.tumble=0
			a.launch.tip=L.tip+1e-9
			expect.eq(check.throw(peer,a).ok,false)
			a.launch.tip=L.tip
			a.launch.legal=true
			if d==1.5 and arc==90 and power==0 then
				-- Here a full flick is just below the threshold for
				-- rotation. A tiny overspeed cannot change the ruling.
				local speed=a.launch.speed
				a.launch.speed=p.speed+1e-10
				a.launch.tumble=P.launchRate(p,a.launch.speed)
				a.launch.legal=false
				expect.truthy(a.launch.tumble>0)
				expect.eq(check.throw(peer,a).ok,false,"impossible flick at the turn threshold")
				a.launch.speed,a.launch.tumble,a.launch.legal=speed,0,true
			end
		end
		a.launch.legal=not a.launch.legal
		expect.eq(check.throw(peer,a).ok,false)
	end
	-- Conversely a minimum flick can just start the turn. Lowering its
	-- speed by less than a normal range check's tolerance must not
	-- turn a helicopter into a straight throw.
	local s=at(1.2,"field")
	s:setArc(165)
	local p=s.ts.sol
	-- Invert the minimum flick and the part of the power error outside
	-- the bar. Start just past the rotation threshold at this height.
	local back=P.backForSpeed(p.speed/tw.swing.tune.minFlickFrac)
		+p.level.powerHalf*(1-p.level.inGain)+1e-8
	local L,how=T.playerLaunch(s.ts,{back=back,releaseAngle=p.release,
		flickFrac=tw.swing.tune.minFlickFrac,smoothness=1,pull=1,how="stopped",cantDeg=11})
	local a=s:throwAction(L,how,{back=back,stop=p.release,input="touch",cant=L.cant,verdicts=L})
	local peer=at(1.2,"field")
	expect.truthy(L.tumble>0 and not L.legal)
	expect.truthy(check.throw(peer,a).ok)
	a.launch.speed,a.launch.tumble,a.launch.legal=p.speed,0,true
	expect.eq(check.throw(peer,a).ok,false,"a flick below minimum cannot cancel the turn")
end)

-- The clients both submit a timed touch stroke. Check its wire form
-- against a fresh match with the same line, including the transition.
trial("timed release validates and altered launch fields are rejected",function()
	local session,json,check = tw.web.session,tw.web.json,tw.web.check
	local function at(d)
		local s = session.new{mode="match",seed=7,cpu="B",maxTurns=4,
			start={year=2026,month=12,day=16,hour=9,min=0},
			teams={A={name="Ada",players={{name="Ada",level="club",key="m1"}}},
				B={name="Computer",players={{name="Computer"}}}}}
		s.setup.forwardY,s.ts.forwardY = 4.6,4.6
		s:setStance(0,4.6)
		s:setTarget(0,4.6+d,false)
		return s
	end
	for _,case in ipairs{{0.25},{0.35},{1},{1.1},{1.35},{1.75},{1.999},{2.001},
		{1.5,89.99},{1.5,90},{1.8,90.01},{1.999,135},{2.001,165}} do
		local d,arc = case[1],case[2]
		local s = at(d)
		if arc then s:setArc(arc) end
		local p = s:aimView().plan
		local back,stop = (p.powerLo+p.powerHi)/2, p.release
		if arc then expect.near(stop,arc,1e-6) end
		local points = {{phase="down",timed=true,x=0,y=0,t=0},
			{x=0,y=back/600,t=0.3},{x=0,y=back/600,t=0.4}}
		local n = math.max(2,math.ceil((back+stop)/1300*120))
		for i=1,n do
			local angle=(back+stop)*i/n
			points[#points+1]={phase=i==n and "up" or nil,x=0,y=(back-angle)/600,t=0.4+angle/1300}
		end
		local a=assert(s:frame{touch=points}.action)
		local wire=json.encode(a)
		local r=check.throw(at(d),json.decode(wire))
		expect.truthy(r.ok,d.." m "..tostring(r.why))
		for _,key in ipairs{"tip","tumble","loft"} do
			local bad=json.decode(wire)
			bad.launch[key]=bad.launch[key]+0.1
			expect.eq(check.throw(at(d),bad).ok,false,"modified "..key)
		end
	end
end)
