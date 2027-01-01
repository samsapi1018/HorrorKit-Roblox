-- Only created on Studio servers. There is no test remote in a live game.
local Console={}
function Console.start(state)
    local Run=game:GetService("RunService")
    assert(Run:IsStudio() and Run:IsServer(),"Studio server required")
    local Players=game:GetService("Players")
    local kit=game:GetService("ReplicatedStorage").Ward13Kit
    local Rig=require(kit.TrainingRig)
    local Profiles=require(kit.Profiles)
    local Play=require(script.Parent.PlayServer)
    local runtime=state.runtime
    local remote=Instance.new("RemoteEvent")
    remote.Name="StudioProbe"
    local sessions, dummies={},{}
    local function clear(p)
        local dummy=dummies[p]
        if dummy then
            runtime:RemoveEnemy(dummy)
            dummy:Destroy()
            dummies[p]=nil
        end
    end
    local function remove(p)
        sessions[p]=nil
        clear(p)
    end
    local function simulate(p,name)
        if name~="Listener" and name~="Hunter" then return "Select a test profile" end
        local char=p.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root then return "Wait for spawn" end
        local start=(root.CFrame*CFrame.new(0,6,-14)).Position
        local ray=RaycastParams.new()
        ray.FilterType=Enum.RaycastFilterType.Exclude
        ray.FilterDescendantsInstances={char,dummies[p]}
        ray.RespectCanCollide=true
        local hit=workspace:Raycast(start,-Vector3.yAxis*24,ray)
        if not hit then return "No floor 14 studs ahead" end
        clear(p)
        local pos=hit.Position+Vector3.yAxis*3.1
        local flat=(root.Position-pos)*Vector3.new(1,0,1)
        local config=Profiles.defaults(name)
        config.Damage=0
        local dummy=Rig.new(CFrame.lookAt(pos,pos+flat),name,config)
        dummies[p]=dummy
        dummy.Parent=workspace
        return "Training rig / 0 damage"
    end
    local function dispatch(p,command,value)
        if not Run:IsStudio() or type(command)~="string" then return end
        local now=os.clock()
        local s=sessions[p] or {last=-1}
        sessions[p]=s
        if command=="watch" then s.watch=value==true return end
        if now-s.last<0.35 then return end
        s.last=now
        local result
        if command=="previewCue" and state.previewMachine then result=state.previewMachine(p)
        elseif command=="resetCues" and state.resetMachines then
            state.resetMachines()
            result="Rearmed all machines and restored level outputs."
        elseif command=="retry" then result=Play:Fail()
        elseif command=="restart" then result=Play:Restart()
        elseif command=="chapter" and type(value)=="string" and #value<=40 then result=Play:SetCheckpoint(value)
        elseif command=="spawn" then result=simulate(p,value)
        elseif command=="clear" then clear(p) result="Training rig removed"
        elseif command=="noise" then
            local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then runtime.bus:Emit(r.Position,60,p) result="Player noise / 60 studs" end
        end
        if result then remote:FireClient(p,"notice",result) end
    end
    local function inspect(p)
        local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        local best,distance,count=nil,math.huge,0
        for model,b in pairs(runtime.enemies) do
            count+=1
            if root and model.Parent and b.root.Parent then
                local d=(b.root.Position-root.Position).Magnitude
                if d<distance then best,distance=b,d end
            end
        end
        local director=runtime.director
        local packet={
            phase=director.phase, tension=director.tension, last=state.lastEvent, cues=state.machineCount or 0,
            count=count, sounds=runtime.bus.sequence, active=runtime.running,
        }
        if best and distance<=350 then
            local nav=best.navigator
            local points={}
            if nav.points then
                for i=nav.index,math.min(#nav.points,nav.index+31) do table.insert(points,nav.points[i].Position) end
            elseif best.goal then table.insert(points,best.goal) end
            packet.actor={
                rig=best.model, name=best.model.Name, state=best.state, distance=distance,
                cf=best.root.CFrame, memory=best.lastKnown, failures=nav.failures, path=points,
                age=best.lastKnownAt and os.clock()-best.lastKnownAt,
                target=best.focus and best.focus.Parent and best.focus.Parent.Name,
                settings={VisionRange=best.c.VisionRange,FOV=best.c.FOV,
                    HearingRange=best.c.HearingRange,Blind=best.c.Blind},
            }
        end
        remote:FireClient(p,"probe",packet)
    end
    local delta=0
    local tick=Run.Heartbeat:Connect(function(dt)
        delta+=dt
        if delta<0.35 then return end
        delta=0
        for p,s in pairs(sessions) do if s.watch and p.Parent==Players then inspect(p) end end
    end)
    local closing=Players.PlayerRemoving:Connect(remove)
    remote.OnServerEvent:Connect(dispatch)
    remote.Parent=kit
    return function()
        tick:Disconnect()
        closing:Disconnect()
        remote:Destroy()
        for p in pairs(dummies) do clear(p) end
    end
end
return Console
