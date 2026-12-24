-- Server-side NPC state machine. Requires a rig with Humanoid and HumanoidRootPart.
local Players=game:GetService("Players")
local PathfindingService=game:GetService("PathfindingService")
local Brain={}
Brain.__index=Brain
function Brain.new(model,bus,config)
 local self=setmetatable({model=model,bus=bus,c=config or {},state="Patrol",lastSeen=0,lastAttack=0,nextPath=0,patrolIndex=0,waypoints={},index=1},Brain)
 self.humanoid=assert(model:FindFirstChildOfClass("Humanoid"))
 self.root=assert(model:FindFirstChild("HumanoidRootPart"))
 pcall(function() self.root:SetNetworkOwner(nil) end)
 return self
end
function Brain:Visible(character,range,fov)
 local root=character:FindFirstChild("HumanoidRootPart")
 if not root then return false end
 local delta=root.Position-self.root.Position
 if delta.Magnitude>range then return false end
 if delta.Magnitude<0.01 then return true end
 if self.root.CFrame.LookVector:Dot(delta.Unit)<math.cos(math.rad(fov/2)) then return false end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={self.model}
 local hit=workspace:Raycast(self.root.Position,delta,params)
 return not hit or hit.Instance:IsDescendantOf(character)
end
function Brain:Step()
 if not self.model.Parent or self.humanoid.Health<=0 then return end
 local now=os.clock()
 local c=self.c
 local target,best=nil,math.huge
 for _,p in ipairs(Players:GetPlayers()) do
  local ch=p.Character
  local root=ch and ch:FindFirstChild("HumanoidRootPart")
  local h=ch and ch:FindFirstChildOfClass("Humanoid")
  if root and h and h.Health>0 and not c.Blind and self:Visible(ch,c.VisionRange or 65,c.FOV or 110) then
   local d=(root.Position-self.root.Position).Magnitude
   if d<best then target,best=ch,d end
  end
 end
 if target then
  self.state="Chase"; self.goal=target.HumanoidRootPart.Position; self.lastSeen=now
  if best<=(c.AttackRange or 4) and now-self.lastAttack>=(c.AttackCooldown or 2) then
   self.lastAttack=now; target:FindFirstChildOfClass("Humanoid"):TakeDamage(c.Damage or 25)
  end
 elseif self.goal and now-self.lastSeen<(c.MemorySeconds or 8) then self.state="Search"
 else
  local sound=self.bus:Hear(self.root.Position,c.HearingRange or 75,3,self.model)
  if sound then self.state="Investigate"; self.goal=sound.position; self.lastSeen=now
  elseif self.state~="Patrol" or not self.goal or (self.root.Position-self.goal).Magnitude<5 then
   self.state="Patrol"
   local points=c.PatrolPoints or {}
   self.goal=nil
   if #points>0 then self.patrolIndex=self.patrolIndex%#points+1; self.goal=points[self.patrolIndex] end
  end
 end
 self.model:SetAttribute("HorrorKitState",self.state)
 self.humanoid.WalkSpeed=self.state=="Chase" and (c.ChaseSpeed or 19) or (c.WalkSpeed or 9)
 if not self.goal then self.humanoid:MoveTo(self.root.Position); return end
 if now>=self.nextPath then
  self.nextPath=now+(c.RepathSeconds or 1.5)
  local path=PathfindingService:CreatePath(c.AgentParameters or {AgentRadius=2,AgentHeight=5,AgentCanJump=true})
  local ok=pcall(function() path:ComputeAsync(self.root.Position,self.goal) end)
  self.waypoints=ok and path.Status==Enum.PathStatus.Success and path:GetWaypoints() or {}
  self.index=2
  path:Destroy()
 end
 local waypoint=self.waypoints[self.index]
 if waypoint and (self.root.Position-waypoint.Position).Magnitude<3 then self.index+=1; waypoint=self.waypoints[self.index] end
 if waypoint then
  if waypoint.Action==Enum.PathWaypointAction.Jump then self.humanoid.Jump=true end
  self.humanoid:MoveTo(waypoint.Position)
 else self.humanoid:MoveTo(self.root.Position) end
end
return Brain
