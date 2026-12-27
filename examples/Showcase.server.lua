-- Run in a blank Studio place, with HorrorKit modules and Ward13Integration
-- installed in ServerScriptService. Creates a test arena, not the private game.
local CS=game:GetService("CollectionService")
local Players=game:GetService("Players")
local Lighting=game:GetService("Lighting")
local arena=Instance.new("Folder")
arena.Name="HorrorKitShowcase"
arena.Parent=workspace
local function part(name,size,pos,color)
 local p=Instance.new("Part")
 p.Name=name; p.Size=size; p.Position=pos; p.Color=color
 p.Anchored=true; p.Parent=arena
 return p
end
local gray=Color3.fromRGB(55,58,62)
part("Floor",Vector3.new(100,1,100),Vector3.new(0,0,0),gray)
for _,x in ipairs({-50,50}) do part("Wall",Vector3.new(1,14,100),Vector3.new(x,7,0),gray) end
for _,z in ipairs({-50,50}) do part("Wall",Vector3.new(100,14,1),Vector3.new(0,7,z),gray) end
for _,x in ipairs({-20,20}) do
 for _,z in ipairs({-30,30}) do
  part("Partition",Vector3.new(1,12,30),Vector3.new(x,6,z),gray)
 end
end
Lighting.ClockTime=0
Lighting.Brightness=0.5
Lighting.Ambient=Color3.fromRGB(35,35,40)
for _,x in ipairs({-35,0,35}) do
 for _,z in ipairs({-35,0,35}) do
  local p=part("Fixture",Vector3.new(2,0.4,2),Vector3.new(x,10,z),gray)
  local l=Instance.new("PointLight"); l.Range=24; l.Brightness=2; l.Parent=p
  CS:AddTag(l,"HKLight")
  local marker=part("Patrol",Vector3.new(1,1,1),Vector3.new(x,1,z),gray)
  marker.Transparency=1; marker.CanCollide=false
  CS:AddTag(marker,"HKPatrol"); CS:AddTag(marker,"HKScarePoint")
 end
end
local spawn=Instance.new("SpawnLocation")
spawn.Position=Vector3.new(0,1,43); spawn.Anchored=true; spawn.Neutral=true; spawn.Parent=arena
local function enemy(name,pos,blind)
 local desc=Instance.new("HumanoidDescription")
 local ok,rig=pcall(function() return Players:CreateHumanoidModelFromDescription(desc,Enum.HumanoidRigType.R15) end)
 desc:Destroy()
 if not ok then warn("Showcase rig creation failed:",rig); return end
 rig.Name=name; rig:SetAttribute("Blind",blind); rig.Parent=arena
 rig:PivotTo(CFrame.new(pos))
 CS:AddTag(rig,"HKEnemy")
end
enemy("Stalker",Vector3.new(0,4,-38),false)
enemy("Listener",Vector3.new(35,4,-20),true)
local remaining=3
local exit=part("Exit",Vector3.new(10,10,1),Vector3.new(0,5,-49),Color3.fromRGB(120,25,25))
for i,pos in ipairs({Vector3.new(-35,2,-35),Vector3.new(35,2,35),Vector3.new(-35,2,20)}) do
 local fuse=part("Fuse"..i,Vector3.new(1,1,1),pos,Color3.fromRGB(255,180,50))
 local prompt=Instance.new("ProximityPrompt"); prompt.ActionText="Collect fuse"; prompt.ObjectText="Power circuit"; prompt.Parent=fuse
 local collected=false
 prompt.Triggered:Connect(function(player)
  if collected then return end
  local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
  if not root or (root.Position-fuse.Position).Magnitude>12 then return end
  collected=true; remaining-=1; arena:SetAttribute("FusesRemaining",remaining); fuse:Destroy()
  if remaining==0 then exit.Color=Color3.fromRGB(25,180,70); exit.CanCollide=false end
 end)
end
arena:SetAttribute("FusesRemaining",remaining)
local finish=Instance.new("ProximityPrompt"); finish.ActionText="Escape"; finish.ObjectText="Exit"; finish.Enabled=false; finish.Parent=exit
arena:GetAttributeChangedSignal("FusesRemaining"):Connect(function() finish.Enabled=remaining==0 end)
finish.Triggered:Connect(function(player)
 if remaining~=0 then return end
 local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
 if root and (root.Position-exit.Position).Magnitude<12 then player:SetAttribute("HorrorKitEscaped",true) end
end)
