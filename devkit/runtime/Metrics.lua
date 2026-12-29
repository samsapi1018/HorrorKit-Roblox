-- A fixed-size frame time window. Summarize on demand, never sort each frame.
local Metrics={}
Metrics.__index=Metrics

function Metrics.new(size)
    assert(size>=1 and size<=3600 and size%1==0)
    return setmetatable({size=size, times={}, next=1},Metrics)
end

function Metrics:push(dt)
    if dt>0 and dt<math.huge then
        self.times[self.next]=dt
        self.next=self.next%self.size+1
    end
end

function Metrics:summary()
    local n=#self.times
    if n==0 then return 0,0,0,0 end
    local sorted=table.clone(self.times)
    table.sort(sorted)
    local sum, over=0,0
    for _,v in ipairs(sorted) do
        sum+=v
        if v>1/30 then over+=1 end
    end
    return n/sum, 1000*sorted[math.ceil(n*0.95)],over,n
end

-- Read only the local avatar and optional boolean field flags. No round trip
-- or game-specific controller is needed to diagnose movement and input.
function Metrics.avatar(player)
    local rig=player.Character
    local root=rig and rig:FindFirstChild("HumanoidRootPart")
    local h=rig and rig:FindFirstChildOfClass("Humanoid")
    if not root or not root:IsA("BasePart") or not h then return "Waiting for character" end
    local p=root.Position
    local flags={}
    for _,key in ipairs({"Torch","Hidden","Reading","Winded","Boost","Powered"}) do
        if player:GetAttribute("W13"..key)==true then table.insert(flags,key) end
    end
    return ("HP %.0f   /   %.1f studs/s   /   %s\nXYZ  %.0f, %.0f, %.0f\n%s"):format(
        h.Health,root.AssemblyLinearVelocity.Magnitude,h.SeatPart and "Seated" or "On foot",
        p.X,p.Y,p.Z,#flags>0 and table.concat(flags,"  ") or "No active field flags")
end

return Metrics
