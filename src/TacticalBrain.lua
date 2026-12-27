-- Drop-in EnemyBrain-compatible tactical controller.
local Players=game:GetService("Players")
local Pathfinding=game:GetService("PathfindingService")
local Brain={}
Brain.__index=Brain
function Brain.new(model,bus,c)
 local root=assert(model:FindFirstChild("HumanoidRootPart"))
 pcall(function() root:SetNetworkOwner(nil) end)
 return setmetatable({model=model,root=root,humanoid=assert(model:FindFirstChildOfClass("Humanoid")),bus=bus,c=c or {},memory={},state="Idle",nextPath=0,index=1,waypoints={},patrol=0,attackAt=0,stunUntil=0,random=Random.new()},Brain)
end
function Brain:Visible(root,character)
 local delta=root.Position-self.root.Position
 if delta.Magnitude>(self.c.VisionRange or 70) then return false end
 if delta.Magnitude<0.1 then return true end
 if self.root.CFrame.LookVector:Dot(delta.Unit)<math.cos(math.rad((self.c.FOV or 110)/2)) then return false end
 local p=RaycastParams.new()
 p.FilterType=Enum.RaycastFilterType.Exclude
 p.FilterDescendantsInstances={self.model}
 local hit=workspace:Raycast(self.root.Position,delta,p)
 return not hit or hit.Instance:IsDescendantOf(character)
end
function Brain:Stun(seconds)
 self.stunUntil=math.max(self.stunUntil,os.clock()+math.clamp(seconds,0,10))
 self.attackTarget=nil
end
function Brain:Move(goal,now)
 if not goal then self.humanoid:MoveTo(self.root.Position); return end
 if now>=self.nextPath or not self.pathGoal or (goal-self.pathGoal).Magnitude>10 then
  self.nextPath=now+1.2
  self.pathGoal=goal
  local path=Pathfinding:CreatePath(self.c.AgentParameters or {AgentRadius=2,AgentHeight=5,AgentCanJump=true})
  local ok=pcall(function() path:ComputeAsync(self.root.Position,goal) end)
  self.waypoints=ok and path.Status==Enum.PathStatus.Success and path:GetWaypoints() or {}
  self.index=2
  path:Destroy()
 end
 local wp=self.waypoints[self.index]
 while wp and (wp.Position-self.root.Position).Magnitude<3 do self.index+=1; wp=self.waypoints[self.index] end
 if wp then
  if wp.Action==Enum.PathWaypointAction.Jump then self.humanoid.Jump=true end
  self.humanoid:MoveTo(wp.Position)
 else self.humanoid:MoveTo(self.root.Position) end
end
function Brain:Step()
 if not self.model.Parent or self.humanoid.Health<=0 then return end
 local now=os.clock()
 local c=self.c
 local state,goal="Idle",nil
 if now<self.stunUntil then
  self.state="Stunned"; self.model:SetAttribute("HorrorKitState",self.state); self:Move(nil,now); return
 end
 local target,best=nil,-math.huge
 for _,p in ipairs(Players:GetPlayers()) do
  local ch=p.Character
  local root=ch and ch:FindFirstChild("HumanoidRootPart")
  local h=ch and ch:FindFirstChildOfClass("Humanoid")
  if root and h and h.Health>0 and not c.Blind and self:Visible(root,ch) then
   local distance=(root.Position-self.root.Position).Magnitude
   self.memory[p]={position=root.Position,velocity=root.AssemblyLinearVelocity,time=now}
   local score=1-distance/(c.VisionRange or 70)+0.2*(1-h.Health/math.max(h.MaxHealth,1))
   if score>best then best=score; target={root=root,h=h,ch=ch,distance=distance} end
  end
 end
 local heard=self.bus:Hear(self.root.Position,c.HearingRange or 75,3,self.model)
 if target then
  state="Chase"
  local lead=math.clamp(target.distance/25,0,1.2)
  local v=target.root.AssemblyLinearVelocity
  goal=target.root.Position+Vector3.new(v.X,0,v.Z)*lead
  self.lastKnown=target.root.Position; self.lastKnownAt=now; self.searchGoal=nil
  if target.distance<(c.AttackRange or 4) then
   state="Attack"; goal=nil
   if self.attackTarget~=target.h then self.attackTarget=target.h; self.attackAt=now+(c.Windup or 0.45) end
   if now>=self.attackAt then
    target.h:TakeDamage(c.Damage or 25)
    self.attackAt=now+(c.AttackCooldown or 2)
   end
  else self.attackTarget=nil end
 elseif heard and (not self.lastSound or heard.time>self.lastSound) then
  self.lastSound=heard.time; self.lastKnown=heard.position; self.lastKnownAt=now; self.searchGoal=nil
  state="Investigate"; goal=heard.position; self.attackTarget=nil
 elseif self.lastKnown and now-self.lastKnownAt<(c.MemorySeconds or 12) then
  state="Search"; self.attackTarget=nil
  if (self.root.Position-self.lastKnown).Magnitude>5 and not self.searchGoal then goal=self.lastKnown
  else
   if not self.searchGoal or (self.root.Position-self.searchGoal).Magnitude<4 or now>(self.searchUntil or 0) then
    local angle=self.random:NextNumber(0,math.pi*2)
    local radius=self.random:NextNumber(5,14)
    self.searchGoal=self.lastKnown+Vector3.new(math.cos(angle)*radius,0,math.sin(angle)*radius)
    self.searchUntil=now+3
   end
   goal=self.searchGoal
  end
 else
  self.attackTarget=nil; self.lastKnown=nil; self.searchGoal=nil
  local points=c.PatrolPoints or {}
  if #points>0 then
   state="Patrol"
   if self.patrol==0 or (self.root.Position-points[self.patrol]).Magnitude<4 then self.patrol=self.patrol%#points+1 end
   goal=points[self.patrol]
  end
 end
 for p,m in pairs(self.memory) do if now-m.time>20 or p.Parent~=Players then self.memory[p]=nil end end
 self.state=state
 self.model:SetAttribute("HorrorKitState",state)
 self.humanoid.WalkSpeed=state=="Chase" and (c.ChaseSpeed or 19) or (c.WalkSpeed or 8)
 self:Move(goal,now)
end
return Brain
