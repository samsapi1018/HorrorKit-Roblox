-- Exercise the local plugin's callbacks and tagged server entry point in Lua
-- 5.4. The fixtures do not render widgets or run Studio's undo engine.
package.path = "src/?.lua;studio/?.lua;" .. package.path
local world = require("tests.fakes")
local Runtime = require("EncounterRuntime")
local Settings = require("EnemySettings")
world.reset()

local function signal()
    local event = {}
    function event:Connect(fn)
        self.fn = fn
        return { Disconnect = function() self.fn = nil end }
    end
    function event:Fire(...) if self.fn then return self.fn(...) end end
    return event
end

local server, tags = {}, { added = signal(), removed = signal(), tagged = {} }
function server:FindFirstChild(name) return self[name] end
function tags:HasTag(model, name) return self.tagged[model] == name end
function tags:AddTag(model, name) self.tagged[model] = name end
function tags:GetTagged(name)
    local list = {}
    for item, tag in pairs(self.tagged) do
        if name == tag then table.insert(list, item) end
    end
    return list
end
function tags:GetInstanceAddedSignal() return self.added end
function tags:GetInstanceRemovedSignal() return self.removed end
function workspace:GetChildren() return self.contents or {} end
game.ServerScriptService, game.CollectionService = server, tags

local history, run = { commits = 0 }, { edit = true }
Enum.FinishRecordingOperation = { Commit = "Commit", Cancel = "Cancel" }
function history:TryBeginRecording(name)
    if self.busy then return end
    assert(not self.open)
    self.open = name
    return name
end
function history:FinishRecording(id, result)
    assert(id == self.open)
    self.open = nil
    if result == "Commit" then self.commits = self.commits + 1 end
end
function run:IsEdit() return self.edit end
game.ChangeHistoryService, game.RunService = history, run

local function template(name, class)
    local obj = { Name = name, Enabled = false }
    function obj:Clone() return template(name, class) end
    function obj:IsA(kind) return class == kind end
    function obj:SetAttribute(key, value) self[key] = value end
    function obj:GetAttribute(key) return self[key] end
    function obj:FindFirstChild(key) return self[key] end
    if class == "Folder" then
        obj.EnemySettings, obj.EncounterRuntime = "EnemySettings", "EncounterRuntime"
    end
    return setmetatable(obj, { __newindex = function(self, key, value)
        if key == "Parent" then value[name] = self end
        rawset(self, key, value)
    end })
end
local bundle = {
    HorrorKit = template("HorrorKit", "Folder"),
    HorrorKitServer = template("HorrorKitServer", "Script"),
    HorrorKitShowcase = template("HorrorKitShowcase", "Script"),
    StudioActions = "StudioActions",
    FindFirstChild = server.FindFirstChild,
}
script = { Parent = bundle }
local actions = require("StudioActions")
run.edit = false
assert(not actions.install())
run.edit, history.busy = true, true
assert(not actions.install())
history.busy, server.Ward13Integration = false, {}
assert(not actions.install())
server.Ward13Integration = nil
assert(not actions.arena() and not server.HorrorKit and history.commits == 0)

-- Execute the real widget entry point. Track controls by caption or field key.
local toolbar = { Click = signal() }
function toolbar:CreateButton() return self end
function toolbar:SetActive(value) self.active = value end
local widget = { Enabled = true }
function widget:GetPropertyChangedSignal() return signal() end
plugin = { Unloading = signal() }
function plugin:CreateToolbar() return toolbar end
function plugin:CreateDockWidgetPluginGuiAsync() return widget end
local selection = { items = {}, SelectionChanged = signal() }
function selection:Get() return self.items end
game.Selection = selection
local function tuple(...) return { ... } end
Color3, UDim = { fromRGB = tuple }, { new = tuple }
UDim2 = { new = tuple, fromOffset = tuple, fromScale = tuple }
DockWidgetPluginGuiInfo = { new = tuple }
for _, key in ipairs({ "InitialDockState", "AutomaticSize", "ScrollingDirection", "SortOrder",
    "Font", "TextXAlignment", "TextTruncate" }) do
    Enum[key] = setmetatable({}, { __index = function(_, name) return name end })
end
local buttons, boxes = {}, {}
Instance = { new = function(class)
    return setmetatable({ Activated = signal() }, { __newindex = function(obj, key, value)
        if class == "TextButton" and key == "Text" then buttons[value] = obj end
        if class == "TextBox" and key == "Name" then boxes[value] = obj end
        rawset(obj, key, value)
    end })
end }
script = bundle
dofile("studio/HorrorKitStudio.server.lua")
local function click(name) buttons[name].Activated:Fire() end
click("Install runtime")
assert(actions.installed() and server.HorrorKit ~= bundle.HorrorKit)
assert(server.HorrorKitServer.Enabled and not bundle.HorrorKitServer.Enabled)
assert(actions.install() and history.commits == 1)
workspace.contents = { world.rig(0) }
workspace.contents[1].Name = "Custom map"
assert(not actions.arena() and not server.HorrorKitShowcase)
workspace.contents = {}
click("Add arena to blank Baseplate")
assert(server.HorrorKitShowcase.Enabled and not actions.arena() and history.commits == 2)

local npc, other = world.rig(0), world.rig(10)
npc.Name, other.Name = "Listener", "Hunter"
assert(not actions.rig({}) and not actions.rig({ npc, other }))
npc.HumanoidRootPart.Anchored = true
assert(not actions.rig({ npc }))
npc.HumanoidRootPart.Anchored = false
assert(not actions.apply({ npc }, other, false, {}))
selection.items = { npc }
selection.SelectionChanged:Fire()
click("Listener")
assert(boxes.Damage.Text == "25" and not boxes.FOV.Parent.Visible)
for _, invalid in ipairs({ "-1", "bad", "1e999", "1001", "" }) do
    boxes.Damage.Text = invalid
    click("Apply to rig")
    assert(not tags:HasTag(npc, "HKEnemy") and next(npc.attributes) == nil)
end
boxes.Damage.Text = "38"
click("Apply to rig")
assert(tags:HasTag(npc, "HKEnemy") and npc:GetAttribute("Blind"))
assert(npc:GetAttribute("HKDamage") == 38 and history.commits == 3)
npc:SetAttribute("HKDamage", 0 / 0)
local parsed, invalid = Settings.read(npc)
assert(parsed.Damage == 25 and invalid[1] == "HKDamage")
npc:SetAttribute("HKDamage", 38)
selection.items = { other }
selection.SelectionChanged:Fire()
click("Hunter")
assert(boxes.Damage.Text == "70" and boxes.FOV.Parent.Visible)
boxes.SearchRadius.Text, boxes.SightPrioritySeconds.Text = "6", "0"
click("Apply to rig")
assert(history.commits == 4 and not history.open)
selection.items = { npc }
selection.SelectionChanged:Fire()
assert(boxes.Damage.Text == "38")
plugin.Unloading:Fire()
assert(not selection.SelectionChanged.fn)

-- Verify the actual example consumes the editor's output at registration.
for _, model in ipairs({npc, other}) do
    model.AncestryChanged, model.ChildAdded, model.ChildRemoved = signal(), signal(), signal()
end
other:SetAttribute("HKPatrolGroup", "Upper")
for i, group in ipairs({ "Upper", "Lower" }) do
    local marker = world.rig(i).HumanoidRootPart
    marker:SetAttribute("HKPatrolGroup", group)
    tags:AddTag(marker, "HKPatrol")
end
local runtime
local new = Runtime.new
function Runtime.new(config) runtime = new(config) return runtime end
local function waitForChild(self, key) return assert(self[key]) end
server.WaitForChild, server.HorrorKit.WaitForChild = waitForChild, waitForChild
script = { Parent = server, Destroying = signal() }
dofile("examples/Ward13Integration.server.lua")
local hunter, listener = runtime.enemies[other], runtime.enemies[npc]
assert(hunter.c.SearchRadius == 6 and hunter.c.SightPrioritySeconds == 0 and not hunter.c.Blind)
assert(#hunter.c.PatrolPoints == 1 and hunter.c.PatrolPoints[1].X == 1)
assert(listener.c.Damage == 38 and listener.c.Blind and #listener.c.PatrolPoints == 0)
tags.removed:Fire(npc)
assert(listener.destroyed and not runtime.enemies[npc])
script.Destroying:Fire()
world.advance(1)
assert(runtime.destroyed and hunter.destroyed and not tags.added.fn and #world.pending == 0)
print("Passed plugin actions, widget callbacks, preset validation and tagged runtime integration.")
