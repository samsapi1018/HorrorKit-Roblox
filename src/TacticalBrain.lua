-- Server-side perception and combat. Step never waits for a path or an attack.
local Players = game:GetService("Players")
local Navigator = require(script.Parent.Navigator)

local Brain = {}
Brain.__index = Brain

local numericOptions = {
    "AttackCooldown", "AttackRange", "ChaseSpeed", "Damage", "FOV", "HearingRange",
    "MemorySeconds", "RepathSeconds", "SearchRadius", "SightPrioritySeconds", "SoundAttackSeconds", "StuckSeconds",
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

local function inCone(self, part, range, threshold)
    local delta = part.Position - self.root.Position
    local distance = delta.Magnitude
    return distance <= range and (distance < 0.01 or self.root.CFrame.LookVector:Dot(delta.Unit) >= threshold)
end

-- Return pursuit visibility and a separate, stricter line for melee. A head
-- over a counter gives away a location, but does not open a path for a hit.
local function sight(self, root, character, range, fov)
    local threshold = math.cos(math.rad(math.clamp(fov, 0, 360) / 2))
    if not inCone(self, root, range, threshold) then return false, false end
    if clearLine(self, root, character) then return true, true end
    local head = character:FindFirstChild("Head")
    if head and head:IsA("BasePart") and inCone(self, head, range, threshold) then
        return clearLine(self, head, character), false
    end
    return false, false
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
    local visible = sight(self, root, character, range or self.c.VisionRange or 70, fov or self.c.FOV or 110)
    return visible
end

local function living(character)
    if not character or not character:IsDescendantOf(workspace) then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    local h = character:FindFirstChildOfClass("Humanoid")
    if root and root:IsA("BasePart") and h and h.Health > 0 and not character:FindFirstChildOfClass("ForceField") then
        return root, h
    end
end

local function sightTarget(self, players)
    local best, bestScore = nil, -math.huge
    local range, reach = self.c.VisionRange or 70, self.c.AttackRange or 4
    for _, player in ipairs(players or Players:GetPlayers()) do
        local ch = player.Parent == Players and player.Character
        local root, h = living(ch)
        if root then
            local distance = (root.Position - self.root.Position).Magnitude
            local score = 1 - distance / math.max(range, 1)
                + 0.2 * (1 - h.Health / math.max(h.MaxHealth, 1))
            if self.focus == h then score = score + 0.12 end
            local close = distance <= reach
            local locked = close and self.attackTarget == h
            -- Skip rays only if even the maximum possible score loses.
            if locked or score + (close and 1 or 0) > bestScore then
                local visible, clear = sight(self, root, ch, range, self.c.FOV or 110)
                if visible then
                    local canStrike = close and clear
                    if canStrike then score = score + 1 end
                    if (locked and clear) or score > bestScore then
                        best = { root = root, h = h, distance = distance, canStrike = canStrike }
                        if locked and clear then return best end
                        bestScore = score
                    end
                end
            end
        end
    end
    return best
end

-- A listener walks to a recorded sound, never to a hidden player's live position.
-- Only the original emitter can be struck, and only near a fresh cue.
local function heardVictim(self, now, players)
    local cue = self.cue
    if not cue or not cue.character or now - cue.time >= (self.c.MemorySeconds or 12)
        or now - cue.time > (self.c.SoundAttackSeconds or 1.25) then
        return
    end
    local reach = self.c.AttackRange or 4
    if (cue.position - self.root.Position).Magnitude > reach then return end
    for _, player in ipairs(players or Players:GetPlayers()) do
        if player.Parent == Players and player.Character == cue.character then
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

local function remember(self, position, time, cue, direction)
    self.lastKnown, self.lastKnownAt = position, time
    self.cue, self.searchGoal, self.sector = cue, nil, 0
    self.heading = direction
    if not position then
        self.seenCharacter, self.priorityUntil = nil, nil
    end
end

local function observe(self, root, now)
    local velocity = root.AssemblyLinearVelocity
    local flat = Vector3.new(velocity.X, 0, velocity.Z)
    remember(self, root.Position, now, nil, flat.Magnitude >= 2 and flat.Unit or nil)
    self.seenCharacter = root.Parent
    self.priorityUntil = now + math.min(self.c.SightPrioritySeconds or 1.25, self.c.MemorySeconds or 12)
end

-- Only use positions supplied by the bus. A character reference filters
-- sounds by life, never by its position after it disappears from view.
local function listen(self, heard)
    local heading
    if not self.c.Blind and heard.character and self.lastKnown then
        local previous = self.cue and self.cue.character or self.seenCharacter
        if previous == heard.character then
            local delta = heard.position - self.lastKnown
            local flat = Vector3.new(delta.X, 0, delta.Z)
            heading = flat.Magnitude >= 1 and flat.Unit or self.heading
        end
    end
    remember(self, heard.position, heard.time, heard, heading)
end

local function intercept(self, target)
    local position = target.root.Position
    if self.navigator.failures > 0 then return position end
    local v = target.root.AssemblyLinearVelocity
    local lead = Vector3.new(v.X, 0, v.Z) * math.min(target.distance / 30, 0.7)
    if lead.Magnitude > 8 then lead = lead.Unit * 8 end
    return position + lead
end

-- Sweep forward, alternate sides, then check behind the clue. Rotate the
-- next circuit so a long search does not retry the same six destinations.
local sectors = { 0, 60, -60, 120, -120, 180 }
local function nextSearchPoint(self, last, radius)
    if not self.heading then
        local angle = self.random:NextNumber(0, 2 * math.pi)
        self.heading = Vector3.new(math.cos(angle), 0, math.sin(angle))
    end
    local index = self.sector % #sectors + 1
    local turn = math.rad(sectors[index] + 30 * math.floor(self.sector / #sectors))
    local forward = self.heading
    local side = Vector3.new(-forward.Z, 0, forward.X)
    self.sector = self.sector + 1
    local step = radius * math.min(1, 0.5 + self.sector * 0.1)
    return last + (forward * math.cos(turn) + side * math.sin(turn)) * step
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
        local radius = self.c.SearchRadius or 14
        if radius == 0 then return "Search" end
        if not self.searchGoal or now >= self.searchUntil
            or self.navigator:Reached(self.searchGoal, math.min(3, radius * 0.3))
            or self.navigator.failures >= 2 then
            self.navigator:Stop()
            self.searchGoal = nextSearchPoint(self, last, radius)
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

function Brain:Step(players)
    if self.destroyed then return end
    -- Legacy loops sometimes pass their elapsed time as the first argument.
    if type(players) ~= "table" then players = nil end
    if not self.model:IsDescendantOf(workspace) or self.humanoid.Health <= 0
        or not self.root:IsDescendantOf(self.model) or not self.humanoid:IsDescendantOf(self.model) then
        self:Destroy()
        return
    end
    local now, c = os.clock(), self.c
    if now < self.stunUntil then return end

    local state, goal, victim
    local target = not c.Blind and sightTarget(self, players)
    self.focus = target and target.h or nil
    if target then
        observe(self, target.root, now)
        if target.canStrike then
            victim = target.h
        else
            state, goal = "Chase", intercept(self, target)
        end
    else
        if self.priorityUntil and now >= self.priorityUntil then
            self.seenCharacter, self.priorityUntil = nil, nil
        end
        local heard = self.bus:Hear(self.root.Position, c.HearingRange or 75, 3,
            self.model, self.cursor, self.stunUntil, self.seenCharacter)
        -- Two nearby runners can alternate as the loudest source each tick.
        -- Finish a valid swing before switching, without extending its cue.
        if heard and c.Blind and self.attackTarget and self.cue and self.cue.character ~= heard.character then
            victim = heardVictim(self, now, players)
        end
        if heard and not victim then
            listen(self, heard)
        end
        if c.Blind and not victim then victim = heardVictim(self, now, players) end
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
