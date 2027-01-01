-- Run the example server and local HUD in a simulated place. No Roblox physics.
local world = require("tests.fakes")
world.reset()
local v, created = Vector3.new, {}
local function signal()
    local event = { callbacks = {} }
    function event:Connect(fn)
        self.callbacks[fn] = true
        return { Disconnect = function() self.callbacks[fn] = nil end }
    end
    function event:Fire(...) for fn in pairs(self.callbacks) do fn(...) end end
    return event
end

local function lookup(parent, name)
    for _, obj in ipairs(created) do
        if obj.Parent == parent and (obj.Name == name or obj.ClassName == name) then return obj end
    end
end
local function expect(parent, name)
    return assert(lookup(parent, name) or parent[name], "Missing " .. name)
end

local function attributes(obj)
    local listeners = {}
    local setter = obj.SetAttribute
    function obj:GetAttributeChangedSignal(name)
        listeners[name] = listeners[name] or signal()
        return listeners[name]
    end
    function obj:SetAttribute(name, value)
        if setter then setter(self, name, value) else self.attributes[name] = value end
        if listeners[name] then listeners[name]:Fire() end
    end
    function obj:GetAttribute(name) return self.attributes[name] end
end
local function create(kind)
    local obj = { ClassName = kind, Enabled = true, attributes = {}, Destroying = signal() }
    obj.WaitForChild, obj.FindFirstChild = expect, lookup
    function obj:Clone() return create(kind) end
    function obj:Destroy() self.Parent = nil self.Destroying:Fire() end
    function obj:PivotTo(where) self.pivot = where end
    if kind == "ProximityPrompt" then obj.Triggered = signal() end
    if kind == "RemoteEvent" then
        obj.OnServerEvent = signal()
        function obj:FireServer() self.OnServerEvent:Fire(game.Players.LocalPlayer) end
    end
    attributes(obj)
    table.insert(created, obj)
    return obj
end
Instance = { new = create }
workspace.WaitForChild = expect
CFrame = { new = function(point) return point end, lookAt = function(point) return point end }
local function tuple(...) return { ... } end
CFrame.Angles = tuple
Color3, Vector2, UDim2 = { fromRGB = tuple }, { new = tuple }, { new = tuple, fromOffset = tuple }
Enum.Material.SmoothPlastic, Enum.Material.Neon = "SmoothPlastic", "Neon"
Enum.HumanoidDisplayDistanceType, Enum.Font, Enum.TextXAlignment = {}, {}, {}
Enum.UserInputState, Enum.KeyCode, Enum.ContextActionResult = { Begin = 1 }, {}, {}
game.Lighting = {}
game.RunService = { PreSimulation = signal() }
local tags = {}
game.CollectionService = { AddTag = function(_, obj, tag)
    tags[tag] = tags[tag] or {}
    table.insert(tags[tag], obj)
end }
game.Players.PlayerAdded, game.Players.PlayerRemoving = signal(), signal()
local controls = {}
function controls:BindAction(name, fn) self[name] = fn end
function controls:UnbindAction(name) self[name] = nil end
function controls:SetTitle(name, title) self.title = title end
game.ContextActionService = controls

local function player()
    local p = world.player(0)
    attributes(p)
    p.CharacterAdded, p.PlayerGui, p.WaitForChild = signal(), create("PlayerGui"), expect
    p.Character.WaitForChild = expect
    function p.Character:PivotTo(point) self.HumanoidRootPart.Position = point end
    return p
end
local p = player()
game.Players.LocalPlayer = p
script = create("Script")
local hud = create("LocalScript")
hud.Name, hud.Enabled, hud.Parent = "ShowcaseHUD", false, script
dofile("examples/Showcase.server.lua")
local arena = expect(workspace, "HorrorKitShowcase")
assert(#tags.HKEnemy == 2 and #tags.HKPatrol == 9 and #tags.HKLight == 9)
for _, model in ipairs(tags.HKEnemy) do
    assert(model.PrimaryPart == expect(model, "HumanoidRootPart") and not model.PrimaryPart.Anchored)
    assert(expect(model, "Humanoid") and expect(model, "Torso") and expect(model, "Head"))
    assert(model:GetAttribute("Blind") == (model.Name == "Listener"))
end
for _, marker in ipairs(tags.HKPatrol) do assert(not marker.CanCollide and not marker.CanQuery) end
local late = player()
game.Players.PlayerAdded:Fire(late)
assert(late.RespawnLocation == p.RespawnLocation and expect(late.PlayerGui, "HorrorKitHUD"))
local gui = expect(p.PlayerGui, "HorrorKitHUD")
script = expect(gui, "LocalScript")
assert(script.Enabled and not hud.Enabled)
dofile("examples/ShowcaseHUD.client.lua")
for _, rig in ipairs(tags.HKEnemy) do rig.PrimaryPart.AssemblyLinearVelocity = v(12) end
game.RunService.PreSimulation:Fire(1 / 60)
for _, rig in ipairs(tags.HKEnemy) do
    local torso = expect(rig, "Torso")
    local left = expect(torso, "Left Hip").Transform[1]
    assert(left > 0 and left == -expect(torso, "Right Hip").Transform[1])
end
local goal = expect(expect(gui, "Frame"), "TextLabel")
assert(goal.Text:find("0 / 3"))
local h, root = p.Character.Humanoid, p.Character.HumanoidRootPart
controls.HorrorKitPace(nil, Enum.UserInputState.Begin)
assert(h.WalkSpeed == 5 and controls.title == "Run")
expect(arena, "TogglePace").OnServerEvent:Fire(p, 999)
assert(h.WalkSpeed == 5)
world.advance(0.25)
expect(arena, "TogglePace").OnServerEvent:Fire(p, 999)
assert(h.WalkSpeed == 16 and controls.title == "Quiet")

local exit = expect(arena, "Exit")
local finish = expect(exit, "ProximityPrompt")
root.Position = exit.Position
finish.Triggered:Fire(p)
assert(not finish.Enabled and not p:GetAttribute("HorrorKitEscaped"))
for i = 1, 3 do
    local fuse = expect(arena, "Fuse" .. i)
    local trigger = expect(fuse, "ProximityPrompt").Triggered
    trigger:Fire(p) -- out of reach
    root.Position = fuse.Position + v(0, 0, 1)
    world.wall = world.rig(0)
    trigger:Fire(p) -- obstructed
    world.wall, h.Health = nil, 0
    trigger:Fire(p) -- dead
    assert(fuse.Parent == arena and arena:GetAttribute("FusesRemaining") == 4 - i)
    h.Health = 100
    trigger:Fire(p)
    trigger:Fire(p) -- duplicate
    assert(not fuse.Parent and arena:GetAttribute("FusesRemaining") == 3 - i)
end
assert(finish.Enabled and goal.Text:find("green exit"))
root.Position = exit.Position
finish.Triggered:Fire(p)
assert(p:GetAttribute("HorrorKitEscaped") and not late:GetAttribute("HorrorKitEscaped"))
assert(goal.Text:find("Escaped") and expect(p.Character, "ForceField"))
script:Destroy()
assert(not controls.HorrorKitPace and not next(game.RunService.PreSimulation.callbacks))
print("Passed showcase setup, late join, pace toggle, HUD, pickup validation and escape.")
