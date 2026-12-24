-- Place in ServerScriptService alongside a HorrorKit folder containing the four modules.
local Players=game:GetService("Players")
local CollectionService=game:GetService("CollectionService")
local kit=script.Parent:WaitForChild("HorrorKit")
local Director=require(kit.Director)
local NoiseBus=require(kit.NoiseBus)
local Brain=require(kit.EnemyBrain)
local Atmosphere=require(kit.Atmosphere)
local bus=NoiseBus.new()
local director=Director.new()
local brains={}
local function add(model)
 if brains[model] or not model:IsA("Model") then return end
 local points={}
 for _,p in ipairs(CollectionService:GetTagged("HK_Patrol")) do if p:IsA("BasePart") then table.insert(points,p.Position) end end
 local ok,brain=pcall(Brain.new,model,bus,{Blind=model:GetAttribute("Blind")==true,PatrolPoints=points})
 if not ok then warn(brain); return end
 brains[model]=brain
 task.spawn(function()
  while model.Parent and brains[model]==brain and brain.humanoid.Health>0 do brain:Step(); task.wait(0.25) end
  if brains[model]==brain then brains[model]=nil end
 end)
end
for _,m in ipairs(CollectionService:GetTagged("HK_Enemy")) do add(m) end
CollectionService:GetInstanceAddedSignal("HK_Enemy"):Connect(add)
CollectionService:GetInstanceRemovedSignal("HK_Enemy"):Connect(function(m) brains[m]=nil; local h=m:FindFirstChildOfClass("Humanoid"); local root=m:FindFirstChild("HumanoidRootPart"); if h and root then h:MoveTo(root.Position) end end)
director:Register({Id="Flicker",Phase="Build",Cooldown=25,Run=function() Atmosphere.Flicker(3) end})
director:Register({Id="Distraction",Phase="Peak",Cooldown=30,Run=function()
 local markers=CollectionService:GetTagged("HK_Scare")
 if #markers>0 then local marker=markers[math.random(#markers)]; if marker:IsA("BasePart") then local sound=marker:FindFirstChildOfClass("Sound"); if sound then sound:Play() end; bus:Emit(marker.Position,60) end end
end})
while task.wait(1) do
 local living,positions={},{}
 local noise,vulnerability,isolated,pressure=0,0,0,0
 for _,p in ipairs(Players:GetPlayers()) do
  local ch=p.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid"); local root=ch and ch:FindFirstChild("HumanoidRootPart")
  if h and root and h.Health>0 then
   table.insert(living,p); table.insert(positions,root.Position)
   vulnerability+=1-h.Health/math.max(h.MaxHealth,1)
   local speed=root.AssemblyLinearVelocity.Magnitude
   if speed>3 then local radius=math.clamp(speed*2,8,55); bus:Emit(root.Position,radius,p); noise+=math.min(speed/20,1) end
  end
 end
 for i,pos in ipairs(positions) do
  local near=false
  for j,other in ipairs(positions) do if i~=j and (pos-other).Magnitude<35 then near=true; break end end
  if not near then isolated+=1 end
 end
 for _,b in pairs(brains) do if b.state=="Chase" then pressure+=1 end end
 local n=math.max(#living,1)
 director:Step(1,{Alive=#living,Noise=noise/n,Vulnerability=vulnerability/n,Isolation=isolated/n,Pressure=math.min(pressure/n,1)})
 workspace:SetAttribute("HK_Phase",director.phase)
 workspace:SetAttribute("HK_Tension",director.tension)
end
