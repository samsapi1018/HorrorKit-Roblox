-- Exercise a real Navigator instance through the friendly NPC controller.
return function(import)
    import("helpers/scene").install()
    workspace=Instance.new("Workspace")
    local rig=Instance.new("Model",workspace)
    local body=Instance.new("Humanoid",rig)
    local point=Instance.new("Part",rig)
    rig.PrimaryPart=point
    function rig:PivotTo(frame) point.CFrame=frame end
    function point:SetNetworkOwner()self.owned=true end
    body.WalkSpeed,body.Health=16,100
    function body:MoveTo(goal) self.goal=goal end
    local paths={count=0}
    function paths:CreatePath()
        self.count+=1
        local path={Status=Enum.PathStatus.Success,Blocked={Connect=function()return {Disconnect=function()end}end}}
        function path:ComputeAsync(origin,goal)self.points={{Position=origin},{Position=goal}} end
        function path:GetWaypoints()return self.points end
        function path:Destroy()self.dead=true end
        paths.last=path
        return path
    end
    task={spawn=function(fn)fn()end}
    game={GetService=function(_,s)assert(s=="PathfindingService")return paths end}
    local random={NextNumber=function(_,a,b)return (a+b)/2 end}
    local guide=import("runtime/GuideServer").new(rig,point,20,random)
    assert(body.WalkSpeed==6 and point.owned)
    guide.step(0,{})
    assert(paths.count==1 and body.goal.Magnitude<=20 and body.goal.Magnitude>=7)
    guide.step(1,{Vector3.new(12,0,0)})
    assert(paths.last.dead and body.goal.Magnitude==0)
    guide.step(2.5,{})
    assert(paths.count==1)
    guide.step(3.1,{})
    assert(paths.count==2)
    point.Position=Vector3.new(4,0,0)
    guide.reset()
    assert(point.Position.Magnitude==0)
    guide.destroy()
    assert(body.WalkSpeed==16)
end
