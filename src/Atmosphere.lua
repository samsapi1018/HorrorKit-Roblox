-- Tag lights or light containers HK_Flicker. Restores original enabled states.
local CollectionService=game:GetService("CollectionService")
local Atmosphere={}
local busy={}
function Atmosphere.Flicker(duration)
 duration=math.clamp(duration or 3,0.1,10)
 local saved={}
 for _,obj in ipairs(CollectionService:GetTagged("HK_Flicker")) do
  local candidates=obj:GetDescendants(); table.insert(candidates,obj)
  for _,light in ipairs(candidates) do
   if light:IsA("Light") and not busy[light] then busy[light]=true; saved[light]=light.Enabled end
  end
 end
 local finish=os.clock()+duration
 local random=Random.new()
 while os.clock()<finish do
  for light,original in pairs(saved) do if light.Parent then light.Enabled=original and random:NextNumber()>0.45 end end
  task.wait(0.12)
 end
 for light,original in pairs(saved) do if light.Parent then light.Enabled=original end; busy[light]=nil end
end
return Atmosphere
