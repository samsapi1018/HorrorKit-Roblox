return function(import)
    import("helpers/scene").install()
    local Spec=import("runtime/Machine")
    local function event()
        local e={}
        function e:Connect(fn)
            self[fn]=true
            return {Disconnect=function() e[fn]=nil end}
        end
        function e:fire(...) for fn in pairs(self) do if type(fn)=="function" then fn(...) end end end
        return e
    end
    local now=0
    os={clock=function() return now end}
    Random={new=function() return {NextNumber=function(_,lo,hi) return (lo+hi)/2 end} end}
    RaycastParams={new=function()return {}end}
    local original=Instance.new
    function Instance.new(kind,...)
        local obj=original(kind,...)
        if kind=="BindableEvent" then
            obj.Event=event()
            function obj:Fire(...) self.Event:fire(...) end
        elseif kind=="RemoteEvent" then
            obj.OnServerEvent=event()
            function obj:FireClient(p,key,value)
                p[key]=(p[key] or 0)+1
                p.packet=value
            end
            function obj:FireAllClients() end
        elseif kind=="ProximityPrompt" then obj.Triggered=event() end
        return obj
    end
    local run={Heartbeat=event(),IsStudio=function()return true end}
    local kit=Instance.new("Folder")
    function kit:WaitForChild(name) return "runtime/"..name end
    local players=Instance.new("Players")
    players.PlayerRemoving=event()
    function players:GetPlayers()return self:GetChildren()end
    function players:GetPlayerFromCharacter()return nil end
    local tags={}
    local signals={}
    local function named(_,k) signals[k]=signals[k] or event() return signals[k] end
    tags.GetInstanceAddedSignal=named
    function tags:GetInstanceRemovedSignal(k) return named(nil,"-"..k) end
    function tags:GetTagged(name)
        local list={}
        for _,item in ipairs(workspace:GetDescendants()) do
            if item:HasTag(name) then table.insert(list,item) end
        end
        return list
    end
    workspace=Instance.new("Workspace")
    workspace.GetAttributeChangedSignal=named
    local services={Players=players,CollectionService=tags,RunService=run,PathfindingService={},
        ReplicatedStorage={WaitForChild=function()return kit end}}
    game={GetService=function(_,s)return assert(services[s],s)end}
    function workspace:Raycast()if self.wall then return {Instance=self.wall} end end
    local function character(p,x)
        p.Character=Instance.new("Model",workspace)
        Instance.new("Humanoid",p.Character).Health=100
        local root=Instance.new("Part",p.Character)
        root.Name="HumanoidRootPart"
        root.Position=Vector3.new(x,0,0)
        return root
    end
    local p,q=Instance.new("Player",players),Instance.new("Player",players)
    local a,b=character(p,-10),character(q,50)
    local function part(x)
        local o=Instance.new("Part",workspace)
        o.Position=Vector3.new(x,0,0)
        o.Anchored=true
        return o
    end
    local box=part(0)
    box.Size=Vector3.new(4,5,12)
    box.CFrame=CFrame.Angles(0,math.pi/2,0)
    assert(Spec.inside(box,Vector3.new(5,0,0)) and not Spec.inside(box,Vector3.new(0,0,3)))
    local config=Spec.defaults()
    config.Delay,config.Hold,config.Limit,config.Channel=0.5,1,0,"Blue"
    config.Cooldown,config.Audience,config.Radius=2,"Nearby",20
    Spec.bind(box,config)
    local invalid=table.clone(config)
    invalid.Chance=0/0
    assert(not pcall(Spec.bind,box,invalid) and Spec.read(box).Chance==100)
    invalid.Chance=50
    invalid.Sound="123?link"
    assert(Spec.validate(invalid))
    local g={}
    assert(not Spec.roll(invalid,g,0,Random.new()) and g.ready==2)
    invalid.Chance=100
    assert(not Spec.roll(invalid,g,1,Random.new()) and Spec.roll(invalid,g,2,Random.new()))
    local door=part(1)
    door.Transparency,door.CanCollide,door.CanQuery,door.CanTouch=0.25,true,true,false
    Spec.link(door,"Blue","Shatter")
    local light=Instance.new("PointLight",door)
    light.Enabled=true
    Spec.link(light,"Blue","Blackout")
    local decoy=part(4)
    Spec.link(decoy,"Blue","Decoy")
    local talk=part(24)
    local c=Spec.defaults()
    c.Trigger,c.Delay,c.Audience="Dialogue",0,"Party"
    Spec.bind(talk,c)
    local use=part(55)
    c.Trigger="Prompt"
    Spec.bind(use,c)
    local action=part(65)
    action:SetAttribute("W13Kind","Fuse") action:AddTag("W13Action")
    c.Trigger="Fuse"
    Spec.bind(action,c)
    local escape=part(66)
    escape:SetAttribute("W13Kind","Exit") escape:AddTag("W13Action")
    c.Trigger,c.Delay="Exit",0.3
    Spec.bind(escape,c)
    c.Delay=0
    local trigger=part(42)
    c.Trigger="Manual"
    Spec.bind(trigger,c)
    local bus={count=0}
    function bus:Emit(pos,radius,source)
        assert(pos==decoy.Position and source==decoy and radius==65)
        self.count+=1
    end
    local machines=import("runtime/MachinesServer")
    local state={runtime={bus=bus}}
    local play=import("runtime/PlayServer")
    local close=machines.start(state)
    local remote=assert(kit.W13Machines)
    local function step(dt) now+=dt run.Heartbeat:fire(dt) end
    step(0.25)
    a.Position=Vector3.zero
    step(0.2)
    assert(not p.cue and light.Enabled)
    step(0.55)
    assert(p.cue==1 and not q.cue and p.shards==1 and not light.Enabled and not door.CanCollide)
    assert(bus.count==1 and state.machineCount==1)
    step(3)
    assert(door.CanCollide and door.CanQuery and not door.CanTouch and door.Transparency==0.25)
    assert(light.Enabled and p.cue==1) -- standing still cannot reroll
    a.Position=Vector3.new(10) step(0.2)
    a.Position,b.Position=Vector3.zero,Vector3.zero
    step(0.2) step(0.6)
    assert(p.cue==2 and q.cue==1 and bus.count==2) -- both clients, one level effect
    play.Restarted:Fire()
    assert(light.Enabled and door.CanCollide and state.machineCount==0)
    step(0.2)
    a,b=character(p,24),character(q,24)
    step(1)
    assert(state.machineCount==0) -- delayed scare cannot cross a respawn
    local prompt=talk.W13Interact
    workspace.wall=door
    prompt.Triggered:fire(p)
    assert(not p.talk)
    workspace.wall=nil step(1)
    prompt.Triggered:fire(p)
    local id=p.packet.id
    remote.OnServerEvent:fire(q,id,"risk")
    remote.OnServerEvent:fire(p,id+1,"risk")
    assert(state.machineCount==0)
    remote.OnServerEvent:fire(p,id,"safe")
    remote.OnServerEvent:fire(p,id,"risk")
    assert(p.text==1 and state.machineCount==0)
    step(1) prompt.Triggered:fire(p)
    id=p.packet.id
    a.Position=Vector3.new(60)
    remote.OnServerEvent:fire(p,id,"risk")
    assert(state.machineCount==0)
    a.Position=Vector3.new(24) step(1)
    prompt.Triggered:fire(p)
    step(13)
    remote.OnServerEvent:fire(p,id+1,"risk")
    assert(state.machineCount==0 and p.close==1)
    prompt.Triggered:fire(p)
    id=p.packet.id
    remote.OnServerEvent:fire(p,id,"risk")
    remote.OnServerEvent:fire(p,id,"risk")
    assert(p.cue==3 and q.cue==2 and state.machineCount==1)
    step(2)
    use.W13Interact.Triggered:fire(p)
    assert(state.machineCount==1)
    a.Position=use.Position step(1)
    use.W13Interact.Triggered:fire(p)
    assert(state.machineCount==2)
    play.Actions:Fire(p,action,"Door")
    assert(state.machineCount==2)
    play.Actions:Fire(p,action,"Fuse")
    assert(state.machineCount==3)
    assert(machines.trigger(trigger,p) and not machines.trigger(trigger,q))
    assert(not machines.trigger(action,p) and state.machineCount==4)
    assert(state.previewMachine(p) and p.packet.preview and state.machineCount==4)
    workspace:SetAttribute("W13Phase","Retry")
    signals.W13Phase:fire()
    assert(not machines.trigger(trigger,p) and state.machineCount==0)
    workspace:SetAttribute("W13Phase","Running")
    assert(not machines.trigger(trigger,p)) -- spectator
    p:SetAttribute("W13Slot",1)
    assert(machines.trigger(trigger,p))
    workspace:SetAttribute("W13Phase","Complete")
    signals.W13Phase:fire()
    play.Actions:Fire(p,action,"Fuse")
    play.Actions:Fire(p,escape,"Exit")
    assert(state.machineCount==0)
    step(0.4)
    assert(state.machineCount==1 and state.lastEvent=="Cue / "..escape.Name)
    players.PlayerRemoving:fire(q)
    signals["-W13Machine"]:fire(talk)
    assert(not talk.W13Interact)
    close()
    assert(not kit.W13Machines and not machines.trigger(trigger,p) and not use.W13Interact)
    -- Replacement deadlines never overwrite the original baseline.
    local stage=import("runtime/StageServer").new(bus)
    stage:apply(door,"Open",0,1)
    stage:apply(door,"Open",0.8,1)
    stage:tick(1.1) assert(not door.CanCollide)
    stage:tick(2) assert(door.CanCollide and door.Transparency==0.25)
    stage:apply(door,"Seal",3,0)
    stage:tick(999) assert(door.Transparency==0)
    stage:reset() assert(door.Transparency==0.25)
end
