-- One navigator per rig. Only Move issues waypoint commands, never a path callback.
local Pathfinding = game:GetService("PathfindingService")
local Navigator = {}
Navigator.__index = Navigator

function Navigator.new(model, root, humanoid, config)
    config = config or {}
    return setmetatable({
        model = model,
        root = root,
        humanoid = humanoid,
        parameters = config.AgentParameters or {AgentRadius = 2, AgentHeight = 5, AgentCanJump = true},
        heightTolerance = math.max(4, (humanoid.HipHeight or 0) + (root.Size and root.Size.Y or 2) / 2 + 1),
        interval = math.max(0.2, config.RepathSeconds or 0.5),
        stuckSeconds = math.max(0.5, config.StuckSeconds or 1.5),
        nextPath = 0,
        generation = 0,
        failures = 0,
    }, Navigator)
end

-- Path nodes sit near the floor, while HumanoidRootPart sits above it.
local function reached(self, position, point, following, radius)
    local delta = position - point
    if math.abs(delta.Y) > self.heightTolerance then return false end
    if delta.X * delta.X + delta.Z * delta.Z <= radius * radius then return true end
    -- While a replacement path computes, the NPC can pass several nodes.
    -- Skip a passed node only when aligned with the outgoing path segment.
    if not following then return false end
    local leg = following.Position - point
    local side = delta.X * leg.Z - delta.Z * leg.X
    return delta.X * leg.X + delta.Z * leg.Z > 0
        and side * side <= 1.5 * 1.5 * (leg.X * leg.X + leg.Z * leg.Z)
end

function Navigator:Reached(goal, radius)
    return reached(self, self.root.Position, goal, nil, radius or 1.5)
end

local function clearPath(self)
    if self.connection then self.connection:Disconnect() end
    if self.path then self.path:Destroy() end
    self.connection, self.path, self.points, self.command = nil, nil, nil, nil
    self.blocked = false
end

local function halt(self)
    clearPath(self)
    if self.anchor and self.model.Parent and self.humanoid.Health > 0 then
        self.humanoid:MoveTo(self.root.Position)
    end
    self.anchor = nil
end

function Navigator:Stop()
    self.generation = self.generation + 1
    self.goal, self.lastGoal = nil, nil
    self.failures = 0
    halt(self)
end

function Navigator:Destroy()
    self.destroyed = true
    self:Stop()
end

local function requestPath(self, goal, now)
    self.busy = true
    self.goal = goal
    self.nextPath = now + self.interval
    local generation, origin = self.generation, self.root.Position
    task.spawn(function()
        local path
        local ok, points = pcall(function()
            path = Pathfinding:CreatePath(self.parameters)
            path:ComputeAsync(origin, goal)
            if path.Status == Enum.PathStatus.Success then return path:GetWaypoints() end
        end)
        -- ComputeAsync may finish after a stun, removal, or change of destination.
        -- Keep the slot reserved until it returns, even when Stop invalidates it.
        self.busy = false
        if self.generation ~= generation or not self.model.Parent or self.humanoid.Health <= 0 then
            if path then path:Destroy() end
            return
        end
        if not ok or not points or #points == 0 then
            if path then path:Destroy() end
            self.failures = self.failures + 1
            halt(self)
            return
        end

        clearPath(self)
        self.path, self.points = path, points
        self.index = #points > 1 and 2 or 1
        self.connection = path.Blocked:Connect(function(index)
            if self.path == path and index >= self.index then self.blocked = true end
        end)
    end)
end

-- Tick from the brain. Continue along a usable path while updating a moving goal.
function Navigator:Move(goal, now)
    if self.destroyed then return end
    local position = self.root.Position
    if not goal or not self.model.Parent or self.humanoid.Health <= 0 or self:Reached(goal) then
        self:Stop()
        return
    end
    -- Invalidate sudden redirects, including short reversals. Use the last
    -- sample here, since a runner can travel far during a slow computation.
    if (self.lastGoal and (goal - self.lastGoal).Magnitude > 10)
        or (self.goal and (goal - position):Dot(self.goal - position) < 0) then
        self:Stop()
    end
    self.lastGoal = goal
    local drift = self.goal and (goal - self.goal).Magnitude or 0

    if self.anchor and (position - self.anchor).Magnitude >= 0.5 then
        self.anchor, self.progressAt = position, now
        self.failures = 0
    end
    if self.blocked or (self.anchor and now - self.progressAt >= self.stuckSeconds) then
        self.failures = self.failures + 1
        halt(self)
    end
    if not self.busy and now >= self.nextPath and (not self.path or drift >= 3) then
        requestPath(self, goal, now)
    end
    if not self.path then return end

    local point = self.points[self.index]
    while point and reached(self, position, point.Position, self.points[self.index + 1], 1.5) do
        self.index = self.index + 1
        point = self.points[self.index]
    end
    if not point then
        halt(self)
        return
    end
    if not self.anchor then self.anchor, self.progressAt = position, now end
    if self.command ~= self.index then
        self.command = self.index
        if point.Action == Enum.PathWaypointAction.Jump then self.humanoid.Jump = true end
    end
    self.humanoid:MoveTo(point.Position)
end

return Navigator
