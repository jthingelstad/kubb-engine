-- Compare the actual session paths, including a player's exact target and ARC.
import "session/api"
import "core/togo"
tw.web.session.useTune("pointer")
local A, T, P = tw.autothrow, tw.web.throw, tw.plan
local function trial(name,run)
	test("shared hand: "..name,function()
		local flat, height, shared=P.tune.flatHand,T.tune.fixedAimHeight,A.tune.sharedHand
		P.tune.flatHand, T.tune.fixedAimHeight, A.tune.sharedHand = 1, true, 1
		local ok,err=pcall(run)
		P.tune.flatHand, T.tune.fixedAimHeight, A.tune.sharedHand = flat, height, shared
		if not ok then error(err,0) end
	end)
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

trial("scripted errors survive the arm, vanish at a locked wrist and leave ARC alone",function()
	for _,level in ipairs(P.LEVELS) do
		local s = field("A",1)
		local close = A.choose(s,A.rng(42),1,level)
		expect.near(close.plan.dist,1,1e-9,level)
		expect.eq(close.tip,math.pi/2)
		expect.eq(close.tumbleRate,0)
		expect.eq(close.loftDeg,close.plan.loft)
		expect.truthy(close.launch.sdSide>0 and close.launch.sdLen>0)
		local far = A.choose(field("A",8),A.rng(80),1,level)
		expect.eq(far.loftDeg,far.plan.loft)
		expect.truthy(far.launch.sdTurns>0)
		expect.truthy(far.tumbleRate~=P.launchRate(far.plan,far.speed))
		expect.truthy(far.tumbleRate>=0)
		local first = tw.togo.cpuThrow({surface="grass"},A.rng(82),level,1)
		expect.truthy(first.plan.arm)
		expect.eq(first.loftDeg,first.plan.loft)
	end
end)

trial("changing the hand preserves the CPU decision and random stream, including drills",function()
	local function draw(setup,level,flag)
		local r=A.rng(2140)
		A.tune.sharedHand=flag
		local a=A.choose(setup,r,1,level)
		return a,r.next()
	end
	for _,level in ipairs(P.LEVELS) do
		for _,setup in ipairs{field("A",1.8),field("B",8),
			{kind="toss",side="A",pieces={},lineY=0,forwardY=0,kubb="a1"}} do
			local old,before=draw(setup,level,0)
			local new,after=draw(setup,level,1)
			expect.eq(before,after)
			for _,key in ipairs{"x","y","on"} do expect.eq(old[key],new[key]) end
			for _,key in ipairs{"tx","ty"} do expect.eq(old.plan[key],new.plan[key]) end
			if old.drill then expect.eq(tw.web.json.encode(old),tw.web.json.encode(new)) end
		end
	end
end)

trial("the King scales the computer's own mistakes, independent of the meter",function()
	local s={kind="baton",side="A",kingShot=true,lineY=0,forwardY=0,targets={"king"},
		pieces={{id="king",kind="king",role="king",x=0,y=4}},surface="grass"}
	for _,level in ipairs(P.LEVELS) do
		local a=A.choose(s,A.rng(307),1,level)
		local _,lv,apart=A.batonHand(level)
		local scale=(apart or A.tune).kingScale[level]
		local L=a.launch
		expect.eq(a.on,"king")
		expect.truthy(L.sdTurns>0 and L.sdSide>0 and L.sdLen>0)
		local side,length=P.nervesSd(lv,P.nervesBack(a.plan,L.back,false),a.swing.shake,1+L.over,false)
		expect.near(L.sdSide,side*scale,1e-10,level)
		expect.near(L.sdLen,length*scale,1e-10,level)
	end
end)
