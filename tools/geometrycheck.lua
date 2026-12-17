-- Session-level probe for web and Apple. Do not import a client vendor.
local loaded = {}
function import(name)
    if not loaded[name] then loaded[name] = true; assert(loadfile(name .. ".lua"))() end
end
import "core/match"
import "session/api"
-- Apply the local build's profile after the host tune. Keep the legacy
-- terrain fixtures on their original core tunes for isolation.
local model = assert(arg[2], "specify control, rounded or development")
local mode = assert(arg[3], "specify a probe")
local heldOut = arg[4] == "--held-out"
local legacyMasses = arg[4] == "--legacy-masses"
local paired = arg[4] == "--paired"
local hundred = arg[4] == "--hundred" and mode == "rulings"
assert(not arg[5] and (not arg[4] or (heldOut and mode == "drops") or
    hundred or (paired and mode == "matches") or
    (legacyMasses and mode == "sweep" and model == "development")), "unexpected probe flags")
if mode ~= "terrain" or model == "development" then tw.web.session.useTune(arg[1]) end
if model == "development" then
    assert(mode ~= "flat" and mode ~= "groups", "use sweep or player for the development hand")
    assert(tw.body.tune.rounded == 1 and tw.world.tune.blockPatch == 1)
    if legacyMasses then
        tw.body.tune.realWeights=1
        tw.tune.faithfulplan.refreshDrag()
    end
    for _,kind in ipairs{"kubb","baton","king"} do
        local piece=tw.body.kinds[kind]
        local mass=tw.body.massOf(kind,piece)
        if legacyMasses then
            assert(mass==tw.piece.legacy.weights[kind] and mass~=piece.mass)
        else
            assert(mass==piece.mass and piece.minMass<=mass and mass<=piece.maxMass)
        end
        assert(tw.flight.tune.dragK[kind]==tw.tune.faithfulplan.dragFor(kind))
    end
else
    assert(model == "control" or model == "rounded")
    tw.body.tune.rounded = model == "rounded" and 1 or 0
    tw.body.tune.bevel = model == "control" and 1 or 0
end
if mode == "terrain" then
    import "tests/fixtures/terrain-rest"
    print("All six Beach and Mars fixtures settled naturally.")
    return
end
local T,W,body,M,A = tw.web.throw,tw.world,tw.body,tw.match,tw.autothrow
if mode=="rulings" then
    -- These matches reached the world deadline after a put-back (12)
    -- and a Kubb lowered off two supports (17, 72). Also check a
    -- propped drill (35) and a hit in the thrower's half (95).
    -- Check final worlds,
    -- including the throws AFTER the ruling, without changing the moves.
    local session=tw.web.session
    local item, step, worlds, deadlines, restores=0,0,0,0,0
    -- Check the starting solids before the projectile can mask a
    -- placement error. Log maximum penetration in micrometres.
    local launch, result = W.launch, W.result
    local worst = 0
    W.launch=function(w,...)
        for i,a in ipairs(w.bodies) do
            for j=i+1,#w.bodies do
                local b=w.bodies[j]
                if not (a.static and b.static) then
                    local depth=tw.collide.depth(a,b)
                    if depth>worst then worst=depth end
                end
            end
        end
        return launch(w,...)
    end
    W.result=function(w,...)
        worlds=worlds+1
        if W.completion(w)~="rest" then
            print("unfinished",item,step,w.time,w.projectile and w.projectile.id)
            deadlines=deadlines+1
        end
        return result(w,...)
    end
    for i=1,100 do
        if hundred or i==12 or i==17 or i==35 or i==72 or i==95 then
            item,step=i,0
            local s=session.new{mode="match",seed=20261215+i,first=i%2==0 and "B" or "A",
                cpu="both",computer="pro",surface="grass",scene="day",raising="auto",maxTurns=40,
                start=tw.notation.addMinutes({year=2026,month=11,day=20,hour=9,min=0},41*(i-1))}
            while s:need().kind~="over" do
                step=step+1
                assert(step<=1500,"match did not finish")
                local g=s.m.game
                local before=g.judgment
                local action=s:cpuAction()
                local applied=s:apply(action)
                assert(applied.ok~=false,applied.why)
                local j=g.judgment
                local restore=j and j~=before and (j.lowered>0 or #j.lifted>0)
                for _,k in ipairs(g:onPitch()) do if k.pose.lean then restore=true end end
                if restore then
                    local snap=s:snapshot()
                    local copy=session.restore(snap,nil,{strict=true,names="check"})
                    assert(copy:snapshot()==snap,"restore after judgment "..i.."/"..step)
                    restores=restores+1
                end
            end
            print(i,s.m.game.turn,step,s:hash(),worlds,deadlines,restores,math.floor(worst*1e6+0.5))
        end
    end
    assert(deadlines==0,"unfinished worlds")
    if model=="development" then assert(worst < 2*W.tune.slop,"overlap between throws") end
    return
end
if mode=="resume" then
    -- Check each transition from cold storage, including the first
    -- action after a player raises or replaces a piece. Pass the
    -- same serialized input to both sessions before comparing results.
    import "tests/lua/session/helpers"
    local session,json=tw.web.session,tw.web.json
    for _,seed in ipairs{739,991} do
        local s=session.new{mode="match",seed=seed,teams=matchTeams(1,2),
            first=seed==739 and "A" or "B",raising="hand",wind="light",maxTurns=10,
            start={year=2026,month=12,day=16,hour=10,min=42}}
        local rng=A.rng(500+seed)
        local step,toss=0,0
        while s:need().kind~="over" do
            step=step+1
            assert(step<400,"match did not finish")
            local snap=s:snapshot()
            local replay=session.restore(snap,nil,{strict=true})
            assert(replay:snapshot()==snap,"snapshot "..step)
            local n=s:need()
            local action
            if n.kind=="throw" then
                local drill=n.setup.kind=="toss"
                if drill then toss=toss+1 end
                action=scriptedAction(s,rng,drill and 4/A.tune.drillScale or 1)
            elseif n.kind=="raise" then action={type="raise",choice=#n.choices}
            elseif n.kind=="punish" then action={type="punish",x=n.cursor.x,y=n.cursor.y}
            else error(n.kind) end
            local wire=json.encode(action)
            local actual=s:apply(json.decode(wire))
            local copy=replay:apply(json.decode(wire))
            assert(actual.ok~=false and copy.ok~=false)
            assert(s:snapshot()==replay:snapshot(),"resume "..step)
            assert(json.encode(actual.recording)==json.encode(copy.recording),"recording "..step)
            print(seed,step,toss,n.kind,s:hash(),#snap)
        end
    end
    return
end
local function prepare(side, mm, layout, dx, dy, arc, snap, ground)
    local line = 4.15 - mm / 1000
    local s = T.new {surface="grass",ground=ground}
    local ids, pieces = {}, {}
    local other = side=="A" and "B" or "A"
    for i, pair in ipairs(layout) do
        ids[i] = "k"..i
        pieces[i] = {id=ids[i], kind="kubb", half=other, role="field",
            x=1.32+pair[1]/1000, y=4.15+pair[2]/1000}
    end
    pieces[#pieces+1] = {id="king", kind="king", x=0, y=4}
    pieces[#pieces+1] = {id="own", kind="kubb", half=side, role="field", x=-1.3, y=line}
    T.prepare(s, {side=side, lineY=0, forwardY=line, advY=line, projectile="baton",
        pieces=pieces, targets=ids, batonId="b"})
    T.setTarget(s, 1.32+dx/1000, 4.15+dy/1000, snap)
    T.setStance(s, 1.32, line)
    if arc ~= 0 then T.setArc(s, arc) end
    if not snap then
        assert(math.abs(s.markerX-1.32-dx/1000)<1e-8 and math.abs(s.markerY-4.15-dy/1000)<1e-8)
    end
    return s, ids
end

local function launch(s, back, offset)
    return T.playerLaunch(s, {back=back, releaseAngle=s.sol.release+offset, flickFrac=1,
        smoothness=1, shake=0, pull=1, how="stopped"})
end
local single={{0,0}}
local layouts = {
    {"single",single},
    {"touch",{{0,0},{0,70},{0,140},{0,210},{0,280}}},
    {"packed",{{0,0},{0,80},{0,160},{0,240},{0,320}}},
    {"gaps",{{0,0},{0,110},{0,220},{0,330},{0,440}}},
    {"triangle",{{0,0},{-43,90},{43,90}}},
    {"fan",{{0,0},{-50,95},{50,95},{0,190}}},
    {"stagger",{{0,0},{17,97},{-13,196},{10,295},{-11,394},{4,493}}},
    {"pairs",{{-40,0},{40,0},{-40,92},{40,92},{-40,184},{40,184}}}
}
local function measure(side,mm,layout,dx,arc,ground,tick)
    local s,ids=prepare(side,mm,layout[2],dx,0,arc,false,ground)
    -- Keep the exact analytic power as a control. A touch throw can
    -- only send a whole tick. Isolate power from pitch and release.
    local back=s.sol.back
    if tick then
        local units=tw.tune.touch.precision
        back=(math.floor(back*units+0.5)+tick)/units
    end
    local L,how=launch(s,back,0)
    local blast=mode=="player" or ((mode=="sweep" or mode=="ticks" or mode=="contacts") and mm==1000)
    if mode == "flat" then
        assert(L.tumble==0 and not L.tip and s.sol.handTip==math.pi/2)
    end
    if mode=="player" then
        assert(math.abs(L.tip-math.pi/2)<1e-9 and L.tumble==0)
    end
    local step,peaks=W.step,{}
    local seen
    local rise=0
    local peakTilt,firstTime,impulse=0,nil,0
    local function sample(w)
        for i,id in ipairs(ids) do
            local energy=body.kinetic(w.byId[id])
            assert(energy>=0 and energy<math.huge)
            peaks[i]=math.max(peaks[i] or 0, math.floor(energy*1000+0.5))
        end
    end
    W.step=function(w)
        -- A second Kubb can be struck before the next full step.
        -- Also sample after each substep with a pair contact, preserving
        -- the session listener and its recording of the original impulses.
        if w~=seen then
            seen=w
            local listener=w.onContact
            w.onContact=function(time,a,b,peak,net)
                if b then sample(w) end
                if mode=="drive" and a==w.projectile and b==w.byId.k1 and net>0 then
                    firstTime=firstTime or time
                    if time==firstTime then impulse=impulse+net end
                end
                if listener then listener(time,a,b,peak,net) end
            end
        end
        -- onContact observes the body after the solver. A collision can
        -- already have turned the baton. Check every incoming pose instead.
        if blast and not w.firstContact then
            local b=w.projectile
            assert(math.abs(b.r33)<1e-9,"baton turned before contact")
            assert(math.abs(b.r13*math.sin(L.swivel)+b.r23*math.cos(L.swivel)-1)<1e-9,
                "baton left the line before contact")
        end
        local before=W.energy(w)
        local done=step(w)
        if w.firstContact then rise=math.max(rise,W.energy(w)-before) end
        if mode=="drive" then
            local k=w.byId.k1
            peakTilt=math.max(peakTilt,math.deg(math.atan(k.r23,k.r33)))
        end
        sample(w)
        return done
    end
    local ok,rec,res=pcall(T.fire,s,L,how)
    W.step=step
    assert(ok,rec)
    if blast then
        assert(res.firstContact.with:match("^k%d+$"),"expected field wood first")
    end
    assert(L.legal and res.completion=="rest" and not res.kingToppled)
    if mode=="contacts" then
        local case=table.concat({side,mm,layout[1],dx,arc}," ")
        assert(res.firstHit and res.firstContact.with==res.firstHit.with,case.." missed wood first")
        for _,hit in ipairs(rec.timeline.contacts) do
            assert(hit.t>=res.firstHit.t,case.." premature pair contact")
        end
        -- Match tools/physcheck.lua's post-contact energyStep tolerance.
        assert(rise<=0.005,string.format("%s gained %.6f J in a step",case,rise))
        return
    end
    local bits,contacts,lean={},{},{}
    for i,id in ipairs(ids) do
        local b=res.bodies[id]
        bits[i]=b.toppled and "1" or "0"
        local up=math.abs(1-2*(b.qx*b.qx+b.qy*b.qy))
        lean[i]=string.format("%.2f",math.deg(math.acos(math.min(1,up))))
    end
    if mode=="drive" then
        local grass=assert(rec.timeline.batonLanding).t
        assert(firstTime and grass>firstTime and res.firstContact.with=="k1")
        print(string.format("%s,%d,%d,%d,%.3f,%.4f,%.4f,%.4f,%.3f,%.3f,%.4f,%.2f,%s",
            side,mm,layout[1],ground and ground.seed or 0,s.sol.handZ*1000,L.loft,L.speed,L.tumble,
            1000*firstTime,1000*(grass-firstTime),impulse,peakTilt,table.concat(bits)))
        return
    end
    for _,hit in ipairs(rec.timeline.contacts) do
        contacts[#contacts+1]=string.format("%s>%s@%.1f",hit.idA,hit.idB,hit.t*1000)
    end
    print(table.concat({side,mm,layout[1],dx,arc,res.firstContact.with,
        res.firstHit and res.firstHit.with or "-",table.concat(bits),
        table.concat(peaks,"/"),table.concat(contacts,"/"),
        res.firstHit and string.format("%.2f",1000*res.firstHit.z) or "-",
        ground and ground.seed or 0,tick or "exact",string.format("%.8f",back),
        table.concat(lean,"/"),string.format("%.3f",rise*1000)},","))
end
if mode=="drive" then
    -- Centered shots only. Change the spacing behind the same front
    -- Kubb, never the throw. Tick 0 is the nearest available power.
    assert(model=="development","drive checks the offline arm")
    print("side,mm,gap_mm,ground_seed,hand_mm,loft_deg,speed_mps,spin_rad_s,wood_ms,wood_to_grass_ms,first_normal_Ns,front_peak_deg,down")
    local practice=assert(tw.web.session.groundFor(0,nil,"grass"))
    for _,gap in ipairs{0,5,10,20,40} do
        local row={}
        for i=0,4 do row[i+1]={0,i*(2000*body.kinds.kubb.hy+gap)} end
        for _,mm in ipairs{1000,1500,1600,1700,1800,1900,2000} do
            for _,side in ipairs{"A","B"} do
                for _,ground in ipairs{false,practice} do
                    measure(side,mm,{gap,row},0,0,ground or nil,0)
                end
            end
        end
    end
    return
end
if mode=="contacts" then
    assert(model=="development","contacts checks the development solver")
    -- Former early wake and warm-start failures. Exercise both frames
    -- without prescribing how many pieces a throw should knock down.
    local byName={}
    for _,layout in ipairs(layouts) do byName[layout[1]]=layout end
    for _,side in ipairs{"A","B"} do
        measure(side,1800,byName.touch,0,0)
        measure(side,2001,byName.packed,0,0)
        measure(side,1000,byName.fan,0,0)
        measure(side,1500,byName.stagger,-30,0)
        measure(side,1000,byName.pairs,30,0)
        -- Three fallen Kubbs can land on top of each other. A load
        -- through the stack must not turn overlap correction into lift.
        measure(side,1500,byName.pairs,30,0)
        measure(side,1750,byName.pairs,30,0)
        measure(side,1850,byName.fan,-30,45)
    end
    return
end
if mode=="flat" or mode=="groups" or mode=="player" or mode=="sweep" or mode=="ticks" then
    -- Change just the release orientation. Keep height, reach, loft and pace.
    -- Restrict this counterfactual to the one-metre default throws.
    local ds,arcs={1000,1500,1750,1800,1850,1999,2001},{0,45}
    if model~="development" and (mode=="sweep" or mode=="player") then tw.plan.tune.flatHand=1 end
    if mode=="player" then
        ds,arcs={1000},{0}
    end
    if mode=="flat" then
        ds,arcs={1000},{0}
        local handAt=tw.flight.handAt
        tw.flight.handAt=function(d,law)
            local h,f,flat,n=handAt(d,law)
            return h,f,flat,n,math.pi/2
        end
    end
    print("side,mm,layout,dx,arc,first,wood,down,peak_mJ,contacts_ms,first_wood_z_mm,ground_seed,power_tick,back_deg,lean_deg,max_rise_mJ")
    if mode=="ticks" then
        assert(model=="development","ticks compares the development power and practice pitch")
        local practice=assert(tw.web.session.groundFor(0,nil,"grass"))
        for _,layout in ipairs(layouts) do
            if layout[1]=="packed" or layout[1]=="touch" then
                for _,mm in ipairs(ds) do
                    for _,side in ipairs{"A","B"} do
                        for _,ground in ipairs{false,practice} do
                            for _,tick in ipairs{false,-1,0,1} do
                                measure(side,mm,layout,0,0,ground or nil,tick)
                            end
                        end
                    end
                end
            end
        end
        return
    end
    for _,layout in ipairs(layouts) do
        for _,mm in ipairs(ds) do
            for _,arc in ipairs(arcs) do
                for _,side in ipairs{"A","B"} do
                    for _,dx in ipairs{-30,0,30} do measure(side,mm,layout,dx,arc) end
                end
            end
        end
    end
    return
end
local function log(w,id,g,n,kind,level,side,spin,turn)
 local b=assert(w.byId[id])
 local x,y,z=math.abs(b.r31),math.abs(b.r32),math.abs(b.r33)
 local roll=math.deg(math.atan(math.min(x,y),math.max(x,y)))
 local pitch=math.deg(math.asin(math.min(1,z)))
 local distance=100
 for j=1,w.n do
  local p=w.bodies[j]
  if p~=b then distance=math.min(distance,math.sqrt((p.x-b.x)^2+(p.y-b.y)^2)) end
 end
 local state="other"
 if pitch<2 and roll>=42 then state="bevel"
 elseif pitch<2 and roll<2 then state="broad"
 elseif pitch>88 then state="end" end
 print(string.format("%s,%s,%d,%d,%s,%s,%s,%s,%.4f,%.4f,%.4f,%.6f,%.2f,%.2f,%.4f,%.4f,%s,%s,%s,%d",
  kind,level,g,n,side,id,spin,state,b.x,b.y,b.z,b.bevel,roll,pitch,distance,w.time,W.completion(w),tostring(b.awake),tostring(w.firstHit and w.firstHit.with or "-"),turn))
end
assert(mode=="drops" or mode=="spin" or mode=="matches")
local lo,hi=201,260
local taps={-1,0,1}
local function repeatDrill(original,s,a,ground)
 -- Preserve the chosen release, including scatter and wobble. Do not
 -- ask the computer to aim again after removing the other pieces.
 local w=W.new{surface=s.surface,ground=ground,side=s.side,scene="day",stakes=false}
 local b=A.launch(w,s,a)
 for _,key in ipairs{"x","y","z","qw","qx","qy","qz","vx","vy","vz","wx","wy","wz","aeroK","dragK"} do
  assert(b[key]==original[key],"isolated launch changed "..key)
 end
 return w,string.format("%.4f",b.r13*b.wx+b.r23*b.wy+b.r33*b.wz)
end
-- New marks, both spin directions and the full SPIN range. Reuse each swing
-- across settings, including the planner's normal roll compensation.
if mode=="spin" then lo,hi,taps=461,660,{-3,-2,-1,0,1,2,3} end
if heldOut then lo,hi=261,460 end
if mode=="matches" then lo,hi=901,903 end
for g=lo,hi do
 if mode~="matches" then
  local side=g%2==1 and "A" or "B"
  local r=A.rng(12000+g)
  local x,y=0.85+1.1*r.next(),4.3+1.7*r.next()
  local back,release=8*r.next()-4,14*r.next()-7
  for _,spin in ipairs(taps) do
   local s=T.new{surface="grass",scene="day",ground=tw.web.session.groundFor(g,"day","grass")}
   s.kingGuard=true
   T.prepare(s,{kind="toss",kubb="k",projectile="kubb",side=side,n=1,of=1,lineY=0,pieces={}})
   T.setTarget(s,x,y,false)
   T.setSpin(s,spin)
   local L,how=T.playerLaunch(s,{back=s.sol.back+back,releaseAngle=s.sol.release+release,
     flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
   assert(L.scatter==0)
   local step,before,after = W.step
   W.step=function(w)
    local b=w.byId.k
    local spinIn=b.r13*b.wx+b.r23*b.wy+b.r33*b.wz
    local done=step(w)
    -- The impulse can already be over by the last substep. The first
    -- ground event persists through the end of the enclosing step.
    if not before and w.firstContact and w.firstContact.with=="ground" then
     before,after=spinIn,b.r13*b.wx+b.r23*b.wy+b.r33*b.wz
    end
    return done
   end
   T.fire(s,L,how)
   W.step=step
   local w=s.last.w
   assert(W.completion(w)=="rest")
   print(string.format("spin,%d,%d,%.4f,%.4f,%.4f",g,spin,L.spin,before,after))
   log(w,"k",g,1,"single","standard",side,spin,1)
  end
 else
  local level="pro"
  local m=M.new{start={year=2026,month=12,day=15,hour=9,min=0},first=g%2==0 and "A" or "B",surface="Grass"}
  m.game.raisePolicy=tw.cpu.raisePolicy(level)
  local r=A.rng(7919*950+g)
  local ground=tw.web.session.groundFor(g,"day","grass")
  while not M.over(m) and m.game.turn<=80 do
   local s=assert(M.setup(m))
   local a=A.choose(s,r,nil,level)
   local w=W.new{surface=s.surface,pieces=M.worldPieces(s),ground=ground,side=s.side,scene="day"}
   local thrown=A.launch(w,s,a)
   local alone,spin
   if paired and s.kind=="toss" then alone,spin=repeatDrill(thrown,s,a,ground) end
   W.run(w)
   assert(W.completion(w)=="rest","seed "..g.." turn "..m.game.turn)
   if s.kind=="toss" then
    log(w,s.kubb,g,s.n,s.rethrow and "retry" or "initial",level,s.side,spin or "cpu",m.game.turn)
    if alone then
     W.run(alone)
     assert(W.completion(alone)=="rest")
     log(alone,s.kubb,g,s.n,"isolated",level,s.side,spin,m.game.turn)
    end
   end
   M.resolve(m,W.result(w),not a.legal)
  end
  assert(M.over(m))
 end
end
