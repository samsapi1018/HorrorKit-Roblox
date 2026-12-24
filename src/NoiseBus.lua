-- Server-only bounded sound memory. Call Emit from trusted gameplay scripts.
local NoiseBus={}
NoiseBus.__index=NoiseBus
function NoiseBus.new()
 return setmetatable({items={},limit=128},NoiseBus)
end
function NoiseBus:Emit(position,radius,source)
 assert(typeof(position)=="Vector3")
 radius=math.clamp(radius,0,150)
 table.insert(self.items,{position=position,radius=radius,source=source,time=os.clock()})
 if #self.items>self.limit then table.remove(self.items,1) end
end
function NoiseBus:Hear(position,range,maxAge,ignore)
 local best,score=nil,0
 for i=#self.items,1,-1 do
  local n=self.items[i]
  local age=os.clock()-n.time
  if age>10 then table.remove(self.items,i)
  elseif age<=maxAge and (ignore==nil or n.source~=ignore) then
   local reach=math.min(range,n.radius)
   local distance=(position-n.position).Magnitude
   if reach>0 and distance<reach then
    local s=(1-distance/reach)*(1-age/math.max(maxAge,0.01))
    if s>score then best,score=n,s end
   end
  end
 end
 return best
end
return NoiseBus
