-- Compare the actual session paths, including a player's exact target and ARC.
import "session/api"
import "session/check"
import "core/togo"
tw.web.session.useTune("pointer")
local A, T, P = tw.autothrow, tw.web.throw, tw.plan
local function trial(name,run)
	test("shared hand: "..name,function()
		local flat, height, shared=P.tune.flatHand,T.tune.fixedAimHeight,A.tune.sharedHand
		local timed,zero=T.tune.timedLimit,tw.drill.tune.zeroSpin
		P.tune.flatHand, T.tune.fixedAimHeight, A.tune.sharedHand = 1, true, 1
		T.tune.timedLimit,tw.drill.tune.zeroSpin=true,1
		-- Exercise both hands from the pre-4.1 baseline. Individual setups opt into presses below.
		local default = A.tune.pressHand
		A.tune.pressHand = 0
		local ok,err=pcall(run)
		A.tune.pressHand = default
		P.tune.flatHand, T.tune.fixedAimHeight, A.tune.sharedHand = flat, height, shared
		T.tune.timedLimit,tw.drill.tune.zeroSpin=timed,zero
		if not ok then error(err,0) end
	end)
end

local function toss(side)
	return {kind="toss",side=side,projectile="kubb",pieces={},lineY=0,forwardY=0,kubb="a1",surface="grass"}
end

local function king(side,opening)
	return {kind=opening and "togo" or "baton",side=side,kingShot=not opening,togo=opening,
		lineY=0,forwardY=0,surface="grass",projectile="baton",batonId="b",
		targets=opening and {} or {"king"},markerNear=opening and 2 or nil,
		pieces={{id="king",kind="king",role="king",x=0,y=4}}}
end

local function choose(setup,r,level,scale)
	if setup.togo then return tw.togo.cpuThrow(setup,r,level,scale) end
	return A.choose(setup,r,scale,level)
end

local function field(side,d)
	local y = math.max(4.15,d)
	return {kind="baton", side=side, surface="grass", lineY=0, forwardY=y-d,
		advY=y>d and y-d or nil, projectile="baton", targets={"far"}, batonId="b",
		pieces={{id="far",kind="kubb",x=1.32,y=y,role=d==8 and "base" or "field",
			half=side=="A" and "B" or "A"},{id="king",kind="king",x=0,y=4}}}
end

trial("clean computer batons use the player's actual grip, speed, line and ARC",function()
	for _,level in ipairs(P.LEVELS) do
		for _,side in ipairs{"A","B"} do
			for _,d in ipairs{1,1.5,1.8,1.999,2,2.001,3,4,6,8} do
				local setup = field(side,d)
				local a = A.choose(setup,A.rng(71),0,level)
				local s = T.new{surface="grass",scene="day"}
				T.prepare(s,setup)
				T.setTarget(s,a.plan.tx,a.plan.ty,false)
				T.setStance(s,a.x,a.y)
				T.setArc(s,a.plan.release)
				local L = T.playerLaunch(s,a.swing)
				expect.truthy(a.plan.arm)
				for _,key in ipairs{"handZ","handFwd","aimZ","back","release"} do
					expect.near(a.plan[key],s.sol[key],1e-10,level.." "..d.." "..key)
				end
				for _,key in ipairs{"loft","speed","tumble","tip","swivel","tilt"} do
					expect.near(a.launch[key],L[key],1e-10,level.." "..d.." "..key)
				end
				expect.eq(a.legal,L.legal)
			end
		end
	end
end)

trial("skill errors move the taps but leave ARC and the wrist alone",function()
	for _,level in ipairs(P.LEVELS) do
		local s = field("A",1)
		local close = A.choose(s,A.rng(42),1,level)
		expect.near(close.plan.dist,1,1e-9,level)
		expect.eq(close.tip,math.pi/2)
		expect.eq(close.tumbleRate,0)
		expect.eq(close.loftDeg,close.plan.loft)
		expect.truthy(close.swing.back~=close.plan.back and close.swing.releaseAngle~=close.plan.release)
		expect.eq(close.launch.sdSide,0)
		expect.eq(close.launch.sdLen,0)
		local far = A.choose(field("A",8),A.rng(80),1,level)
		expect.eq(far.loftDeg,far.plan.loft)
		expect.eq(far.launch.sdTurns,0)
		expect.eq(far.tumbleRate,P.launchRate(far.plan,far.speed))
		expect.truthy(far.tumbleRate>=0)
		local first = tw.togo.cpuThrow({surface="grass"},A.rng(82),level,1)
		expect.truthy(first.plan.arm)
		expect.eq(first.loftDeg,first.plan.loft)
	end
end)

trial("changing the hand preserves the CPU decision and random stream, including drills",function()
	local function draw(setup,level,flag)
		-- Each of these seeds produced a weak flick on the old hand.
		local r=A.rng(setup.kind=="toss" and 194 or 63)
		A.tune.sharedHand=flag
		local a=choose(setup,r,level,1)
		return a,r.next()
	end
	for _,level in ipairs(P.LEVELS) do
		for _,setup in ipairs{field("A",1.8),field("B",8),toss("A"),king("A"),king("B",true)} do
			local old,before=draw(setup,level,0)
			local new,after=draw(setup,level,1)
			expect.eq(before,after)
			for _,key in ipairs{"x","y","on"} do expect.eq(old[key],new[key]) end
			for _,key in ipairs{"tx","ty"} do expect.eq(old.plan[key],new.plan[key]) end
			expect.truthy(old.swing.flickFrac<1)
			expect.eq(new.swing.flickFrac,1)
			expect.eq(new.swing.shake,0)
			expect.eq(new.swing.smoothness,1)
			expect.eq(new.swing.pull,old.swing.pull)
			expect.eq(new.plan.level.meter,P.meters.standard)
			expect.eq(new.loftDeg,new.plan.loft)
			if old.drill then
				expect.eq(old.drill.spin,new.drill.spin)
				expect.eq(new.drill.scatter,0)
				expect.eq(new.drill.wobble,0)
				expect.eq(new.launch.sdSide,0)
				expect.eq(new.launch.sdLen,0)
			end
		end
	end
end)

-- Both clients submit a constant-speed stroke to the touch sampler.
local function taps(s,back,stop)
	local points={{phase="down",timed=true,x=0,y=0,t=0},
		{x=0,y=back/600,t=0.3},{x=0,y=back/600,t=0.4}}
	local n=math.ceil((back+stop)/1300*120)
	for i=1,n do
		local d=(back+stop)*i/n
		points[#points+1]={phase=i==n and "up" or nil,x=0,y=(back-d)/600,t=0.4+d/1300}
	end
	expect.eq(tw.web.touch.frame(s,points),"release")
	return T.playerLaunch(s,s.swing.result)
end

trial("real timed taps reproduce every noisy computer launch with the controls shown",function()
	for _,level in ipairs(P.LEVELS) do
		for _,side in ipairs{"A","B"} do
			for _,setup in ipairs{field(side,1),field(side,1.8),field(side,8),toss(side),king(side),king(side,true)} do
				for _,seed in ipairs{17,63,194,307} do
					local a=choose(setup,A.rng(seed),level,1)
					local watch=T.new{surface="grass",scene="day"}
					T.prepare(watch,setup)
					T.cpuBegin(watch,a)
					local c=T.controls(watch)
					local s=T.new{surface="grass",scene="day"}
					T.prepare(s,setup)
					T.setTarget(s,watch.markerX,watch.markerY,false)
					T.setStance(s,watch.playerX,watch.playerY)
					T.setArc(s,c.arc.value)
					if a.drill then
						T.setSpin(s,c.spin.value)
						expect.eq(a.drill.scatter,0)
						if level=="beginner" then expect.eq(a.drill.spin,0) end
					else
						T.setTilt(s,c.tilt.value)
						expect.eq(c.tilt.value,a.tilt)
						expect.truthy(math.abs(a.tilt)<=P.tune.tiltMaxDeg)
						expect.eq(a.tilt % P.tune.tiltTickDeg,0)
					end
					local L=taps(s,a.swing.back,a.swing.releaseAngle)
					for _,key in ipairs{"back","releaseAngle","shake","smoothness","flickFrac","cantDeg","how"} do
						expect.eq(s.swing.result[key],a.swing[key],level.." "..setup.kind.." "..key)
					end
					for _,key in ipairs{"speed","loft","swivel","tip","tilt","tumble","spin","noseDown",
						"rollLand","wobble","scatter","legal","powerV","releaseV","sideV","sdSide","sdLen","sdTurns"} do
						expect.eq(a.launch[key],L[key],level.." "..setup.kind.." "..key)
					end
				end
			end
		end
	end
end)

trial("the same early or late tap steers every human and computer throw identically",function()
	for _,level in ipairs(P.LEVELS) do
		for _,setup in ipairs{field("A",1.8),field("B",8),toss("A"),toss("B"),king("A"),king("B",true)} do
			local a=choose(setup,A.rng(2140),level,0)
			local spin=a.drill and tw.drill.plannedSpin(a.drill.spin)/P.tune.spinPerStep or 0
			expect.eq(a.launch.sdSide,0)
			expect.eq(a.launch.sdLen,0)
			if a.drill then expect.eq(a.drill.scatter,0) end
			for _,offset in ipairs{-5,5} do
				local s=T.new{surface="grass",scene="day"}
				T.prepare(s,setup)
				T.setTarget(s,a.plan.tx,a.plan.ty,false)
				T.setStance(s,a.x,a.y)
				T.setArc(s,a.plan.release)
				if a.drill then T.setSpin(s,spin) end
				-- Isolate POWER and RELEASE from the other skill errors.
				local draws,u=0,{0,0.5,0.5,0.5,0,0.5}
				local r={normal=function() draws=draws+1; return draws==1 and 1.75 or offset end,
					next=function() return table.remove(u,1) end}
				local sw=A.swing(a.plan,r,1,{})
				expect.eq(sw.shake,0)
				expect.eq(sw.flickFrac,1)
				local bot=A.release({meter=P.meters.standard,projectile=setup.projectile},
					a.plan,sw,{projectile=setup.projectile,spin=spin,setup=setup})
				local human=taps(s,sw.back,sw.releaseAngle)
				expect.eq(bot.loft,a.plan.loft)
				expect.truthy((bot.swivel-a.plan.swivel)*offset<0)
				for _,key in ipairs{"speed","loft","swivel","tip","tilt","tumble","spin","noseDown",
					"rollLand","wobble","scatter","legal","powerV","releaseV","sideV"} do
					expect.eq(bot[key],human[key],level.." "..setup.kind.." "..key)
				end
			end
		end
	end
end)

trial("a watched drill shows the intended plan and replays the actual throw on either side",function()
	local S,J=tw.web.session,tw.web.json
	for _,side in ipairs{"A","B"} do
		local s=S.new{mode="match",seed=17,first=side=="A" and "B" or "A",cpu=side,computer="pro",
			start={year=2026,month=12,day=17,hour=8,min=0}}
		-- Knock down one baseline kubb and miss the remaining opening batons.
		for i=1,6 do
			if s.setup.kind=="toss" then break end
			tw.match.resolve(s.m,{toppled=i==1 and {side=="A" and "a1" or "b1"} or {},
				kingToppled=false,touched={},bodies={}},false)
			s:advance()
		end
		expect.eq(s.setup.kind,"toss")
		expect.eq(s.frameSide,side)
		local snap=s:snapshot()
		local fast=S.restore(snap):cpuAction()
		local peer=S.restore(snap)
		local out=s:frame{dt=1/60}
		local aim,a=out.aim,s.cpuAim
		local p=a.plan
		for _,key in ipairs{"dist","release","speed","loft","swivel","back","powerLo","powerHi"} do
			expect.eq(aim.plan[key],p[key],key)
		end
		expect.eq(aim.thrower.swivel,p.swivel)
		expect.eq(aim.controls.arc.value,p.release)
		local player=T.new{surface=s.ts.surface,scene=s.ts.scene}
		T.prepare(player,s.setup)
		T.setTarget(player,p.tx,p.ty,false)
		T.setStance(player,a.x,a.y)
		T.setArc(player,p.release)
		T.setSpin(player,tw.drill.plannedSpin(a.drill.spin)/P.tune.spinPerStep)
		expect.near(aim.controls.spin.value,T.controls(player).spin.value)
		expect.near(aim.controls.arc.min,T.controls(player).arc.min)
		for i,pt in ipairs(T.arcPoints(player)) do
			expect.near(aim.arc[i].x,pt[1])
			expect.near(aim.arc[i].y,pt[2])
			expect.near(aim.arc[i].z,pt[3])
		end
		for _=1,60 do
			if out.action then break end
			out=s:frame{dt=0.1,speed=8}
		end
		local action=assert(out.action)
		expect.eq(J.encode(action),J.encode(fast))
		expect.truthy(tw.web.check.throw(peer,action).ok)
		local bad=J.decode(J.encode(action))
		bad.launch.spin=bad.launch.spin+1
		expect.eq(tw.web.check.throw(peer,bad).ok,false)
		expect.truthy(peer:apply(action).ok)
		expect.eq(peer:hash(),s:hash())
		expect.eq(S.restore(peer:snapshot()):hash(),s:hash())
	end
end)

trial("the computer cannot wind past the timed meter or plan an unreachable low diagonal",function()
	local q={projectile="baton",px=-2.5,py=-3,tx=2.5,ty=8.6,release=15,aimZ=P.aimZFor("kubb")}
	local p=A.solve(q)
	expect.eq(p.release,P.arcFloor(q,T.timedBackLimit()))
	expect.truthy(p.release>15 and p.back<175)
	for _,err in ipairs{-500,500} do
		local sw=A.swing(p,{normal=function() return err end,next=function() return 0.5 end},1,{})
		expect.truthy(sw.back>=30 and sw.back<175)
		expect.truthy(sw.releaseAngle>=1 and sw.releaseAngle<180)
	end
end)

trial("the King scales the computer's tap mistakes, independent of the meter",function()
	local function tick(deg)
		return math.floor(deg*P.tune.timedPrecision+0.5)/P.tune.timedPrecision
	end
	for _,level in ipairs(P.LEVELS) do
		-- Centre both taps and TILT initially. Add a single standard
		-- deviation to side and length and an extreme retired wrist draw.
		local r,draws=A.rng(307),{0,0,0,1,1,100}
		r.normal=function() return table.remove(draws,1) end
		local a=A.choose(king("A"),r,1,level)
		expect.eq(#draws,0)
		local _,lv,apart=A.batonHand(level)
		local scale=(apart or A.tune).kingScale[level]
		local p=a.plan
		expect.eq(a.on,"king")
		local side,length=P.nervesSd(lv,P.nervesBack(p,p.back,false),0,1,false)
		local dBack=P.backFor(P.reach(p.back)*(1+length*scale))-p.back
		expect.eq(a.swing.back,tick(tick(p.back)+dBack),level)
		expect.eq(a.swing.releaseAngle,tick(tick(p.release)-side*scale/p.level.pullPerDeg),level)
		expect.eq(a.launch.tumble,P.launchRate(p,a.launch.speed))
	end
end)

trial("the raw computer presses reproduce a person's stroke and launch", function()
	local hand = tw.web.touch
	local levels = { beginner = "easy", club = "standard", pro = "hard" }
	for _, level in ipairs(P.LEVELS) do
		for _, side in ipairs { "A", "B" } do
			for _, setup in ipairs { field(side, 1), field(side, 4.25), field(side, 8),
				toss(side), king(side), king(side, true) } do
				for _, seed in ipairs { 17, 63, 194, 307 } do
					local before, after = A.rng(seed), A.rng(seed)
					setup.pressHand = nil
					local old = choose(setup, before, level, 1)
					setup.pressHand = "level"
					local a = choose(setup, after, level, 1)
					expect.eq(before.next(), after.next())
					expect.eq(a.clock.meter, levels[level])
					expect.eq(a.plan.level.meter, P.meter(levels[level]))
					for _, k in ipairs { "on", "x", "y", "tilt" } do expect.eq(a[k], old[k], k) end
					local watch = T.new { surface = "grass", scene = "day" }
					T.prepare(watch, setup)
					T.cpuBegin(watch, a)
					local c = T.controls(watch)
					local s = T.new { surface = "grass", scene = "day", throwLevel = levels[level] }
					T.prepare(s, setup)
					T.setTarget(s, watch.markerX, watch.markerY, false)
					T.setStance(s, a.x, a.y)
					T.setArc(s, c.arc.value)
					if a.drill then T.setSpin(s, c.spin.value) else T.setTilt(s, c.tilt.value) end
					for i, attempt in ipairs(a.clock.attempts) do
						local samples = hand.handSamples(s, attempt)
						local ev = samples and hand.frame(s, samples)
						if i < #a.clock.attempts then
							expect.truthy(ev ~= "release")
							expect.near(a.clock.attempts[i+1].at, attempt.finish + 0.5)
						else
							expect.eq(ev, "release")
							expect.eq(attempt.finish, a.clock.seconds)
						end
					end
					local measured = s.swing.result
					expect.eq(measured.back, a.swing.back)
					expect.eq(measured.releaseAngle, a.swing.releaseAngle)
					local L = T.playerLaunch(s, measured)
					for _, k in ipairs { "speed", "loft", "swivel", "tip", "tilt", "tumble", "spin",
						"noseDown", "rollLand", "legal", "wobble", "scatter", "sdSide", "sdLen" } do
						expect.eq(a.launch[k], L[k], level.." "..setup.kind.." "..k)
					end
				end
			end
		end
	end
end)

trial("the computer pays for a let-down before a fresh stroke on the same aim", function()
	local s = field("A", 8)
	s.pressHand = "standard"
	local r = A.rng(17)
	local fork = r.fork
	r.fork = function(purpose)
		if purpose ~= 231223 then return fork(purpose) end
		local times = { 1000, 0, 0, -500, 0, 0 }
		return { normal = function() return table.remove(times, 1) end }
	end
	local a = A.choose(s, r, 1, "beginner")
	local clock = a.clock
	expect.eq(#clock.attempts, 3)
	expect.eq(clock.meter, "standard")
	expect.near(clock.attempts[1].finish, 175 / 90)
	expect.near(clock.attempts[2].finish, 175 / 90 + 0.5 + a.plan.back / 90)
	local clean = a.plan.back / 90 + (a.plan.back + a.plan.release) / 400
	expect.near(clock.seconds, clock.attempts[2].finish + 0.5 + clean)
	local w = T.new { surface = "grass", scene = "day" }
	T.prepare(w, s)
	T.cpuBegin(w, a)
	T.cpuFrame(w, 10)
	expect.eq(T.cpuFrame(w, 175 / 90 + 0.25), nil)
	expect.eq(w.cpuPhase, "idle")
	expect.eq(T.cpuFrame(w, clock.seconds - w.cpuT - 0.01), nil)
	expect.eq(w.cpuPhase, "swinging")
	expect.eq(T.cpuFrame(w, 0.02), "release")
end)
