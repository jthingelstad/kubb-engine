-- Appended only to the offline development session. Each reset uses the
-- normal throw and practice paths, including the meter, replay and rest. Session, session and
-- throw are the locals of the file it is appended to.
---@diagnostic disable: undefined-global
do
	local function field(s)
		if s.kind ~= "practice" or s.ts.drill then return end
		local pieces,ids = {},{}
		for i=1,5 do
			ids[i] = "k"..i
			pieces[i] = {id=ids[i],kind="kubb",x=1.32,y=4.15+(i-1)*0.08,half="B",role="field"}
		end
		pieces[6] = {id="king",kind="king",x=0,y=4}
		pieces[7] = {id="own",kind="kubb",x=-1.3,y=3.15,half="A",role="field"}
		throw.prepare(s.ts,{side="A",lineY=0,forwardY=3.15,advY=3.15,
			projectile="baton",targets=ids,pieces=pieces})
		throw.setTarget(s.ts,1.32,4.15,false)
		throw.setStance(s.ts,1.32,3.15)
	end
	local create,reset,drill=session.new,Session.reset,Session.setDrill
	local aim=Session.aimView
	function Session:aimView()
		local view=aim(self)
		if self.kind=="practice" and not self.ts.drill and self.ts.advY then
			-- The same standing targets that drive the camera exclude our
			-- line Kubb, the king, fallen pieces and previous batons.
			view.rail.r1="FIELD "..#self.ts.targets
		end
		return view
	end
	function session.new(o)
		local s=create(o)
		field(s)
		return s
	end
	function Session:reset()
		reset(self)
		field(self)
		return self:view()
	end
	function Session:setDrill(on)
		drill(self,on)
		if on then
			self.ts.forwardY,self.ts.advY,self.ts.advMeters,self.ts.advText=0,nil,nil,nil
			self.ts.targetIds=nil
			self.ts.playerY,self.ts.playerX=0,0
			reset(self)
		else
			field(self)
		end
		return self:view()
	end
end
