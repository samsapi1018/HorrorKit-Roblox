-- ServerScriptService Script. Put the HorrorKit ModuleScripts in a sibling folder.
local Tags = game:GetService("CollectionService")
local kit = script.Parent:WaitForChild("HorrorKit")
local Runtime = require(kit:WaitForChild("EncounterRuntime"))
local Settings = require(kit:WaitForChild("EnemySettings"))

local runtime = Runtime.new({
    BuildSeconds = 25,
    PeakSeconds = 12,
    RecoverySeconds = 22,
    EventInterval = 8,
    QuietSpeed = 6,
})

local function points(tag, className)
    local result = {}
    for _, item in ipairs(Tags:GetTagged(tag)) do
        if item:IsA(className) and item:IsDescendantOf(workspace) then
            table.insert(result, item)
        end
    end
    return result
end

local function register(model)
    local options, invalid = Settings.read(model)
    if #invalid > 0 then
        warn("HorrorKit using defaults for", model, table.concat(invalid, ", "))
    end
    options.PatrolPoints = {}
    if not options.Blind then
        local group = model:GetAttribute("HKPatrolGroup")
        for _, part in ipairs(points("HKPatrol", "BasePart")) do
            if group == nil or group == "" or part:GetAttribute("HKPatrolGroup") == group then
                table.insert(options.PatrolPoints, part.Position)
            end
        end
    end
    runtime:AddEnemy(model, options)
end

-- Models can be tagged before entering Workspace or before their rigs are ready.
local watched = {}
local function watch(model)
    if watched[model] or not model:IsA("Model") then
        return
    end
    local function refresh()
        if not watched[model] then
            return
        end
        local h = model:FindFirstChildOfClass("Humanoid")
        local root = model:FindFirstChild("HumanoidRootPart")
        local ready = model:IsDescendantOf(workspace) and h and h.Health > 0
            and root and root:IsA("BasePart")
        local brain = runtime.enemies[model]
        if brain and (not ready or brain.humanoid ~= h or brain.root ~= root) then
            runtime:RemoveEnemy(model)
        end
        if ready and not runtime.enemies[model] then
            register(model)
        end
    end
    watched[model] = {
        model.AncestryChanged:Connect(refresh),
        model.ChildAdded:Connect(refresh),
        model.ChildRemoved:Connect(refresh),
    }
    refresh()
end

local function unwatch(model)
    for _, connection in ipairs(watched[model] or {}) do
        connection:Disconnect()
    end
    watched[model] = nil
    runtime:RemoveEnemy(model)
end

local added = Tags:GetInstanceAddedSignal("HKEnemy"):Connect(watch)
local removed = Tags:GetInstanceRemovedSignal("HKEnemy"):Connect(unwatch)
for _, model in ipairs(Tags:GetTagged("HKEnemy")) do
    watch(model)
end

local activeLight, original
local function restoreLight()
    if activeLight and activeLight.Parent then
        activeLight.Brightness = original
    end
    activeLight = nil
end

runtime:RegisterEvent({
    Id = "LightDisturbance", Phase = "Build", Cooldown = 25, Weight = 2,
    Run = function()
        local lights = {}
        for _, light in ipairs(points("HKLight", "Light")) do
            if light.Enabled then
                table.insert(lights, light)
            end
        end
        if #lights == 0 then
            return
        end
        local light = lights[math.random(#lights)]
        activeLight, original = light, light.Brightness
        for _ = 1, 4 do
            if not runtime.running or not light.Parent then
                break
            end
            light.Brightness = original * 0.08
            task.wait(0.12)
            if not runtime.running or not light.Parent then
                break
            end
            light.Brightness = original
            task.wait(0.18)
        end
        restoreLight()
    end,
})

runtime:RegisterEvent({
    Id = "PhantomNoise", Phase = "Peak", Cooldown = 30, MaxPressure = 0.5,
    Run = function()
        local markers = points("HKScarePoint", "BasePart")
        if #markers == 0 then
            return
        end
        local marker = markers[math.random(#markers)]
        local sound = marker:FindFirstChildOfClass("Sound")
        if sound then
            sound:Play()
        end
        -- A marker is a distraction. Only a player's own sound can identify them.
        runtime.bus:Emit(marker.Position, 45, marker)
    end,
})

script.Destroying:Connect(function()
    added:Disconnect()
    removed:Disconnect()
    for model in pairs(watched) do
        unwatch(model)
    end
    runtime:Destroy()
    restoreLight()
end)
runtime:Start()
