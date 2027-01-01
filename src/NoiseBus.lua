-- Server-side acoustic events. Share one bus across all enemies in an encounter.
local NoiseBus = {}
NoiseBus.__index = NoiseBus

function NoiseBus.new()
    return setmetatable({ items = {}, limit = 128, sequence = 0 }, NoiseBus)
end

function NoiseBus:Clear()
    -- Existing listeners can keep their cursors across a restart.
    table.clear(self.items)
end

function NoiseBus:Emit(position, radius, source)
    assert(typeof(position) == "Vector3" and position.Magnitude < math.huge, "Expected a finite Vector3")
    assert(type(radius) == "number" and radius == radius, "Expected a numeric sound radius")

    -- Pin the emitting life. A Player may have a different character at impact.
    local character
    if typeof(source) == "Instance" then
        if source:IsA("Player") then
            character = source.Character
        elseif source:IsA("Model") then
            character = source
        end
    end

    self.sequence = self.sequence + 1
    if #self.items >= self.limit then table.remove(self.items, 1) end
    table.insert(self.items, {
        id = self.sequence,
        time = os.clock(),
        position = position,
        radius = math.clamp(radius, 0, 150),
        source = source,
        character = character,
    })
end

-- Choose the strongest audible event. Newer events win ties, including within a tick.
-- Pass a cursor to skip consumed events without consuming them for other listeners.
function NoiseBus:Hear(position, range, maxAge, ignore, afterId, minTime, onlyCharacter)
    local now = os.clock()
    while self.items[1] and now - self.items[1].time > 10 do
        table.remove(self.items, 1)
    end
    local best, bestScore = nil, 0
    for i = #self.items, 1, -1 do
        local event = self.items[i]
        if afterId and event.id <= afterId then break end
        local age = now - event.time
        if age > maxAge or (minTime and event.time < minTime) then break end
        if (ignore == nil or event.source ~= ignore)
            and (not onlyCharacter or event.character == onlyCharacter) then
            local reach = math.min(range, event.radius)
            local distance = (position - event.position).Magnitude
            if reach > 0 and distance < reach then
                local score = (1 - distance / reach) * (1 - age / math.max(maxAge, 0.01))
                if score > bestScore then
                    best, bestScore = event, score
                end
            end
        end
    end
    return best
end

return NoiseBus
