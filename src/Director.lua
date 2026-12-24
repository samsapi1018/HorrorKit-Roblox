-- Server-side adaptive encounter scheduler; no external services.
local Director = {}
Director.__index = Director
function Director.new(config)
 config = config or {}
 return setmetatable({config=config, tension=0, phase="Build", clock=0, phaseAge=0, nextEvent=0, events={}, last={}, random=Random.new(config.Seed or 42)}, Director)
end
function Director:Register(event)
 assert(type(event.Id)=="string" and type(event.Run)=="function")
 assert(not self.events[event.Id], "Duplicate event")
 self.events[event.Id]=event
end
function Director:Step(dt, snapshot)
 dt=math.clamp(dt,0,2)
 self.clock+=dt
 self.phaseAge+=dt
 local c=self.config
 local pressure=math.clamp(snapshot.Pressure or 0,0,1)
 local noise=math.clamp(snapshot.Noise or 0,0,1)
 local isolation=math.clamp(snapshot.Isolation or 0,0,1)
 local vulnerability=math.clamp(snapshot.Vulnerability or 0,0,1)
 local target=math.clamp(0.18+0.35*pressure+0.2*noise+0.15*isolation+0.12*vulnerability,0,1)
 self.tension+=(target-self.tension)*(1-math.exp(-dt/5))
 local nextPhase=self.phase
 if self.phase=="Build" and (self.phaseAge>= (c.BuildSeconds or 25) or self.tension>0.65) then nextPhase="Peak"
 elseif self.phase=="Peak" and (self.phaseAge >= (c.PeakSeconds or 15) or pressure>0.85) then nextPhase="Recovery"
 elseif self.phase=="Recovery" and self.phaseAge >= (c.RecoverySeconds or 20) and pressure<0.5 then nextPhase="Build" end
 if nextPhase~=self.phase then self.phase=nextPhase; self.phaseAge=0 end
 if self.clock<self.nextEvent or self.phase=="Recovery" or (snapshot.Alive or 0)==0 then return end
 local pool,total={},0
 local ids={}
 for id in pairs(self.events) do table.insert(ids,id) end
 table.sort(ids)
 for _,id in ipairs(ids) do
  local e=self.events[id]
  if (not e.Phase or e.Phase==self.phase) and self.clock-(self.last[id] or -math.huge)>=(e.Cooldown or 30) and pressure< (e.MaxPressure or 0.85) then
   local eligible=true
   if e.CanRun then local ok,value=pcall(e.CanRun,snapshot); eligible=ok and value==true end
   local weight=math.max(0,e.Weight or 1)
   if eligible and weight>0 then total+=weight; table.insert(pool,{event=e,limit=total}) end
  end
 end
 if total==0 then return end
 local pick=self.random:NextNumber(0,total)
 for _,entry in ipairs(pool) do
  if pick<=entry.limit then
   local e=entry.event
   self.last[e.Id]=self.clock
   self.nextEvent=self.clock+(c.EventInterval or 10)
   task.spawn(function() local ok,err=pcall(e.Run,snapshot); if not ok then warn("HorrorKit event",e.Id,err) end end)
   return e.Id
  end
 end
end
return Director
