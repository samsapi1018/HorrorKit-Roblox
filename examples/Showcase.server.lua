-- Optional example for an empty place only. Run with the tagged integration.
-- The arena and both NPCs are built locally, without avatar or asset requests.
local Tags = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local v, rgb = Vector3.new, Color3.fromRGB
local stone, steel = rgb(62, 69, 79), rgb(33, 39, 49)
local amber, red, mint = rgb(255, 177, 65), rgb(244, 78, 70), rgb(95, 240, 195)
local arena = Instance.new("Folder")
arena.Name = "HorrorKitShowcase"
arena:SetAttribute("FusesRemaining", 3)
arena.Parent = workspace

local function part(name, size, position, color, parent)
    local obj = Instance.new("Part")
    obj.Name, obj.Size, obj.Position, obj.Color = name, size, position, color
    obj.Anchored = true
    obj.Material = Enum.Material.SmoothPlastic
    obj.Parent = parent or arena
    return obj
end

local function glow(obj, radius, brightness)
    obj.Material = Enum.Material.Neon
    local light = Instance.new("PointLight")
    light.Range, light.Brightness, light.Color = radius, brightness, obj.Color
    light.Parent = obj
    return light
end

part("Floor", v(100, 1, 100), v(0, 0, 0), stone)
for _, x in ipairs({ -50, 50 }) do part("Wall", v(1, 14, 100), v(x, 7, 0), steel) end
for _, z in ipairs({ -50, 50 }) do part("Wall", v(100, 14, 1), v(0, 7, z), steel) end
for _, x in ipairs({ -20, 20 }) do
    for _, z in ipairs({ -30, 30 }) do
        part("Partition", v(1, 12, 30), v(x, 6, z), stone)
        part("Trim", v(1.1, 0.3, 30), v(x, 4, z), amber)
    end
end
-- A waist-high obstacle for comparing sight with actual strike clearance.
part("Counter", v(13, 3.35, 2), v(0, 2.175, 4), steel)
Lighting.ClockTime, Lighting.Brightness = 0, 0.5
Lighting.Ambient = rgb(45, 50, 62)
for _, x in ipairs({ -35, 0, 35 }) do
    for _, z in ipairs({ -35, 0, 35 }) do
        local fixture = part("Fixture", v(4, 0.25, 1), v(x, 11, z), rgb(197, 220, 245))
        Tags:AddTag(glow(fixture, 27, 1.8), "HKLight")
        local marker = part("Patrol", v(1, 1, 1), v(x, 1, z), stone)
        marker.Transparency, marker.CanCollide = 1, false
        marker.CanQuery = false
        Tags:AddTag(marker, "HKPatrol")
        Tags:AddTag(marker, "HKScarePoint")
    end
end

local spawn = Instance.new("SpawnLocation")
spawn.Size, spawn.Position = v(9, 1, 6), v(0, 1, 43)
spawn.Anchored, spawn.Neutral, spawn.Duration, spawn.Color = true, true, 5, mint
spawn.Parent = arena

-- Simple six-part humanoids with distinct visors. Motors and all parts are
-- present before the model enters Workspace and receives its enemy tag.
local function enemy(name, origin, blind)
    local rig = Instance.new("Model")
    rig.Name = name
    rig:SetAttribute("Blind", blind)
    local color = blind and rgb(102, 80, 49) or steel
    local function limb(label, size, offset, paint)
        local obj = part(label, size, origin + offset, paint or color, rig)
        obj.Anchored, obj.CanCollide = false, false
        return obj
    end
    local function join(label, a, b, pivot)
        local motor = Instance.new("Motor6D")
        motor.Name, motor.Part0, motor.Part1 = label, a, b
        motor.C0 = CFrame.new(origin + pivot - a.Position)
        motor.C1 = CFrame.new(origin + pivot - b.Position)
        motor.Parent = a
    end
    local root = limb("HumanoidRootPart", v(2, 2, 1), Vector3.zero)
    root.Transparency, root.RootPriority = 1, 127
    local torso = limb("Torso", v(2, 2, 1), Vector3.zero)
    local head = limb("Head", v(1.6, 1, 1), v(0, 1.5, 0))
    torso.CanCollide, head.CanCollide = true, true
    join("RootJoint", root, torso, Vector3.zero)
    join("Neck", torso, head, v(0, 1, 0))
    for _, side in ipairs({ -1, 1 }) do
        local prefix = side == 1 and "Right " or "Left "
        local arm = limb(prefix .. "Arm", v(1, 2, 1), v(1.5 * side, 0, 0))
        local leg = limb(prefix .. "Leg", v(1, 2, 1), v(0.5 * side, -2, 0))
        join(prefix .. "Shoulder", torso, arm, v(1 * side, 0.75, 0))
        join(prefix .. "Hip", torso, leg, v(0.5 * side, -1, 0))
    end
    local visor = limb("Visor", v(1.52, blind and 0.53 or 0.16, 0.12), v(0, 1.55, -0.52), blind and amber or red)
    visor.Massless, visor.Material = true, Enum.Material.Neon
    join("Face", head, visor, v(0, 1.55, -0.52))
    local humanoid = Instance.new("Humanoid")
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.Parent = rig
    rig.PrimaryPart = root
    rig:PivotTo(CFrame.lookAt(origin, v(0, origin.Y, 40)))
    rig.Parent = arena
    Tags:AddTag(rig, "HKEnemy")
end

local function livingRoot(player)
    local character = player.Character
    local h = character and character:FindFirstChildOfClass("Humanoid")
    if h and h.Health > 0 and character:IsDescendantOf(workspace) then
        return character:FindFirstChild("HumanoidRootPart"), h
    end
end

local function prompt(obj, action, label, callback)
    local use = Instance.new("ProximityPrompt")
    use.ActionText, use.ObjectText, use.MaxActivationDistance = action, label, 9
    use.Parent = obj
    use.Triggered:Connect(function(player)
        local root = livingRoot(player)
        if not root or not use.Enabled or obj.Parent ~= arena or player:GetAttribute("HorrorKitEscaped") then return end
        local delta = obj.Position - root.Position
        if delta.Magnitude > use.MaxActivationDistance + 1 then return end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { player.Character }
        local hit = workspace:Raycast(root.Position, delta, params)
        if not hit or hit.Instance == obj then callback(player) end
    end)
    return use
end

local exit = part("Exit", v(10, 9, 1), v(0, 5, -49), red)
local lamp = glow(exit, 14, 1)
local remaining = 3
local finish = prompt(exit, "Escape", "Exit", function(player)
    if remaining ~= 0 then return end
    player:SetAttribute("HorrorKitEscaped", true)
    local shield = Instance.new("ForceField")
    shield.Visible, shield.Parent = false, player.Character
end)
finish.Enabled = false

for i, point in ipairs({ v(-35, 2, -35), v(35, 2, 35), v(-35, 2, 20) }) do
    local fuse = part("Fuse" .. i, v(1, 1.8, 1), point, amber)
    glow(fuse, 10, 1.5)
    prompt(fuse, "Collect fuse", "Power circuit", function()
        fuse:Destroy()
        remaining = remaining - 1
        if remaining == 0 then
            exit.Color, lamp.Color, exit.CanCollide, finish.Enabled = mint, mint, false, true
        end
        arena:SetAttribute("FusesRemaining", remaining)
    end)
end

-- The client can request a toggle only. The server chooses both speeds.
local pace = Instance.new("RemoteEvent")
pace.Name, pace.Parent = "TogglePace", arena
local nextToggle = {}
pace.OnServerEvent:Connect(function(player)
    local root, h = livingRoot(player)
    if not root or os.clock() < (nextToggle[player] or 0) then return end
    nextToggle[player] = os.clock() + 0.2
    local quiet = not player:GetAttribute("HorrorKitQuiet")
    h.WalkSpeed = quiet and 5 or 16
    player:SetAttribute("HorrorKitQuiet", quiet)
end)

local function enter(player)
    if nextToggle[player] then return end
    nextToggle[player] = 0
    player.RespawnLocation = spawn
    local function respawn(character)
        local root = character:WaitForChild("HumanoidRootPart", 10)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if not root or not humanoid or player.Character ~= character then return end
        player:SetAttribute("HorrorKitEscaped", false)
        player:SetAttribute("HorrorKitQuiet", false)
        humanoid.WalkSpeed = 16
        character:PivotTo(CFrame.new(spawn.Position + v(0, 4, 0)))
    end
    player.CharacterAdded:Connect(respawn)
    if player.Character then task.spawn(respawn, player.Character) end
    local hud = script:FindFirstChild("ShowcaseHUD")
    if hud then
        local gui = player:WaitForChild("PlayerGui", 10)
        if not gui then return end
        local screen = Instance.new("ScreenGui")
        screen.Name, screen.ResetOnSpawn = "HorrorKitHUD", false
        local client = hud:Clone()
        client.Enabled, client.Parent = true, screen
        screen.Parent = gui
    end
end
Players.PlayerAdded:Connect(enter)
Players.PlayerRemoving:Connect(function(player) nextToggle[player] = nil end)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(enter, player) end
enemy("Stalker", v(0, 3.6, -38), false)
enemy("Listener", v(35, 3.6, -20), true)
