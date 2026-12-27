-- Integrates Director, EnemyBrain and NoiseBus with live server telemetry.
local Players = game:GetService("Players")
local Director = require(script.Parent.Director)
local Brain = require(script.Parent.EnemyBrain)
local NoiseBus = require(script.Parent.NoiseBus)
local Runtime = {}
Runtime.__index = Runtime

function Runtime.new(config)
 return setmetatable({director=Director.new(config), bus=NoiseBus.new(), enemies={}, samples={}, running=false},Runtime)
end

function Runtime:AddEnemy(model, config)
 assert(not self.enemies[model], "Enemy already registered")
 local brain=Brain.new(model,self.bus,config)
 self.enemies[model]=brain
 return brain
end

function Runtime:RegisterEvent(event)
 self.director:Register(event)
end

function Runtime:Snapshot(dt)
 local living, noise, vulnerability, isolation, pressure = {},0,0,0,0
 for _,p in ipairs(Players:GetPlayers()) do
  local ch=p.Character
  local root=ch and ch:FindFirstChild("HumanoidRootPart")
  local h=ch and ch:FindFirstChildOfClass("Humanoid")
  if root and h and h.Health>0 then
   table.insert(living,root)
   vulnerability+=1-h.Health/math.max(h.MaxHealth,1)
   local previous=self.samples[p]
   local speed=previous and previous.character==ch and (root.Position-previous.position).Magnitude/math.max(dt,0.01) or 0
   self.samples[p]={character=ch,position=root.Position}
   if speed>2 and speed<60 then
    local loudness=math.clamp(speed/20,0,1)
    self.bus:Emit(root.Position,12+48*loudness,ch)
    noise+=loudness
   end
  else self.samples[p]=nil end
 end
 for p in pairs(self.samples) do if p.Parent~=Players then self.samples[p]=nil end end
 for _,root in ipairs(living) do
  local nearby=false
  for _,other in ipairs(living) do
   if other~=root and (root.Position-other.Position).Magnitude<35 then nearby=true; break end
  end
  if not nearby then isolation+=1 end
  for model,brain in pairs(self.enemies) do
   if model.Parent and brain.humanoid.Health>0 and (brain.root.Position-root.Position).Magnitude<35 then pressure+=1; break end
  end
 end
 local n=math.max(#living,1)
 return {Alive=#living,Noise=noise/n,Vulnerability=vulnerability/n,Isolation=isolation/n,Pressure=pressure/n}
end

function Runtime:Start()
 if self.running then return end
 self.running=true
 self.generation=(self.generation or 0)+1
 local generation=self.generation
 task.spawn(function()
  local last=os.clock()
  while self.running and self.generation==generation do
   local now=os.clock()
   local snapshot=self:Snapshot(now-last)
   self.director:Step(now-last,snapshot)
   last=now
   for model,brain in pairs(self.enemies) do
    if not model.Parent or brain.humanoid.Health<=0 then self.enemies[model]=nil
    elseif not brain.busy then
     brain.busy=true
     task.spawn(function()
      local ok,err=pcall(function() brain:Step() end)
      brain.busy=false
      if not ok then warn("HorrorKit NPC:",err) end
     end)
    end
   end
   task.wait(0.25)
  end
 end)
end

function Runtime:Stop()
 self.running=false
 table.clear(self.samples)
end

return Runtime
