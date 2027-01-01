-- Server-side movement sampling, encounter pacing and tactical NPC updates.
local Players = game:GetService("Players")
local Director = require(script.Parent.Director)
local Brain = require(script.Parent.TacticalBrain)
local NoiseBus = require(script.Parent.NoiseBus)

local Runtime = {}
Runtime.__index = Runtime

local TICK_SECONDS = 0.25
local NEARBY = 35
local THREATS = { Chase = true, Attack = true, Investigate = true, Search = true }

local function active(model, brain)
    return not brain.destroyed and model:IsDescendantOf(workspace)
        and brain.root.Parent == model
        and brain.humanoid.Parent == model
        and brain.humanoid.Health > 0
end

function Runtime.new(config)
    config = config or {}
    local quietSpeed = config.QuietSpeed or 6
    assert(type(quietSpeed) == "number" and quietSpeed >= 0, "Invalid QuietSpeed")
    return setmetatable({
        director = Director.new(config),
        bus = NoiseBus.new(),
        enemies = {},
        samples = {},
        quietSpeed = quietSpeed,
        running = false,
        generation = 0,
        destroyed = false,
    }, Runtime)
end

function Runtime:AddEnemy(model, config)
    assert(not self.destroyed, "Runtime destroyed")
    assert(not self.enemies[model], "Enemy already registered")
    local brain = Brain.new(model, self.bus, config)
    self.enemies[model] = brain
    return brain
end

function Runtime:RemoveEnemy(model)
    local brain = self.enemies[model]
    if not brain then
        return false
    end
    self.enemies[model] = nil
    brain:Destroy()
    return true
end

function Runtime:RegisterEvent(event)
    assert(not self.destroyed, "Runtime destroyed")
    self.director:Register(event)
end

-- Compare consecutive grounded samples of the same rig. Spawn, dismount,
-- landing, long server stalls and teleports must not create a trail of footsteps.
local function footsteps(self, samples, player, character, humanoid, root, dt)
    if humanoid.Sit or humanoid.FloorMaterial == Enum.Material.Air then
        return 0
    end
    local previous = self.samples[player]
    samples[player] = { root = root, position = root.Position }
    if not previous or previous.root ~= root or dt <= 0 or dt > 2 then
        return 0
    end

    local delta = root.Position - previous.position
    local speed = math.sqrt(delta.X * delta.X + delta.Z * delta.Z) / dt
    if speed > self.quietSpeed and delta.Magnitude < 60 * dt then
        local loudness = math.min(speed / 20, 1)
        self.bus:Emit(root.Position, 12 + 48 * loudness, character)
        return loudness
    end
    return 0
end

local function nearby(root, others)
    for _, other in ipairs(others) do
        if root ~= other and (root.Position - other.Position).Magnitude < NEARBY then
            return true
        end
    end
    return false
end

local function sample(self, dt, players)
    assert(not self.destroyed, "Runtime destroyed")
    local living, threats, samples = {}, {}, {}
    local noise, vulnerability, isolation, pressure = 0, 0, 0, 0
    for _, player in ipairs(players) do
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local h = character and character:FindFirstChildOfClass("Humanoid")
        if root and root:IsA("BasePart") and h and h.Health > 0
            and character:IsDescendantOf(workspace) and not character:FindFirstChildOfClass("ForceField") then
            table.insert(living, root)
            vulnerability = vulnerability + math.clamp(1 - h.Health / math.max(h.MaxHealth, 1), 0, 1)
            noise = noise + footsteps(self, samples, player, character, h, root, dt)
        end
    end
    self.samples = samples

    -- Count exposed players once each, even when several NPCs are hunting together.
    for model, brain in pairs(self.enemies) do
        if THREATS[brain.state] and active(model, brain) then
            table.insert(threats, brain.root)
        end
    end
    for _, root in ipairs(living) do
        if not nearby(root, living) then
            isolation = isolation + 1
        end
        if nearby(root, threats) then
            pressure = pressure + 1
        end
    end
    local n = math.max(#living, 1)
    return {
        Alive = #living,
        Noise = noise / n,
        Vulnerability = vulnerability / n,
        Isolation = isolation / n,
        Pressure = pressure / n,
    }
end

function Runtime:Snapshot(dt)
    return sample(self, dt, Players:GetPlayers())
end

function Runtime:Start()
    assert(not self.destroyed, "Runtime destroyed")
    if self.running then
        return
    end
    self.running = true
    self.generation = self.generation + 1
    local generation = self.generation

    task.spawn(function()
        local last = os.clock()
        while self.running and self.generation == generation do
            local now = os.clock()
            local dt = now - last
            last = now
            -- Share the roster only. Each brain still checks the current character,
            -- health, protection, position and line of sight at decision time.
            local players = Players:GetPlayers()
            self.director:Step(dt, sample(self, dt, players))

            -- Path computation is asynchronous inside the navigator. No per-NPC
            -- loop survives removal, and event callbacks can stop the runtime.
            for model, brain in pairs(self.enemies) do
                if not self.running or self.generation ~= generation then
                    return
                end
                if not active(model, brain) then
                    self:RemoveEnemy(model)
                else
                    local ok, err = pcall(brain.Step, brain, players)
                    if not ok then
                        brain:Stop()
                        warn("HorrorKit NPC", model, err)
                    end
                end
            end
            task.wait(TICK_SECONDS)
        end
    end)
end

local function halt(self)
    self.running = false
    self.generation = self.generation + 1
    self.samples = {}
    self.bus:Clear()
end

-- Pause with registrations intact. Start can resume, even on the same frame.
function Runtime:Stop()
    if self.destroyed then
        return
    end
    halt(self)
    for _, brain in pairs(self.enemies) do
        brain:Stop()
    end
end

function Runtime:Destroy()
    if self.destroyed then
        return
    end
    self.destroyed = true
    halt(self)
    for model in pairs(self.enemies) do
        self:RemoveEnemy(model)
    end
end

return Runtime
