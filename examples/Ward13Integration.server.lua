-- Install this Script and the src ModuleScripts in ServerScriptService.
-- Tag NPC rigs HKEnemy, lights HKLight, and optional patrol parts HKPatrol.
local CollectionService=game:GetService("CollectionService")
local Runtime=require(script.Parent:WaitForChild("HorrorKit"):WaitForChild("EncounterRuntime"))
local runtime=Runtime.new({BuildSeconds=25,PeakSeconds=12,RecoverySeconds=22,EventInterval=8})
local function register(model)
 if not model:IsA("Model") or runtime.enemies[model] then return end
 if not model:FindFirstChildOfClass("Humanoid") or not model:FindFirstChild("HumanoidRootPart") then return end
 local blind=model:GetAttribute("Blind")==true
 local points={}
 if not blind then
  for _,p in ipairs(CollectionService:GetTagged("HKPatrol")) do
   if p:IsA("BasePart") then table.insert(points,p.Position) end
  end
 end
 runtime:AddEnemy(model,{Blind=blind,PatrolPoints=points,Damage=blind and 25 or 70,HearingRange=65,VisionRange=60,ChaseSpeed=19,WalkSpeed=8})
end
for _,model in ipairs(CollectionService:GetTagged("HKEnemy")) do register(model) end
CollectionService:GetInstanceAddedSignal("HKEnemy"):Connect(register)
CollectionService:GetInstanceRemovedSignal("HKEnemy"):Connect(function(model)
 runtime.enemies[model]=nil
 local h=model:FindFirstChildOfClass("Humanoid")
 local root=model:FindFirstChild("HumanoidRootPart")
 if h and root then h:MoveTo(root.Position) end
end)
runtime:RegisterEvent({
 Id="LightDisturbance",Phase="Build",Cooldown=25,Weight=2,
 Run=function()
  local lights={}
  for _,light in ipairs(CollectionService:GetTagged("HKLight")) do
   if light:IsA("Light") and light.Enabled then table.insert(lights,light) end
  end
  if #lights==0 then return end
  local light=lights[math.random(1,#lights)]
  local original=light.Brightness
  for _=1,4 do
   if not light.Parent then return end
   light.Brightness=original*0.08
   task.wait(0.12)
   if not light.Parent then return end
   light.Brightness=original
   task.wait(0.18)
  end
 end
})
runtime:RegisterEvent({
 Id="PhantomNoise",Phase="Peak",Cooldown=30,MaxPressure=0.5,
 Run=function()
  local points=CollectionService:GetTagged("HKScarePoint")
  if #points==0 then return end
  local point=points[math.random(1,#points)]
  if not point:IsA("BasePart") then return end
  local sound=point:FindFirstChildOfClass("Sound")
  if sound then sound:Play() end
  runtime.bus:Emit(point.Position,45,point)
 end
})
runtime:Start()
script.Destroying:Connect(function() runtime:Stop() end)
