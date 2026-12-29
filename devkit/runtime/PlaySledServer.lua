-- Physical suspension uses three snow probes, one suspension force at the
-- assembly centre and an orientation servo. The server never accepts poses.
local Sled = {}
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Drive = require(RS:WaitForChild("Ward13Kit"):WaitForChild("PlayDrive"))
local UP = Vector3.new(0, 1, 0)

local function horizontal(v)
    local flat = Vector3.new(v.X, 0, v.Z)
    return flat.Magnitude > 0.001 and flat.Unit or Vector3.new(0, 0, -1)
end

local function owner(seat)
    if seat:CanSetNetworkOwnership() then seat:SetNetworkOwner(nil) end
end

local function build(seat)
    assert(seat:IsA("VehicleSeat") and not seat.Anchored, "W13Sled needs an unanchored VehicleSeat")
    local a = Instance.new("Attachment")
    a.Name = "Track"
    a.Parent = seat
    local spring = Instance.new("VectorForce")
    spring.ApplyAtCenterOfMass = true
    spring.Attachment0 = a
    spring.RelativeTo = Enum.ActuatorRelativeTo.World
    spring.Force = Vector3.zero
    spring.Parent = seat
    local steer = Instance.new("AlignOrientation")
    steer.Attachment0 = a
    steer.Mode = Enum.OrientationAlignmentMode.OneAttachment
    steer.Responsiveness = 20
    steer.MaxTorque = 800000
    steer.MaxAngularVelocity = 5
    steer.CFrame = seat.CFrame
    steer.Parent = seat
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.RespectCanCollide = true
    params.IgnoreWater = true
    local ignore = seat:GetConnectedParts(true)
    table.insert(ignore, seat)
    params.FilterDescendantsInstances = ignore
    owner(seat)
    return {
        seat = seat, original = seat.CFrame, heading = horizontal(seat.CFrame.LookVector),
        steer = steer, spring = spring, attachment = a, params = params, ignore = ignore,
        tune = Drive.tune(seat:GetAttribute("W13Speed"), seat:GetAttribute("W13Grip"), seat:GetAttribute("W13Spring")),
        throttle = 0, input = 0, inputTime = -1, empty = 0, parked = false,
    }
end

local function reset(s)
    s.seat.CFrame = s.original
    s.seat.AssemblyLinearVelocity = Vector3.zero
    s.seat.AssemblyAngularVelocity = Vector3.zero
    s.heading = horizontal(s.original.LookVector)
    s.steer.CFrame = s.original
    s.spring.Force = Vector3.zero
    s.reset = false
    s.empty = 0
    owner(s.seat)
end

local function interact(s, driver)
    s.driver = driver
    s.player = driver and Players:GetPlayerFromCharacter(driver.Parent)
    s.input, s.throttle, s.inputTime = 0, 0, -1
    local list = table.clone(s.ignore)
    if driver then
        table.insert(list, driver.Parent)
        s.parked = false
    end
    s.params.FilterDescendantsInstances = list
    owner(s.seat)
end

local function update(s, dt, now, checkCrash)
    local seat, frame = s.seat, s.seat.CFrame
    local driver = seat.Occupant
    if driver ~= s.driver then interact(s, driver) end
    if s.reset then
        if driver then
            driver.Sit = false
            return
        end
        if seat:FindFirstChild("SeatWeld") then return end
        reset(s)
        return
    end

    -- Stop a vacant sled from sliding away, then return it to the trailhead.
    if driver then
        s.empty = 0
        if s.player and checkCrash(s.player, frame.Position) then return end
    else
        s.empty = s.empty + dt
        if s.empty > 18 and not s.parked then
            s.parked = true
            s.reset = true
            return
        end
    end
    local velocity = seat.AssemblyLinearVelocity
    local mass = seat.AssemblyMass
    if mass == math.huge then s.spring.Force = Vector3.zero return end
    local right = s.heading:Cross(UP)
    local normal, distance, count = Vector3.zero, 0, 0
    for _, offset in ipairs({ s.heading * 2, -s.heading * 1.8 + right, -s.heading * 1.8 - right }) do
        local hit = workspace:Raycast(frame.Position + offset + UP, -UP * 6, s.params)
        if hit and hit.Normal.Y > 0.5 then
            normal = normal + hit.Normal
            distance = distance + hit.Distance - 1
            count = count + 1
        end
    end
    if count == 0 then
        s.spring.Force = Vector3.zero
        s.steer.CFrame = CFrame.lookAt(Vector3.zero, s.heading)
        if not driver and frame.Position.Y < s.original.Position.Y - 600 then s.reset = true end
        return
    end

    normal = normal.Unit
    local tangent = normal:Cross(right).Unit
    local slopeVelocity = velocity:Dot(normal) / normal.Y
    local forward = velocity:Dot(tangent)
    local throttle, steer = 0, 0
    if driver and s.player and now - s.inputTime < 0.4 then
        throttle, steer = s.throttle, s.input
    end
    local drive, slide, lift, turn = Drive.solve(s.tune, throttle, steer, forward,
        velocity:Dot(right), distance / count, slopeVelocity, workspace.Gravity)
    local acceleration = s.heading * drive + right * slide
    if not driver and velocity.Magnitude < 2 then
        acceleration = Vector3.new(-velocity.X, 0, -velocity.Z) * 10
    end
    s.spring.Force = (acceleration + UP * lift) * mass
    s.heading = CFrame.Angles(0, turn * math.min(dt, 0.05), 0):VectorToWorldSpace(s.heading)
    s.steer.CFrame = CFrame.lookAt(Vector3.zero, normal:Cross(s.heading:Cross(UP)), normal)
end

function Sled.start(seats, checkCrash)
    if #seats == 0 then return function() end, function() end end
    local kit = RS:WaitForChild("Ward13Kit")
    assert(not kit:FindFirstChild("W13DriveInput"), "Sled controller already installed")
    local fleet = {}
    for _, seat in ipairs(seats) do
        if seat:IsA("VehicleSeat") and not seat.Anchored and #fleet < 8 then
            table.insert(fleet, build(seat))
        else
            warn("Invalid W13Sled seat or eight-seat limit reached", seat)
        end
    end
    local remote = Instance.new("RemoteEvent")
    remote.Name = "W13DriveInput"
    local controls = remote.OnServerEvent:Connect(function(player, throttle, steer)
        local now = os.clock()
        for _, s in ipairs(fleet) do
            if player == s.player and player.Character and s.driver
                and s.driver.Parent == player.Character and s.driver.Health > 0
                and s.seat.Occupant == s.driver and now - s.inputTime >= 1/25 then
                s.throttle, s.input = Drive.axis(throttle), Drive.axis(steer)
                s.inputTime = now
                return
            end
        end
    end)
    remote.Parent = kit
    local connection = game:GetService("RunService").PreSimulation:Connect(function(dt)
        local now = os.clock()
        for _, s in ipairs(fleet) do
            if s.seat:IsDescendantOf(workspace) then update(s, dt, now, checkCrash) end
        end
    end)
    local function rewind()
        for _, s in ipairs(fleet) do s.reset = true end
    end
    local function cleanup()
        connection:Disconnect()
        controls:Disconnect()
        remote:Destroy()
        for _, s in ipairs(fleet) do
            s.steer:Destroy()
            s.spring:Destroy()
            s.attachment:Destroy()
            if s.seat:IsDescendantOf(workspace) and s.seat:CanSetNetworkOwnership() then
                s.seat:SetNetworkOwnershipAuto()
            end
        end
    end
    return rewind, cleanup
end

return Sled
