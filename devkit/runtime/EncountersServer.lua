-- All perception, damage and pacing are owned by HorrorKit in ServerScriptService.
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Runtime = require(script.Parent.HorrorKit.EncounterRuntime)
local Look = require(script.Parent.LookServer)
local Play = require(script.Parent.PlayServer)
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Ward13Kit")
local Profiles = require(shared:WaitForChild("Profiles"))
local Encounters = {}

local function tagged(name,kind)
    local list={}
    for _,obj in ipairs(Collection:GetTagged(name)) do
        if obj:IsA(kind) and obj:IsDescendantOf(workspace) then table.insert(list,obj) end
    end
    table.sort(list,function(a,b) return a:GetFullName()<b:GetFullName() end)
    return list
end

local function settings(rig)
    local c = Profiles.read(rig)
    local group = rig:GetAttribute("W13Group") or ""
    if not c.Blind then
        c.PatrolPoints = {}
        for _,mark in ipairs(tagged("W13Patrol","BasePart")) do
            if (mark:GetAttribute("W13Group") or "") == group then
                table.insert(c.PatrolPoints,mark.Position)
            end
        end
    end
    return c
end

local function nearest(points)
    local best, distance = nil,120
    for _,p in ipairs(Players:GetPlayers()) do
        local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if root then
            for _,part in ipairs(points) do
                local d=(root.Position-part.Position).Magnitude
                if d < distance then best,distance=part,d end
            end
        end
    end
    return best
end

function Encounters.start()
    local runtime=Runtime.new(Profiles.read(workspace,true))
    local state={runtime=runtime, lastEvent="none"}
    local links, tracked, dimmed = {}, {}, {}
    local function listen(signal,fn)
        table.insert(links,signal:Connect(fn))
    end
    local function forget(model)
        local t=tracked[model]
        if not t then return end
        for _,connection in ipairs(t) do connection:Disconnect() end
        tracked[model]=nil
        runtime:RemoveEnemy(model)
    end
    local function watch(model)
        if not model:IsA("Model") or tracked[model] then return end
        local t={}
        tracked[model]=t
        local function refresh()
            if not tracked[model] or runtime.destroyed then return end
            local h=model:FindFirstChildOfClass("Humanoid")
            local root=model:FindFirstChild("HumanoidRootPart")
            local ready=model:IsDescendantOf(workspace) and root and root:IsA("BasePart")
                and not root.Anchored and h and h.Health>0 and not model:HasTag("HKEnemy")
                and not Players:GetPlayerFromCharacter(model)
            local brain=runtime.enemies[model]
            if brain and (not ready or brain.root~=root or brain.humanoid~=h) then
                runtime:RemoveEnemy(model)
            end
            if ready and not runtime.enemies[model] then
                local ok,err=pcall(function()
                    runtime:AddEnemy(model,settings(model))
                    t.home=model:GetPivot()
                end)
                if not ok then warn("[Ward 13] Rig setup failed",model,err) end
            end
        end
        table.insert(t,model.AncestryChanged:Connect(refresh))
        table.insert(t,model.ChildAdded:Connect(refresh))
        table.insert(t,model.ChildRemoved:Connect(refresh))
        refresh()
    end
    listen(Collection:GetInstanceAddedSignal("W13Enemy"),watch)
    listen(Collection:GetInstanceRemovedSignal("W13Enemy"),forget)
    for _,rig in ipairs(Collection:GetTagged("W13Enemy")) do watch(rig) end

    local function restore()
        for light,level in pairs(dimmed) do
            if light.Parent then light.Brightness=level end
            dimmed[light]=nil
        end
    end
    local function currentLights()
        return tagged("W13Flicker","Light")
    end
    runtime:RegisterEvent({
        Id="Brownout",Phase="Build",Cooldown=25,
        CanRun=function() return #currentLights()>0 end,
        Run=function()
            if not runtime.running then return end
            state.lastEvent="Brownout"
            local generation=runtime.generation
            for _,light in ipairs(currentLights()) do
                if light.Enabled then dimmed[light]=light.Brightness end
            end
            for _,v in ipairs({0.15,0.8,0.03,0.6,0.11}) do
                if generation~=runtime.generation then return end
                for light,level in pairs(dimmed) do if light.Parent then light.Brightness=level*v end end
                task.wait(0.11)
            end
            if generation==runtime.generation then restore() end
        end,
    })
    runtime:RegisterEvent({
        Id="Knock",Phase="Peak",Cooldown=30,MaxPressure=0.55,
        CanRun=function() return nearest(tagged("W13Scare","BasePart"))~=nil end,
        Run=function()
            if not runtime.running then return end
            local point=nearest(tagged("W13Scare","BasePart"))
            if point then
                -- A decoy moves a listener toward a point, never toward a hidden player.
                runtime.bus:Emit(point.Position,45,point)
                Look.cue(point.Position,"Knock")
                state.lastEvent="Knock"
            end
        end,
    })
    local radii={Door=38,Circuit=56,Search=18,Fuse=24,Crash=80}
    listen(Play.Actions.Event,function(p,part,kind)
        local radius=radii[kind]
        if runtime.running and part.Parent and radius then
            runtime.bus:Emit(part.Position,radius,p)
            Look.cue(part.Position,kind)
        end
    end)
    local function rewind(fresh)
        runtime:Stop()
        restore()
        -- During a wipe, reset both pursuit memory and the physical rigs.
        for model,brain in pairs(runtime.enemies) do
            local home=tracked[model] and tracked[model].home
            if home and model.Parent and brain.root.Parent then
                brain.root.AssemblyLinearVelocity=Vector3.zero
                brain.root.AssemblyAngularVelocity=Vector3.zero
                model:PivotTo(home)
            end
        end
        local d=runtime.director
        d.phase,d.phaseAge,d.tension,d.nextEvent="Recovery",0,0,d.clock
        if fresh then
            d.phase,d.clock,d.nextEvent,d.last="Build",0,0,{}
            d.random=Random.new(d.config.Seed or 42)
            for _,brain in pairs(runtime.enemies) do brain.cooldownUntil=0 end
        end
        state.lastEvent="Reset"
    end
    local function phaseChanged()
        local phase=workspace:GetAttribute("W13Phase")
        if phase==nil or phase=="Running" then
            runtime:Start()
        else
            rewind(false)
        end
    end
    listen(Play.Restarted.Event,function()
        if runtime.destroyed then return end
        rewind(true)
        if workspace:GetAttribute("W13Phase")=="Running" then runtime:Start() end
    end)
    listen(workspace:GetAttributeChangedSignal("W13Phase"),phaseChanged)
    phaseChanged()
    local function cleanup()
        for _,c in ipairs(links) do c:Disconnect() end
        for m in pairs(tracked) do forget(m) end
        runtime:Destroy()
        restore()
    end
    return cleanup,state
end
return Encounters
