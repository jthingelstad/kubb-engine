-- Independent checks on the instrument's Boussinesq/finite layer substrate.
-- lua5.4 tools/turfplate.lua [radial annuli, default 24] [spectral refinement]
local soil=dofile("tools/turfhalfspace.lua")
local n=tonumber(arg[1]) or 24
local refine=tonumber(arg[2]) or 1
local E,a,nu=20e6,.035,.35
assert(math.abs(soil.j1(1)-.4400505857449335)<1e-13)
assert(math.abs(soil.j1(20)-.0668331241758500)<1e-12)
local force,state,C=soil.make(a,true,E,nil,nu,n,{bare=true,refine=refine})
local d=.0007
local F=force(d,0,false)
local _,_,_,U=state()
local expected=2*a*E*d
local flatError=100*(F/expected-1)
print(("deep flat disk: %.5f N, Sneddon %.5f N, error %+.4f%%; energy %.8f vs %.8f J")
	:format(F,expected,flatError,U,.5*d*F))
assert(math.abs(flatError)<2)
assert(math.abs(U-.5*d*F)<1e-7)
-- A and B need not have the same sign. The discretized work is reciprocal
-- for any ring forces. Cholesky tests strict positivity, including mixed loads.
local A,B,L={},{},{}
for i=1,n do A[i],B[i],L[i]=math.sin(i*.41),math.cos(i*.63),{} end
local ab,ba,aa,bb=0,0,0,0
for i=1,n do
	for j=1,n do
		ab=ab+A[i]*C[i][j]*B[j]
		ba=ba+B[i]*C[i][j]*A[j]
		aa=aa+A[i]*C[i][j]*A[j]
		bb=bb+B[i]*C[i][j]*B[j]
	end
	for j=1,i do
		local v=C[i][j]
		for k=1,j-1 do v=v-L[i][k]*L[j][k] end
		if i==j then assert(v>0); L[i][j]=math.sqrt(v)
		else L[i][j]=v/L[j][j] end
	end
end
assert(math.abs(ab-ba)<1e-16 and aa>0 and bb>0)
print(("reciprocal cross-work difference %.3g J; arbitrary elastic energies %.6g and %.6g J"):format(ab-ba,aa/2,bb/2))
local sphere=soil.make(a,false,E,nil,nu,n,{bare=true,refine=refine})
-- Contact radius sqrt(R d) stays inside the modeled steel face.
local sd=.0005
local sf=sphere(sd,0,false)
local hertz=4/3*E*math.sqrt(.5)*sd^1.5
print(("sphere R %.3f m: %.5f N, Hertz %.5f N, error %+.4f%%"):format(.5,sf,hertz,100*(sf/hertz-1)))
assert(math.abs(sf/hertz-1)<.025)
for _,h in ipairs({.015,.030,.10,.30}) do
	local f=soil.make(a,true,E,h,nu,n,{bare=true,refine=refine})
	print(("bonded layer h/a %.2f, disk stiffness / deep %.5f"):format(h/a,f(d,0,false)/F))
end

-- For fresh pressure above the previous maximum, total work minus stored
-- energy must stay nonnegative. On the submaximal symmetric branch, loading
-- and unloading retrace and give zero net work after one closed cycle.
local root,stats=soil.make(a,true,E,nil,nu,n,{refine=refine})
local previous,work=0,0
local lastU=0
local h=.00001
local smallestLoss=math.huge
for k=1,1400 do
	local f=root(k*h,0,true)
	local _,_,_,ue,um=stats()
	local stored=ue+um
	local injected=.5*h*(f+previous)
	smallestLoss=math.min(smallestLoss,injected-(stored-lastU))
	work=work+injected
	previous,lastU=f,stored
end
local _,_,_,ue,um=stats()
local virginLoss=work-ue-um
local cycle,start=0,previous
for k=1399,0,-1 do
	local f=root(k*h,0,true)
	cycle=cycle-.5*h*(f+previous)
	previous=f
end
for k=1,1400 do
	local f=root(k*h,0,true)
	cycle=cycle+.5*h*(f+previous)
	previous=f
end
assert(virginLoss>=0 and smallestLoss>=-1e-7 and math.abs(cycle)<1e-6 and math.abs(start-previous)<1e-5)
print(("rooted virgin work %.5f J, recoverable mineral %.5f J, mat %.5f J, loss %.5f J; minimum incremental loss %.2g J; subsequent closed cycle %.2g J")
	:format(work,ue,um,virginLoss,smallestLoss,cycle))

-- Whole-foot deconvolution uses the flat-punch mean compliance. Check its
-- remaining error when a nonuniform pressure actually loads the local mat.
local _,source=dofile("tools/turfprofile.lua")
local radiusCBR=math.sqrt(3/math.pi)*source.inch
local platen=soil.make(radiusCBR,true,E,nil,nu,n,{refine=refine})
local largest=0
for i=2,#source.envelope do
	local row=source.envelope[i]
	local f=platen(row[1]*source.inch,0,true)
	local p=f/(math.pi*radiusCBR^2)
	local error=100*(p/(row[2]*source.psi)-1)
	largest=math.max(largest,math.abs(error))
end
print(("rooted calibration disk: largest loading-envelope error %.3f%%"):format(largest))
assert(largest<3)
