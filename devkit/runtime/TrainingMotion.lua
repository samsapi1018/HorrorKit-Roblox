-- A local gait for generated rigs while testing an encounter without uploaded
-- animations. Binding clips in Cinematic gives the Animator full control.
local Motion={}

function Motion.pose(state,speed,phase,t)
    local stride=math.min(speed/13,1)
    local attack=state=="Attack" and 1 or 0
    local stunned=state=="Stunned" and 1 or 0
    local step=math.sin(phase)*stride*0.66
    local breathe=0.04*math.sin(t*3)
    local twitch=state=="Idle" and 0.035*math.sin(t*19) or 0
    return step, 0.16+1.05*attack+0.22*stride-stunned*0.5+breathe,
        0.12*stride+0.32*attack+0.65*stunned+breathe, twitch
end

function Motion.start()
    local tags=game:GetService("CollectionService")
    local rigs={}
    local function clear(rig)
        local data=rigs[rig]
        if data and data.last then
            for _,joint in pairs(data.joints) do
                if joint.Parent then joint.Transform=CFrame.identity end
            end
        end
        rigs[rig]=nil
    end
    local function watch(rig)
        if rig:IsA("Model") and not rigs[rig] then rigs[rig]={phase=0} end
    end
    local new=tags:GetInstanceAddedSignal("W13Training"):Connect(watch)
    local lost=tags:GetInstanceRemovedSignal("W13Training"):Connect(clear)
    for _,rig in ipairs(tags:GetTagged("W13Training")) do watch(rig) end
    local function animate(rig,data,cam,dt,time)
        local root=rig.PrimaryPart
        if not root or not rig:IsDescendantOf(workspace) then return end
        if rig:HasTag("W13Rig") then
            if data.last then clear(rig) watch(rig) end
            return
        end
        if (root.Position-cam.CFrame.Position).Magnitude>260 then return end
        if not data.joints then
            local torso=rig:FindFirstChild("Torso")
            if not torso then return end
            local joints={}
            for _,name in ipairs({"Left Hip","Right Hip","Left Shoulder","Right Shoulder","Neck"}) do
                local joint=torso:FindFirstChild(name)
                if not joint or not joint:IsA("Motor6D") then return end
                joints[name]=joint
            end
            data.joints=joints
        end
        local joints=data.joints
        local speed=(root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude
        local state=rig:GetAttribute("HorrorKitState")
        data.phase=(data.phase+math.min(16,speed*0.92)*dt)%(2*math.pi)
        local step,reach,bow,twitch=Motion.pose(state,speed,data.phase,time)
        data.last=true
        joints["Left Hip"].Transform=CFrame.Angles(step,0,0)
        joints["Right Hip"].Transform=CFrame.Angles(-step,0,0)
        joints["Left Shoulder"].Transform=CFrame.Angles(reach-step*0.58,0,-0.1)
        joints["Right Shoulder"].Transform=CFrame.Angles(reach+step*0.58,0,0.1)
        joints.Neck.Transform=CFrame.Angles(-bow,twitch,-0.12+twitch)
    end
    local update=game:GetService("RunService").PreSimulation:Connect(function(dt)
        local cam=workspace.CurrentCamera
        if not cam then return end
        local now=os.clock()
        for rig,data in pairs(rigs) do animate(rig,data,cam,dt,now) end
    end)
    return function()
        new:Disconnect()
        lost:Disconnect()
        update:Disconnect()
        for rig in pairs(rigs) do clear(rig) end
    end
end

return Motion
