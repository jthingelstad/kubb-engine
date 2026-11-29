-- Isotropic linear substrate under an axisymmetric guided instrument. Uniform
-- pressure on concentric annuli, Galerkin averages of their displacements.
-- Local mat compression and a nonlocal elastic displacement add in series.
local _, data = dofile("tools/turfprofile.lua")
local pi, sqrt, abs = math.pi, math.sqrt, math.abs
local radiusCBR = sqrt(3/pi)*data.inch

-- J1 by its convergent power series and large-x asymptotic expansion.
local function j1(x)
	if x<14 then
		local term,sum=x*.5,x*.5
		for k=1,60 do
			term=-term*x*x/(4*k*(k+1))
			sum=sum+term
			if abs(term)<1e-16 then break end
		end
		return sum
	end
	local omega=x-3*pi/4
	local even,odd,term=1,0,1
	for k=1,14 do
		term=term*(4-(2*k-1)^2)/(k*8*x)
		if k%4==0 then even=even+term
		elseif k%4==1 then odd=odd+term
		elseif k%4==2 then even=even-term
		else odd=odd-term end
	end
	return sqrt(2/(pi*x))*(math.cos(omega)*even-math.sin(omega)*odd)
end

-- Vertical zero-surface-tension compliance of an elastic layer bonded to a
-- rigid base, divided by its half-space limit, Style & Dufresne (2012), preprint eq. 7.
local function bonded(kh, nu)
	if kh>25 then return 1 end
	local a=3-4*nu
	if kh<.001 then
		local x2=kh*kh
		return (2*kh*(a-1)+(4/3)*a*kh*x2*(1+x2/5))/(5-12*nu+8*nu*nu+a+(2+2*a)*x2+(2/3)*a*x2*x2)
	end
	local e=math.exp(-2*kh)
	return (a*(1-e*e)-4*kh*e)/(a*(1+e*e)+2*(5-12*nu+8*nu*nu+2*kh*kh)*e)
end

-- For unit resultant forces on annuli, Cij = integral Wi Wj B dk/(pi E*).
-- The positive outer products make reciprocal work and positive elastic
-- energy properties of the discretization, independently of the contact law.
local function compliance(radius, E, thickness, nu, n, refine)
	assert(radius>0 and E>0 and n>=2 and n%1==0)
	assert(not thickness or thickness>0 and nu> -1 and nu<=.5)
	local C,W,ring={},{},{}
	for i=1,n do
		local inner,outer=(i-1)/n,i/n
		ring[i]={lo=inner,hi=outer,area=pi*radius^2*(outer^2-inner^2),r2=.5*radius^2*(outer^2+inner^2)}
		C[i]={}
		for j=1,n do C[i][j]=0 end
	end
	local step=.2/(refine or 1)
	local limit=48*n*(refine or 1)
	for k=1,math.ceil(limit/step) do
		local t=(k-.5)*step
		local kernel=thickness and bonded(t*thickness/radius,nu) or 1
		local weight=step*kernel/(pi*E*radius)
		local previous=0
		for i=1,n do
			local r=ring[i]
			local current=r.hi*j1(t*r.hi)
			W[i]=2*(current-previous)/(t*(r.hi^2-r.lo^2))
			previous=current
		end
		for i=1,n do
			local a=weight*W[i]
			for j=1,i do C[i][j]=C[i][j]+a*W[j] end
		end
	end
	for i=1,n do for j=1,i-1 do C[j][i]=C[i][j] end end
	return C,ring
end

local function make(radius, flat, E, thickness, nu, n, options)
	options=options or {}
	local C,ring=compliance(radius,E,thickness,nu,n,options.refine)
	local sr=pi*radiusCBR/(2*E)
	local virgin=data.envelope
	local x,p={},{}
	for i,pt in ipairs(virgin) do x[i],p[i]=pt[1]*data.inch,pt[2]*data.psi end
	local function residual(xi)
		return data.inch*data.interpolate(data.residual,xi/data.inch)
	end
	-- Each annular history is the greatest local pressure. The reference
	-- plate's recoverable substrate indentation is removed ONCE from the
	-- field's total tested displacement. Monotonicity is necessary for
	-- the remaining local mat to have nonnegative compliance.
	if not options.bare then
		for i=2,#x do
			assert((x[i]-x[i-1])/(p[i]-p[i-1])>sr,"substrate too soft for virgin field curve")
			assert((x[i]-residual(x[i]))/(2*p[i])>sr,"substrate too soft for measured unloading")
		end
	end
	local F,maxSet,maxRef={},0,0
	for i,r in ipairs(ring) do
		r.offset=flat and 0 or .5-math.sqrt(.25-r.r2)
		r.peak,r.dpeak,r.set=0,0,0
		F[i]=0
	end
	local function interpPress(q)
		if q<=0 then return 0 end
		local j=2
		while j<#p and p[j]<q do j=j+1 end
		return x[j-1]+(q-p[j-1])*(x[j]-x[j-1])/(p[j]-p[j-1])
	end
	-- Invert one diagonal coordinate with its other rings held fixed.
	local function pressure(r, diag, target)
		if options.bare then return math.max(0,target/diag) end
		if target<=r.set then return 0 end
		local c=diag-sr
		if r.peak>0 and target<r.dpeak+c*r.peak then
			local B=r.dpeak-r.set
			local y=target-r.set
			local root=2*y/(B+sqrt(math.max(0,B*B+4*c*r.peak*y)))
			return r.peak*root*root
		end
		local j=2
		while j<#p and x[j]+c*p[j]<target do j=j+1 end
		local slope=(x[j]-x[j-1])/(p[j]-p[j-1])
		return math.max(0,p[j-1]+(target-x[j-1]-c*p[j-1])/(slope+c))
	end
	local lastU,maxError,matU,lastIt=0,0,0,0
	local function force(depth, speed, commit)
		local err,it
		for pass=1,500 do
			err=0
			for i,r in ipairs(ring) do
				local target=depth-r.offset
				for j=1,n do if i~=j then target=target-C[i][j]*F[j] end end
				local next=r.area*pressure(r,C[i][i]*r.area,target)
				err=math.max(err,abs(next-F[i]))
				F[i]=next
			end
			it=pass
			if err<1e-7 then break end
		end
		assert(it<500,"annulus pressure solve did not converge")
		lastIt=it
		maxError=math.max(maxError,err)
		local total=0
		lastU,matU=0,0
		for i,r in ipairs(ring) do
			local q=F[i]/r.area
			if not options.bare then
				local high,depthAtHigh,set=r.peak,r.dpeak,r.set
				if q>high then
					high,depthAtHigh=q,interpPress(q)
					set=residual(depthAtHigh)
					assert((depthAtHigh-set)/(2*q)>sr,"extrapolated unloading loses positive compliance")
					if commit then
						r.peak,r.dpeak,r.set=high,depthAtHigh,set
						maxRef,maxSet=math.max(maxRef,depthAtHigh),math.max(maxSet,set)
					end
				end
				if high>0 then matU=matU+r.area*((depthAtHigh-set)*high*(q/high)^1.5/3-.5*sr*q*q) end
			end
			total=total+F[i]
			for j=1,n do lastU=lastU+.5*F[i]*C[i][j]*F[j] end
		end
		return total
	end
	local function state()
		return maxSet,maxRef>x[#x],maxRef*1000,lastU,matU,maxError,lastIt
	end
	return force,state,C,ring
end
return {make=make,compliance=compliance,j1=j1}
