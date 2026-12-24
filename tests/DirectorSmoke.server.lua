-- Run in an isolated Studio place with Director installed.
local Director=require(game.ServerScriptService.HorrorKit.Director)
local d=Director.new({BuildSeconds=2,PeakSeconds=2,RecoverySeconds=2,EventInterval=1})
local count=0
d:Register({Id="test",Phase="Build",Cooldown=100,Run=function() count+=1 end})
local s={Alive=1,Pressure=0}
assert(d:Step(1,s)=="test")
task.wait()
assert(count==1)
d:Step(1,s); assert(d.phase=="Peak")
d:Step(2,s); assert(d.phase=="Recovery")
assert(d:Step(1,s)==nil)
d:Step(1,s); assert(d.phase=="Build")
assert(count==1)
print("Director smoke test passed")
