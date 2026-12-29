-- Exercise tagged enemies and the Studio/live boundary with the actual
-- EncounterRuntime, tactical brain, Director, PlayServer and ConsoleServer.
return function(import)
    import("helpers/scene").install()
    local function signal()
        local event={}
        function event:Connect(fn)
            local link={fn=fn}
            function link:Disconnect() self.fn=nil end
            table.insert(self,link)
            return link
        end
        function event:fire(...)
            for _,link in ipairs(self) do if link.fn then link.fn(...) end end
        end
        return event
    end
    local original=Instance.new
    function Instance.new(class,...)
        local obj=original(class,...)
        if class=="BindableEvent" then
            obj.Event=signal()
            obj.Fire=function(self,...) self.Event:fire(...) end
        elseif class=="Humanoid" then
            obj.Health,obj.WalkSpeed=100,16
        elseif class=="RemoteEvent" then
            obj.OnServerEvent=signal()
            function obj:FireClient(player,kind,value) player[kind]=value end
        end
        obj.AncestryChanged,obj.ChildAdded,obj.ChildRemoved=signal(),signal(),signal()
        return obj
    end
    function Instance:FindFirstChildOfClass(class)
        for _,obj in ipairs(self:GetChildren()) do if obj:IsA(class) then return obj end end
    end
    function Instance:GetFullName() return self.Name end
    function Instance:PivotTo(cf) self.PrimaryPart.CFrame=cf end
    local events={}
    local function named(tag)
        events[tag]=events[tag] or signal()
        return events[tag]
    end
    workspace=Instance.new("Workspace")
    function workspace:GetAttributeChangedSignal(name) return named(name) end
    local function phase(value)
        workspace:SetAttribute("W13Phase",value)
        named("W13Phase"):fire()
    end
    local tags={
        GetInstanceAddedSignal=function(_,tag) return named("+"..tag) end,
        GetInstanceRemovedSignal=function(_,tag) return named("-"..tag) end,
    }
    function tags:GetTagged(tag)
        local list={}
        for _,obj in ipairs(workspace:GetDescendants()) do if obj:HasTag(tag) then table.insert(list,obj) end end
        return list
    end
    local kit=Instance.new("Folder")
    kit.TrainingRig,kit.Profiles="runtime/TrainingRig","runtime/Profiles"
    function kit:WaitForChild(name) return "runtime/"..name end
    local players={PlayerRemoving=signal(),GetPlayers=function()return {} end,GetPlayerFromCharacter=function()return nil end}
    local run={studio=false,IsStudio=function(self)return self.studio end,IsServer=function()return true end,Heartbeat=signal()}
    local storage={WaitForChild=function()return kit end,Ward13Kit=kit}
    local services={Players=players,ReplicatedStorage=storage,CollectionService=tags,PathfindingService={},RunService=run}
    game={GetService=function(_,name) return assert(services[name],name) end}
    local queued={}
    task={spawn=function(f) table.insert(queued,f) end,wait=function() error("no live scheduler") end}
    RaycastParams={new=function()return {} end}
    Random={new=function() return {} end}
    local prior=typeof
    typeof=function(x)
        if type(x)=="table" and x.X then return "Vector3" end
        if type(x)=="table" and x.ClassName then return "Instance" end
        return prior(x)
    end
    local profile=import("runtime/Profiles")
    local rig=import("runtime/TrainingRig")
    local model=rig.new(CFrame.new(1,3,0),"Hunter",profile.defaults("Hunter"),"A")
    model.Parent=workspace
    for _,key in ipairs({"03","01","02"}) do
        local node=Instance.new("Part",workspace)
        node.Name=key
        node.Position=Vector3.new(tonumber(key),0,0)
        node:SetAttribute("W13Group",key=="02" and "B" or "A")
        node:AddTag("W13Patrol")
    end
    local Encounters=import("runtime/EncountersServer")
    local close,state=Encounters.start()
    local runtime=state.runtime
    local brain=assert(runtime.enemies[model])
    assert(#brain.c.PatrolPoints==2 and brain.c.PatrolPoints[1].X==1 and brain.c.PatrolPoints[2].X==3)
    assert(runtime.running and #queued==1)
    local player=Instance.new("Player")
    players._children={} player.Parent=players
    player.Character=Instance.new("Model",workspace)
    Instance.new("Part",player.Character).Name="HumanoidRootPart"
    local Console=import("runtime/ConsoleServer")
    assert(not pcall(Console.start,state) and not kit.StudioProbe)
    run.studio=true
    local detach=Console.start(state)
    local remote=assert(kit.StudioProbe)
    remote.OnServerEvent:fire(player,"watch",true)
    run.Heartbeat:fire(0.5)
    assert(player.probe.actor.rig==model and player.probe.count==1)
    assert(player.probe.actor.settings.Blind==false)
    local part=Instance.new("Part",workspace)
    import("runtime/PlayServer").Actions:Fire(player,part,"Door")
    assert(runtime.bus.sequence==1 and runtime.bus.items[1].radius==38)
    model:PivotTo(CFrame.new(60,20,40))
    phase("Retry")
    assert(not runtime.running and #runtime.bus.items==0 and model.PrimaryPart.Position.X==1)
    phase("Running")
    assert(runtime.running and runtime.director.phase=="Recovery")
    model:PivotTo(CFrame.new(70,20,40))
    runtime.director.last.Knock=47
    import("runtime/PlayServer").Restarted:Fire()
    assert(runtime.running and runtime.director.phase=="Build" and not runtime.director.last.Knock)
    assert(model.PrimaryPart.Position.X==1 and state.lastEvent=="Reset")
    named("-W13Enemy"):fire(model)
    assert(brain.destroyed and next(runtime.enemies)==nil)
    named("+W13Enemy"):fire(model)
    assert(runtime.enemies[model])
    detach()
    assert(not kit.StudioProbe)
    close()
    assert(runtime.destroyed and next(runtime.enemies)==nil)
end
