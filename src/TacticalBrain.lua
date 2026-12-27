-- Server-side perception and combat. Step never waits for a path or an attack.
local Players = game:GetService("Players")
local Navigator = require(script.Parent.Navigator)

local Brain = {}
Brain.__index = Brain

local numericOptions = {
    "AttackCooldown", "AttackRange", "ChaseSpeed", "Damage", "FOV", "HearingRange",
    "MemorySeconds", "RepathSeconds", "SoundAttackSeconds", "StuckSeconds",
    "VisionRange", "WalkSpeed", "Windup",
}

function Brain.new(model, bus, config)
    local root = assert(model:FindFirstChild("HumanoidRootPart"), "Missing HumanoidRootPart")
    assert(root:IsA("BasePart"), "HumanoidRootPart must be a BasePart")
    local humanoid = assert(model:FindFirstChildOfClass("Humanoid"), "Missing Humanoid")
    assert(bus and bus.Hear, "Expected a NoiseBus")
    local c = config or {}
    for _, name in ipairs(numericOptions) do
        local value = c[name]
        if value ~= nil then
            assert(type(value) == "number" and value >= 0 and value < math.huge, "Invalid " .. name)
        end
    end
    if c.PatrolPoints then
        for _, point in ipairs(c.PatrolPoints) do
            assert(typeof(point) == "Vector3" and point.Magnitude < math.huge, "Invalid patrol point")
        end
    end
    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances = { model }
    pcall(function() root:SetNetworkOwner(nil) end)

    local self = setmetatable({
        model = model,
        root = root,
        humanoid = humanoid,
        initialSpeed = humanoid.WalkSpeed,
        bus = bus,
        c = c,
        ray = ray,
        navigator = Navigator.new(model, root, humanoid, c),
        random = Random.new(),
        state = "Idle",
        patrol = 0,
        cursor = 0,
        stunUntil = 0,
        cooldownUntil = 0,
    }, Brain)
    model:SetAttribute("HorrorKitState", self.state)
    return self
end

local function clearLine(self, root, character)
    local delta = root.Position - self.root.Position
    if delta.Magnitude < 0.01 then return true end
    local hit = workspace:Raycast(self.root.Position, delta, self.ray)
    return not hit or hit.Instance:IsDescendantOf(character)
end

-- Accept both Visible(root, character) and EnemyBrain's Visible(character, range, fov).
function Brain:Visible(subject, other, fov)
    if self.c.Blind then return false end
    local root, character, range
    if subject:IsA("Model") then
        character, range = subject, other
        root = character:FindFirstChild("HumanoidRootPart")
    else
        root, character = subject, other
    end
    if not root or not character then return false end
    local delta = root.Position - self.root.Position
    local distance = delta.Magnitude
    if distance > (range or self.c.VisionRange or 70) then return false end
    if distance < 0.01 then return true end
    local halfAngle = math.rad(math.clamp(fov or self.c.FOV or 110, 0, 360) / 2)
    if self.root.CFrame.LookVector:Dot(delta.Unit) < math.cos(halfAngle) then return false end
    return clearLine(self, root, character)
end

local function living(character)
    if not character or not character:IsDescendantOf(workspace) then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    local h = character:FindFirstChildOfClass("Humanoid")
    if root and root:IsA("BasePart") and h and h.Health > 0 and not character:FindFirstChildOfClass("ForceField") then
        return root, h
    end
end

local function sightTarget(self)
    local best, bestScore = nil, -math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        local ch = player.Character
        local root, h = living(ch)
        if root and self:Visible(root, ch) then
            local distance = (root.Position - self.root.Position).Magnitude
            local score = 1 - distance / math.max(self.c.VisionRange or 70, 1)
                + 0.2 * (1 - h.Health / math.max(h.MaxHealth, 1))
            -- Keep a current target through small score changes. Never switch mid-swing
            -- if the original victim is still in reach and in view.
            if self.focus == h then score = score + 0.12 end
            if distance <= (self.c.AttackRange or 4) then
                if self.attackTarget == h then return { root = root, h = h, distance = distance } end
                score = score + 1
            end
            if score > bestScore then
                best = { root = root, h = h, distance = distance }
                bestScore = score
            end
        end
    end
    return best
end

-- A listener walks to a recorded sound, never to a hidden player's live position.
-- Only the original emitter can be struck, and only near a fresh cue.
local function heardVictim(self, now)
    local cue = self.cue
    if not cue or not cue.character or now - cue.time > (self.c.SoundAttackSeconds or 1.25) then
        return
    end
    local reach = self.c.AttackRange or 4
    if (cue.position - self.root.Position).Magnitude > reach then return end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character == cue.character then
            local root, h = living(cue.character)
            if root and (root.Position - self.root.Position).Magnitude <= reach
                and (root.Position - cue.position).Magnitude <= reach
                and clearLine(self, root, cue.character) then
                return h
            end
            return
        end
    end
end

local function remember(self, position, time, cue)
    self.lastKnown, self.lastKnownAt = position, time
    self.cue, self.searchGoal = cue, nil
end

local function intercept(self, target)
    local position = target.root.Position
    if self.navigator.failures > 0 then return position end
    local v = target.root.AssemblyLinearVelocity
    local lead = Vector3.new(v.X, 0, v.Z) * math.min(target.distance / 30, 0.7)
    if lead.Magnitude > 8 then lead = lead.Unit * 8 end
    return position + lead
end

local function followMemory(self, now)
    local last = self.lastKnown
    if last and now - self.lastKnownAt < (self.c.MemorySeconds or 12) then
        local far = not self.navigator:Reached(last, 2)
        if self.c.Blind then
            if far then return "Investigate", last end
            return "Idle"
        end
        if not self.searchGoal and far and self.navigator.failures < 2 then
            return self.cue and "Investigate" or "Search", last
        end
        if not self.searchGoal or now >= self.searchUntil
            or self.navigator:Reached(self.searchGoal, 3) or self.navigator.failures >= 2 then
            self.navigator:Stop()
            local angle = self.random:NextNumber(0, 2 * math.pi)
            local radius = self.random:NextNumber(5, 14)
            self.searchGoal = last + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
            self.searchUntil = now + 3
        end
        return "Search", self.searchGoal
    end
    remember(self, nil, nil, nil)
    local points = self.c.PatrolPoints
    if self.c.Blind or not points or #points == 0 then return "Idle" end
    if not points[self.patrol] or self.navigator:Reached(points[self.patrol], 4)
        or self.navigator.failures >= 2 then
        self.navigator:Stop()
        self.patrol = self.patrol % #points + 1
    end
    return "Patrol", points[self.patrol]
end

local function setState(self, state)
    if self.state ~= state then
        self.state = state
        self.model:SetAttribute("HorrorKitState", state)
    end
end

function Brain:Move(goal, now)
    if self.destroyed then return end
    self.goal = goal
    self.navigator:Move(goal, now or os.clock())
end

local function attack(self, victim, now)
    -- Selection (including range and obstruction) runs again on every tick.
    -- Losing a target cancels windup. A hit commits a cooldown across all targets.
    if self.attackTarget ~= victim then
        self.attackTarget = victim
        self.attackAt = now + (self.c.Windup or 0.45)
    end
    if now >= self.attackAt and now >= self.cooldownUntil then
        self.cooldownUntil = now + (self.c.AttackCooldown or 2)
        self.attackTarget = nil
        victim:TakeDamage(self.c.Damage or 25)
    end
end

function Brain:Stun(seconds)
    if self.destroyed or seconds <= 0 then return end
    self.stunUntil = math.max(self.stunUntil, os.clock() + math.min(seconds, 10))
    self.attackTarget, self.focus = nil, nil
    remember(self, nil, nil, nil)
    self:Move(nil)
    setState(self, "Stunned")
end

function Brain:Step()
    if self.destroyed then return end
    if not self.model:IsDescendantOf(workspace) or self.humanoid.Health <= 0
        or not self.root:IsDescendantOf(self.model) or not self.humanoid:IsDescendantOf(self.model) then
        self:Destroy()
        return
    end
    local now, c = os.clock(), self.c
    if now < self.stunUntil then return end

    local state, goal, victim
    local target = not c.Blind and sightTarget(self)
    self.focus = target and target.h or nil
    if target then
        remember(self, target.root.Position, now, nil)
        if target.distance <= (c.AttackRange or 4) then
            victim = target.h
        else
            state, goal = "Chase", intercept(self, target)
        end
    else
        local heard = self.bus:Hear(self.root.Position, c.HearingRange or 75, 3,
            self.model, self.cursor, self.stunUntil)
        -- Two nearby runners can alternate as the loudest source each tick.
        -- Finish a valid swing before switching, without extending its cue.
        if heard and c.Blind and self.attackTarget and self.cue and self.cue.character ~= heard.character then
            victim = heardVictim(self, now)
        end
        if heard and not victim then
            remember(self, heard.position, heard.time, heard)
        end
        if c.Blind and not victim then victim = heardVictim(self, now) end
        if not victim then state, goal = followMemory(self, now) end
    end
    -- Consume this sample even during chases, so old distractions cannot rewind a pursuit.
    self.cursor = self.bus.sequence
    if victim then
        state = "Attack"
    else
        self.attackTarget = nil
    end
    setState(self, state)
    -- A synchronous attribute listener may stun or unregister this rig.
    if self.destroyed or self.state ~= state then return end
    local rushing = state == "Chase" or (c.Blind and state == "Investigate"
        and self.cue and now - self.cue.time <= (c.SoundAttackSeconds or 1.25))
    self.humanoid.WalkSpeed = rushing and (c.ChaseSpeed or 19) or (c.WalkSpeed or 8)
    self:Move(goal, now)
    if victim then attack(self, victim, now) end
end

function Brain:Stop()
    if self.destroyed then return end
    self.navigator:Stop()
    self.goal, self.attackTarget, self.focus = nil, nil, nil
    self.stunUntil, self.cursor, self.patrol = 0, self.bus.sequence, 0
    remember(self, nil, nil, nil)
    self.humanoid.WalkSpeed = self.initialSpeed
    setState(self, "Idle")
end

function Brain:Destroy()
    if self.destroyed then return end
    self:Stop()
    self.destroyed = true
    self.navigator:Destroy()
end

return Brain
