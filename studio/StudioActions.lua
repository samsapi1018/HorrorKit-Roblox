-- Edit-mode transactions. Clone only the templates bundled with this plugin.
-- Never require code from the open place or overwrite an existing installation.
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Server = game:GetService("ServerScriptService")
local Tags = game:GetService("CollectionService")
local packageRoot = script.Parent
local Settings = require(packageRoot.HorrorKit.EnemySettings)

local Actions = {}
local marker = "HorrorKitStudioVersion"
local version = 1

local function change(label, callback)
    if not RunService:IsEdit() then return false, "Stop the playtest before making changes." end
    local recording = History:TryBeginRecording("HorrorKit." .. label, label)
    if not recording then return false, "Finish the current Studio edit and try again." end
    local ok, message = pcall(callback)
    local result = ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel
    History:FinishRecording(recording, result)
    return ok, tostring(message)
end

function Actions.installed()
    local folder = Server:FindFirstChild("HorrorKit")
    local entry = Server:FindFirstChild("HorrorKitServer")
    return folder and folder:IsA("Folder") and folder:GetAttribute(marker) == version
        and folder:FindFirstChild("EnemySettings") and folder:FindFirstChild("EncounterRuntime")
        and entry and entry:IsA("Script") and entry:GetAttribute(marker) == version and entry.Enabled
end

local function placeScript(name)
    local copy = packageRoot:FindFirstChild(name):Clone()
    copy:SetAttribute(marker, version)
    copy.Enabled = true
    copy.Parent = Server
end

function Actions.install()
    if Actions.installed() then return true, "HorrorKit is already installed." end
    for _, name in ipairs({ "HorrorKit", "HorrorKitServer", "Ward13Integration", "DirectorDemo", "EncounterRuntime" }) do
        if Server:FindFirstChild(name, true) then
            return false, "Found " .. name .. ". Check the existing setup first. Nothing changed."
        end
    end
    return change("Install HorrorKit", function()
        local folder = packageRoot.HorrorKit:Clone()
        folder:SetAttribute(marker, version)
        folder.Parent = Server
        placeScript("HorrorKitServer")
        return "Installed. Select a rig or add the arena to a blank place."
    end)
end

function Actions.arena()
    if not Actions.installed() then return false, "Install the runtime first." end
    if Server:FindFirstChild("HorrorKitShowcase", true) or Server:FindFirstChild("Showcase", true) then
        return false, "An arena script is already present."
    end
    for _, child in ipairs(workspace:GetChildren()) do
        if not (child:IsA("Camera") or child:IsA("Terrain") or child:IsA("SpawnLocation")
            or (child:IsA("BasePart") and child.Name == "Baseplate")) then
            return false, "Use a fresh Baseplate for the arena. This place contains " .. child.Name .. "."
        end
    end
    return change("Add HorrorKit arena", function()
        placeScript("HorrorKitShowcase")
        return "Arena added. Press Play to collect the three fuses."
    end)
end

function Actions.rig(selection)
    local model = selection[1]
    if #selection ~= 1 or not model:IsA("Model") or not model:IsDescendantOf(workspace) then
        return nil, "Select one NPC Model in Workspace."
    end
    local root = model:FindFirstChild("HumanoidRootPart")
    local h = model:FindFirstChildOfClass("Humanoid")
    if not root or not root:IsA("BasePart") or not h or h.Health <= 0 then
        return nil, "Choose a living rig with a Humanoid and HumanoidRootPart."
    end
    if root.Anchored then return nil, "Unanchor the HumanoidRootPart first." end
    if Tags:HasTag(model, "HK_Enemy") then return nil, "This rig uses the older HK_Enemy controller." end
    return model
end

function Actions.apply(selection, expected, blind, inputs)
    local model, reason = Actions.rig(selection)
    if not model then return false, reason end
    if model ~= expected then return false, "Selection changed. Reselect the rig." end
    if not Actions.installed() then return false, "Install the runtime first." end
    local options, err = Settings.parse(blind, inputs)
    if not options then return false, err end
    return change("Configure HorrorKit enemy", function()
        Settings.write(model, options)
        Tags:AddTag(model, "HKEnemy")
        if blind and math.min(options.SoundAttackSeconds, options.MemorySeconds) <= options.Windup then
            return "Saved. A single footstep may expire during windup. Increase the sound window or memory."
        end
        return "Saved " .. model.Name .. ". Press Play and watch its HorrorKitState attribute."
    end)
end

return Actions
