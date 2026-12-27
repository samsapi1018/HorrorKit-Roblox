-- Server-side encounter scheduler. Supply a Seed for repeatable event selection.
local Director = {}
Director.__index = Director

function Director.new(config)
    config = config or {}
    return setmetatable({
        config = config,
        tension = 0,
        phase = "Build",
        clock = 0,
        phaseAge = 0,
        nextEvent = 0,
        events = {},
        ids = {},
        last = {},
        random = Random.new(config.Seed or 42),
    }, Director)
end

function Director:Register(event)
    assert(type(event.Id) == "string" and type(event.Run) == "function")
    assert(not self.events[event.Id], "Duplicate event")
    self.events[event.Id] = event
    table.insert(self.ids, event.Id)
    table.sort(self.ids)
end

local function eligible(self, event, snapshot, pressure)
    if event.Phase and event.Phase ~= self.phase then return false end
    if pressure >= (event.MaxPressure or 0.85) then return false end
    if self.clock - (self.last[event.Id] or -math.huge) < (event.Cooldown or 30) then return false end
    if event.CanRun then
        local ok, allowed = pcall(event.CanRun, snapshot)
        if not ok then warn("HorrorKit CanRun", event.Id, allowed) end
        return ok and allowed == true
    end
    return true
end

function Director:Step(dt, snapshot)
    dt = math.clamp(dt, 0, 2)
    self.clock = self.clock + dt
    self.phaseAge = self.phaseAge + dt
    local c = self.config
    local pressure = math.clamp(snapshot.Pressure or 0, 0, 1)
    local noise = math.clamp(snapshot.Noise or 0, 0, 1)
    local isolation = math.clamp(snapshot.Isolation or 0, 0, 1)
    local vulnerability = math.clamp(snapshot.Vulnerability or 0, 0, 1)
    local target = math.clamp(0.18 + 0.35 * pressure + 0.2 * noise
        + 0.15 * isolation + 0.12 * vulnerability, 0, 1)
    self.tension = self.tension + (target - self.tension) * (1 - math.exp(-dt / 5))

    local phase = self.phase
    if phase == "Build" and (self.phaseAge >= (c.BuildSeconds or 25) or self.tension > 0.65) then
        self.phase = "Peak"
    elseif phase == "Peak" and (self.phaseAge >= (c.PeakSeconds or 15) or pressure > 0.85) then
        self.phase = "Recovery"
    elseif phase == "Recovery" and self.phaseAge >= (c.RecoverySeconds or 20) and pressure < 0.5 then
        self.phase = "Build"
    end
    if phase ~= self.phase then self.phaseAge = 0 end
    if self.clock < self.nextEvent or self.phase == "Recovery" or (snapshot.Alive or 0) == 0 then
        return
    end

    local pool, total = {}, 0
    for _, id in ipairs(self.ids) do
        local event = self.events[id]
        local weight = math.max(0, event.Weight or 1)
        if weight > 0 and eligible(self, event, snapshot, pressure) then
            total = total + weight
            table.insert(pool, { event = event, limit = total })
        end
    end
    if total == 0 then return end
    local pick = self.random:NextNumber(0, total)
    for _, entry in ipairs(pool) do
        if pick <= entry.limit then
            local event = entry.event
            self.last[event.Id] = self.clock
            self.nextEvent = self.clock + (c.EventInterval or 10)
            task.spawn(function()
                local ok, err = pcall(event.Run, snapshot)
                if not ok then warn("HorrorKit event", event.Id, err) end
            end)
            return event.Id
        end
    end
end

return Director
