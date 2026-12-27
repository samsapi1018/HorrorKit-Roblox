-- Compatibility entry point for places using the original HK_ tags.
-- Install the server package and Atmosphere in ServerScriptService/HorrorKit.
local Tags = game:GetService("CollectionService")
local kit = script.Parent:WaitForChild("HorrorKit")
local Runtime = require(kit.EncounterRuntime)
local Atmosphere = require(kit.Atmosphere)
local runtime = Runtime.new()

local function add(model)
    if runtime.enemies[model] or not model:IsA("Model") or not model:IsDescendantOf(workspace) then
        return
    end
    local points = {}
    for _, part in ipairs(Tags:GetTagged("HK_Patrol")) do
        if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
            table.insert(points, part.Position)
        end
    end
    local ok, err = pcall(runtime.AddEnemy, runtime, model, {
        Blind = model:GetAttribute("Blind") == true,
        PatrolPoints = points,
    })
    if not ok then warn("HorrorKit rig", model, err) end
end

local added = Tags:GetInstanceAddedSignal("HK_Enemy"):Connect(add)
local removed = Tags:GetInstanceRemovedSignal("HK_Enemy"):Connect(function(model)
    runtime:RemoveEnemy(model)
end)
for _, model in ipairs(Tags:GetTagged("HK_Enemy")) do add(model) end

runtime:RegisterEvent({
    Id = "Flicker", Phase = "Build", Cooldown = 25,
    Run = function() Atmosphere.Flicker(3) end,
})
runtime:RegisterEvent({
    Id = "Distraction", Phase = "Peak", Cooldown = 30,
    Run = function()
        local markers = Tags:GetTagged("HK_Scare")
        if #markers == 0 then return end
        local marker = markers[math.random(#markers)]
        if not marker:IsA("BasePart") or not marker:IsDescendantOf(workspace) then return end
        local sound = marker:FindFirstChildOfClass("Sound")
        if sound then sound:Play() end
        runtime.bus:Emit(marker.Position, 60, marker)
    end,
})

script.Destroying:Connect(function()
    added:Disconnect()
    removed:Disconnect()
    runtime:Destroy()
end)
runtime:Start()
while runtime.running do
    workspace:SetAttribute("HK_Phase", runtime.director.phase)
    workspace:SetAttribute("HK_Tension", runtime.director.tension)
    task.wait(1)
end
