-- Lua 5.4 fixtures for server logic. No physics, rendering or Roblox services.
local world = {}
local vector = {}
local function v(x, y, z)
    return setmetatable({ X = x, Y = y or 0, Z = z or 0 }, vector)
end

Vector3 = { new = v, zero = v(0) }
function vector.__add(a, b) return v(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function vector.__sub(a, b) return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function vector.__mul(a, n) return v(a.X * n, a.Y * n, a.Z * n) end
function vector:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function vector:__index(k)
    if k == "Magnitude" then return math.sqrt(self:Dot(self)) end
    if k == "Unit" then return self * (1 / self.Magnitude) end
    return vector[k]
end

function math.clamp(n, low, high) return math.min(high, math.max(low, n)) end
function table.clear(t) for k in pairs(t) do t[k] = nil end end
function os.clock() return world.now end
function warn(...)
    local args = {...}
    for i, arg in ipairs(args) do args[i] = tostring(arg) end
    error(table.concat(args, " "))
end
Random = { new = function()
    return { NextNumber = function(_, lo, hi) return (lo + hi) / 2 end }
end }
Enum = {
    RaycastFilterType = { Exclude = "Exclude" },
    PathStatus = { Success = "Success", NoPath = "NoPath" },
    PathWaypointAction = { Jump = "Jump", Walk = "Walk" },
    Material = { Air = "Air", Ground = "Ground" },
}
RaycastParams = { new = function() return {} end }

-- task.spawn starts immediately. A yielding task resumes on its next due tick.
local function resume(thread, ...)
    local ok, delay = coroutine.resume(thread, ...)
    assert(ok, delay)
    if coroutine.status(thread) ~= "dead" then
        table.insert(world.pending, { thread = thread, start = world.now, delay = delay })
    end
    return thread
end
task = {
    spawn = function(fn, ...) return resume(coroutine.create(fn), ...) end,
    wait = function(dt) return coroutine.yield(dt or 0) end,
}
function world.advance(dt)
    world.now = world.now + dt
    local pending = world.pending
    world.pending = {}
    for _, job in ipairs(pending) do
        local elapsed = world.now - job.start
        if elapsed >= job.delay then
            resume(job.thread, elapsed)
        else
            table.insert(world.pending, job)
        end
    end
end

local instance = {}
instance.__index = instance
local function new(class, parent)
    return setmetatable({ ClassName = class, Parent = parent, attributes = {} }, instance)
end
function typeof(x)
    if getmetatable(x) == vector then return "Vector3" end
    if getmetatable(x) == instance then return "Instance" end
    return type(x)
end
function instance:IsA(class) return self.ClassName == class end
function instance:IsDescendantOf(ancestor)
    local node = self.Parent
    while node and node ~= ancestor do node = node.Parent end
    return node ~= nil
end
function instance:SetAttribute(k, val) self.attributes[k] = val end
function instance:GetAttribute(k) return self.attributes[k] end
function instance:FindFirstChild(k) return self[k] end
function instance:FindFirstChildOfClass(class) return self[class] end
function instance:SetNetworkOwner() end
function instance:MoveTo(point) self.destination = point end
function instance:TakeDamage(amount) self.Health = self.Health - amount end

workspace = new("Workspace")
function workspace:Raycast(origin, direction, params)
    world.rays = world.rays + 1
    if world.raycast then return world.raycast(origin, direction, params) end
    if world.wall then return { Instance = world.wall } end
end
function world.rig(x)
    local model = new("Model", workspace)
    local root, h = new("BasePart", model), new("Humanoid", model)
    model.HumanoidRootPart, model.Humanoid = root, h
    root.Position, root.AssemblyLinearVelocity = v(x), v(0)
    root.CFrame = { LookVector = v(1) }
    h.Health, h.MaxHealth, h.FloorMaterial = 100, 100, Enum.Material.Ground
    h.WalkSpeed = 16
    return model
end
local players = new("Players")
function players:GetPlayers()
    world.playerLists = world.playerLists + 1
    return world.players
end
function world.player(x)
    local p = new("Player", players)
    p.UserId, p.Character = #world.players + 1, world.rig(x)
    table.insert(world.players, p)
    return p
end

-- Paths are straight lines unless the test sets a failure, delay or jump.
local pathfinding = {}
function pathfinding:CreatePath()
    local signal, path = {}, {}
    path.Blocked = signal
    function signal:Connect(callback)
        self.callback = callback
        return { Disconnect = function() self.callback = nil end }
    end
    function signal:Fire(index)
        if self.callback then self.callback(index) end
    end
    function path:ComputeAsync(start, goal)
        if world.delay then task.wait(world.delay) end
        self.Status = world.noPath and Enum.PathStatus.NoPath or Enum.PathStatus.Success
        self.points = world.waypoints or { { Position = start }, { Position = goal, Action = world.action } }
    end
    function path:GetWaypoints() return self.points end
    function path:Destroy() self.destroyed = true end
    table.insert(world.paths, path)
    return path
end

game = { Players = players, PathfindingService = pathfinding, Workspace = workspace }
function game:GetService(name) return assert(self[name], "Unmocked service " .. name) end
script = { Parent = setmetatable({}, { __index = function(_, name) return name end }) }
function world.reset()
    world.now, world.pending, world.paths, world.players = 100, {}, {}, {}
    world.rays, world.playerLists, world.raycast = 0, 0, nil
    world.waypoints = nil
    world.wall, world.delay, world.noPath, world.action = nil, nil, nil, Enum.PathWaypointAction.Walk
end
return world
