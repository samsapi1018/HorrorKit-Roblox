-- One scheduler per place. The sole client request is a response to a
-- short-lived conversation issued by this server to this player and character.
local Players=game:GetService("Players")
local Tags=game:GetService("CollectionService")
local Run=game:GetService("RunService")
local kit=game:GetService("ReplicatedStorage"):WaitForChild("Ward13Kit")
local Spec=require(kit:WaitForChild("Machine"))
local Stage=require(script.Parent.StageServer)
local Guide=require(script.Parent.GuideServer)
local Play=require(script.Parent.PlayServer)
local Machines={}
local active

local function running()
    local phase=workspace:GetAttribute("W13Phase")
    return phase==nil or phase=="Running"
end
local function avatar(p)
    if not p or p.Parent~=Players or (workspace:GetAttribute("W13Phase") and not p:GetAttribute("W13Slot")) then return end
    local model=p.Character
    local h=model and model:FindFirstChildOfClass("Humanoid")
    local root=model and model:FindFirstChild("HumanoidRootPart")
    if h and h.Health>0 and root and root:IsA("BasePart") and model:IsDescendantOf(workspace) then return root end
end

local function exists(m)
    return m.host:IsDescendantOf(workspace) and m.point:IsDescendantOf(workspace)
        and (not m.npc or (m.npc.Parent==m.host and m.npc.Health>0))
end
local function canUse(m,p)
    local root=avatar(p)
    if not root or not running() or not exists(m) or not m.config.Enabled then return false end
    local origin=p.Character:FindFirstChild("Head") or root
    local d=m.point.Position-origin.Position
    if d.Magnitude>11 then return false end
    local ray=RaycastParams.new()
    ray.FilterType=Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances={p.Character}
    ray.RespectCanCollide=true
    local hit=workspace:Raycast(origin.Position,d,ray)
    return not hit or hit.Instance==m.host or hit.Instance:IsDescendantOf(m.host)
end

-- Trusted server code may trigger a Manual machine after validating an action.
function Machines.trigger(host,p)
    return active~=nil and active(host,p,"Manual")
end

function Machines.start(state)
    assert(not active and not kit:FindFirstChild("W13Machines"),"Machines already started")
    local remote=Instance.new("RemoteEvent")
    remote.Name="W13Machines"
    local stage=Stage.new(state.runtime.bus)
    local links,records,outputs,rooms={}, {}, {}, {}
    local sessions,lastUse,quietUntil={}, {}, {}
    local serial=0
    local random=Random.new(workspace:GetAttribute("W13Seed") or 42)
    local function listen(signal,fn) table.insert(links,signal:Connect(fn)) end

    local function cue(m,p,preview)
        local c=m.config
        if c.Style=="None" then return end
        remote:FireClient(p,"cue",{style=c.Style,length=c.Length,intensity=c.Intensity/100,
            sound=c.Sound,image=c.Image,preview=preview==true})
    end

    local function fire(m,p,now)
        local c=m.config
        local shards={}
        for obj,mode in pairs(outputs[c.Channel] or {}) do
            if obj:IsDescendantOf(workspace) and not Spec.checkOutput(obj,c.Channel,mode) then
                local bits=stage:apply(obj,mode,now,c.Hold)
                if bits and #shards<12 then table.insert(shards,bits) end
            end
        end
        for _,other in ipairs(Players:GetPlayers()) do
            local root=avatar(other)
            if not root then continue end
            local distance=(root.Position-m.point.Position).Magnitude
            if #shards>0 and distance<160 then remote:FireClient(other,"shards",shards) end
            local recipient=other==p or c.Audience=="Party" or (c.Audience=="Nearby" and distance<=c.Radius)
            if recipient and c.Style~="None" and now>=(quietUntil[other] or 0) then
                quietUntil[other]=now+c.Length+0.6
                cue(m,other)
            end
        end
        state.lastEvent="Cue / "..m.host.Name
        state.machineCount+=1
    end

    local function request(host,p,kind)
        local m=records[host]
        local ending=kind=="Exit" and workspace:GetAttribute("W13Phase")=="Complete"
        if not m or m.config.Trigger~=kind or (not running() and not ending) or not avatar(p) or not exists(m) then return false end
        local key=m.config.Audience=="Player" and p or m
        local gate=m.gates[key] or {}
        m.gates[key]=gate
        local now=os.clock()
        if gate.waiting or not Spec.roll(m.config,gate,now,random) then return false end
        if m.config.Delay==0 then
            fire(m,p,now)
        else
            gate.waiting={time=now+m.config.Delay,player=p,life=p.Character,chapter=workspace:GetAttribute("W13Chapter")}
        end
        return true
    end
    local function attempt(m,p)
        local now=os.clock()
        if now<(lastUse[p] or 0) then return end
        lastUse[p]=now+0.35
        if not canUse(m,p) then return end
        local c=m.config
        if c.Trigger=="Prompt" then request(m.host,p,"Prompt") return end
        serial+=1
        sessions[p]={record=m,life=p.Character,id=serial,expires=now+12}
        remote:FireClient(p,"talk",{id=serial,line=c.Line,risk=c.Risk,safe=c.Safe})
    end
    listen(remote.OnServerEvent,function(p,id,choice)
        local s=sessions[p]
        if not s or id~=s.id or (choice~="safe" and choice~="risk") then return end
        sessions[p]=nil
        local m=s.record
        if os.clock()>=s.expires or m~=records[m.host] or p.Character~=s.life or not canUse(m,p) then return end
        if choice=="safe" then
            remote:FireClient(p,"text",m.config.Reply)
        elseif not request(m.host,p,"Dialogue") then
            remote:FireClient(p,"text","Nothing moved.")
        end
    end)

    local function bind(host)
        if records[host] or not host:IsDescendantOf(workspace) then return end
        local c,err=Spec.read(host)
        err=err or Spec.checkHost(host,c)
        if err then warn("[Ward 13] Skipped machine",host,err) return end
        if not c.Enabled or (host:IsA("Model") and Players:GetPlayerFromCharacter(host)) then return end
        local point=host:IsA("Model") and host.HumanoidRootPart or host
        local m={host=host,point=point,config=c,gates={},inside={}}
        if host:IsA("Model") then
            m.npc=host:FindFirstChildOfClass("Humanoid")
            if c.Wander>0 then m.guide=Guide.new(host,point,c.Wander,random) end
        end
        records[host]=m
        remote:SetAttribute("HasMachines",true)
        if c.Trigger=="Enter" then rooms[m]=true end
        if c.Trigger=="Prompt" or c.Trigger=="Dialogue" then
            local use=Instance.new("ProximityPrompt")
            use.Name="W13Interact"
            use.ActionText=c.Trigger=="Prompt" and "Inspect" or "Talk"
            use.ObjectText=host.Name
            use.MaxActivationDistance=9
            use.HoldDuration=0.2
            use.RequiresLineOfSight=false
            use.Triggered:Connect(function(p) if records[host]==m then attempt(m,p) end end)
            use.Parent=point
            m.prompt=use
        end
    end
    local function remove(host)
        local m=records[host]
        if not m then return end
        rooms[m],records[host]=nil,nil
        if not next(records) then remote:SetAttribute("HasMachines",false) end
        if m.guide then m.guide.destroy() end
        if m.prompt then m.prompt:Destroy() end
        for p,s in pairs(sessions) do
            if s.record==m then sessions[p]=nil remote:FireClient(p,"close") end
        end
    end
    local function addOutput(obj)
        local channel,mode=obj:GetAttribute("W13Channel"),obj:GetAttribute("W13OutputMode")
        if not Spec.checkOutput(obj,channel,mode) then
            outputs[channel]=outputs[channel] or {}
            outputs[channel][obj]=mode
        end
    end
    local function dropOutput(obj)
        for _,group in pairs(outputs) do group[obj]=nil end
        stage:release(obj)
    end
    local function watch(tag,add,drop)
        listen(Tags:GetInstanceAddedSignal(tag),add)
        listen(Tags:GetInstanceRemovedSignal(tag),drop)
        for _,obj in ipairs(Tags:GetTagged(tag)) do add(obj) end
    end
    watch("W13Output",addOutput,dropOutput)
    watch("W13Machine",bind,remove)
    listen(Play.Actions.Event,function(p,obj,kind) request(obj,p,kind) end)
    local function reset()
        stage:reset()
        table.clear(sessions)
        table.clear(quietUntil)
        table.clear(lastUse)
        for _,m in pairs(records) do
            table.clear(m.gates)
            table.clear(m.inside)
            if m.guide then m.guide.reset() end
        end
        remote:FireAllClients("reset")
        state.machineCount=0
    end
    listen(Play.Restarted.Event,reset)
    listen(workspace:GetAttributeChangedSignal("W13Phase"),function() if not running() then reset() end end)
    listen(Players.PlayerRemoving,function(p)
        sessions[p],lastUse[p],quietUntil[p]=nil,nil,nil
        for _,m in pairs(records) do m.gates[p],m.inside[p]=nil,nil end
    end)
    local elapsed=0
    listen(Run.Heartbeat,function(dt)
        elapsed+=dt
        if elapsed<0.1 then return end
        elapsed=0
        local now=os.clock()
        stage:tick(now)
        local playing=running()
        if not next(records) or (not playing and workspace:GetAttribute("W13Phase")~="Complete") then return end
        local positions={}
        for _,p in ipairs(Players:GetPlayers()) do
            local root=avatar(p)
            if root then positions[p]=root.Position end
        end
        for p,s in pairs(sessions) do
            if now>=s.expires or p.Character~=s.life or not positions[p] or not exists(s.record)
                or (positions[p]-s.record.point.Position).Magnitude>12 then
                sessions[p]=nil
                remote:FireClient(p,"close")
            end
        end
        for _,m in pairs(records) do
            if not playing and m.config.Trigger~="Exit" then continue end
            if m.guide and exists(m) then m.guide.step(now,positions) end
            if rooms[m] then
                for p in pairs(m.inside) do if not positions[p] then m.inside[p]=nil end end
                for p,pos in pairs(positions) do
                    if exists(m) and Spec.inside(m.point,pos) then
                        if m.inside[p]~=p.Character then
                            m.inside[p]=p.Character
                            request(m.host,p,"Enter")
                        end
                    else
                        m.inside[p]=nil
                    end
                end
            end
            for _,gate in pairs(m.gates) do
                local pending=gate.waiting
                if pending and now>=pending.time then
                    gate.waiting=nil
                    local p=pending.player
                    if exists(m) and positions[p] and p.Character==pending.life and workspace:GetAttribute("W13Chapter")==pending.chapter then
                        fire(m,p,now)
                    else
                        gate.count-=1
                    end
                end
            end
        end
    end)
    if Run:IsStudio() then
        state.previewMachine=function(p)
            local root=avatar(p)
            if not root then return "Wait for a live player." end
            local best,dist=nil,math.huge
            for _,m in pairs(records) do
                if exists(m) and m.config.Style~="None" then
                    local d=(root.Position-m.point.Position).Magnitude
                    if d<dist then best,dist=m,d end
                end
            end
            if not best then return "No active visual machines." end
            cue(best,p,true)
            return "Preview / "..best.host.Name.." / no level changes"
        end
        state.resetMachines=reset
    end
    state.machineCount=0
    active=request
    remote.Parent=kit
    return function()
        active=nil
        for _,link in ipairs(links) do link:Disconnect() end
        for host in pairs(records) do remove(host) end
        reset()
        state.previewMachine,state.resetMachines=nil,nil
        remote:Destroy()
    end
end
return Machines
