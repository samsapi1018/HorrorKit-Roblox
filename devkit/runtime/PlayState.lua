-- Server owns one of these per run. No Instances, services or clocks.
local State = {}
State.__index = State
State.kinds = { "Checkpoint", "Fuse", "Search", "Circuit", "Door", "Exit", "Crash" }
State.loot = { "Fuse", "Medkit", "Battery", "Clue" }

local function oneOf(list, key)
    for _, value in ipairs(list) do if value == key then return true end end
    return false
end

function State.validName(value)
    return type(value) == "string" and #value <= 40 and value:match("^[%w_%-][%w_ %-]*$") ~= nil
end

function State.isFuse(action)
    return action.kind == "Fuse" or (action.kind == "Search" and action.loot == "Fuse")
end

-- Reject ambiguous authoring before creating any prompts.
function State.validate(actions)
    local checkpoints, circuits, available, errors = {}, {}, {}, {}
    local start, count = nil, 0
    local function issue(a, why)
        table.insert(errors, (a.label or "Action") .. " • " .. why)
    end
    for _, a in ipairs(actions) do
        count = count + 1
        if not oneOf(State.kinds, a.kind) then issue(a, "Unknown action") end
        if a.kind == "Checkpoint" then
            if not State.validName(a.id) then
                issue(a, "Invalid chapter ID")
            elseif checkpoints[a.id] then
                issue(a, "Duplicate chapter " .. a.id)
            else
                checkpoints[a.id] = a
                if a.start then
                    if start then issue(a, "Multiple starts") else start = a.id end
                end
            end
        end
        if a.kind == "Search" and not oneOf(State.loot, a.loot) then issue(a, "Invalid loot") end
        if a.kind == "Circuit" then
            if type(a.required) ~= "number" or a.required % 1 ~= 0 or a.required < 1 or a.required > 32 then
                issue(a, "Choose a fuse count from 1 to 32")
            elseif not State.validName(a.circuit) then
                issue(a, "Invalid circuit ID")
            elseif circuits[a.circuit] then
                issue(a, "Duplicate circuit " .. a.circuit)
            else
                circuits[a.circuit] = a
            end
        end
        if State.isFuse(a) then
            if State.validName(a.circuit) then
                available[a.circuit] = (available[a.circuit] or 0) + 1
            else
                issue(a, "Invalid fuse circuit")
            end
        end
    end
    if count > 256 then table.insert(errors, "Split this map into groups of at most 256 actions.") end
    if count > 0 and not start then table.insert(errors, "Mark one checkpoint as the start.") end
    for _, a in ipairs(actions) do
        if a.from and a.from ~= "" and not checkpoints[a.from] then issue(a, "Unknown required chapter") end
        if a.kind == "Checkpoint" and a.circuit and a.circuit ~= "" and not circuits[a.circuit] then
            issue(a, "Missing checkpoint circuit")
        end
        if a.kind == "Circuit" and circuits[a.circuit] == a then
            if (available[a.circuit] or 0) < a.required then issue(a, "Too few fuses for " .. a.circuit) end
        elseif State.isFuse(a) or ((a.kind == "Door" or a.kind == "Exit") and a.circuit ~= "") then
            if not circuits[a.circuit] then issue(a, "Missing power circuit") end
        end
        if a.kind == "Crash" or (a.kind == "Exit" and a.id ~= "") then
            if not checkpoints[a.id] then issue(a, "Unknown target checkpoint") end
        end
    end
    return errors, checkpoints, circuits, start
end

local function copy(values)
    local out = {}
    for k, v in pairs(values) do out[k] = v end
    return out
end

function State.new(actions)
    local errors, checkpoints, circuits, start = State.validate(actions)
    assert(#errors == 0, table.concat(errors, "\n"))
    local self = setmetatable({ start = start, checkpoints = checkpoints, circuits = circuits }, State)
    self:restart()
    return self
end

function State:restart()
    self.phase, self.lives = "Running", 5
    self.used, self.fuses, self.powered, self.supplies = {}, {}, {}, {}
    self:save(self.start)
end

function State:save(id)
    if self.phase ~= "Running" or (id ~= nil and not self.checkpoints[id]) then return false end
    self.chapter = id
    self.snapshot = {
        used = copy(self.used), fuses = copy(self.fuses),
        powered = copy(self.powered), supplies = copy(self.supplies),
    }
    return true
end

function State:fail()
    if self.phase ~= "Running" then return false end
    self.lives = self.lives - 1
    self.phase = self.lives > 0 and "Retry" or "Out"
    return true
end

function State:resume()
    if self.phase ~= "Retry" then return false end
    self.phase = "Running"
    for field, value in pairs(self.snapshot) do self[field] = copy(value) end
    return true
end

function State:objectives()
    local items = {}
    for k, v in pairs(self.circuits) do
        local status = self.powered[k] and "ON" or (tostring(self.fuses[k] or 0) .. "/" .. v.required)
        table.insert(items, k .. "  " .. status)
    end
    for k, v in pairs(self.supplies) do table.insert(items, k .. "  " .. v) end
    table.sort(items)
    return table.concat(items, "    •    ")
end

-- Keys are server-side action definitions, never a client-controlled id.
function State:apply(a)
    if self.phase ~= "Running" then return false, self.phase end
    if self.used[a] then return false, "Already used" end
    local kind, group = a.kind, a.circuit
    local source = a.from
    if kind == "Crash" and (not source or source == "") then source = self.start end
    if source and source ~= "" and self.chapter ~= source and not (kind == "Checkpoint" and self.chapter == a.id) then
        return false, "Required chapter  •  " .. source
    end
    if kind == "Checkpoint" then
        if group and group ~= "" and not self.powered[group] then return false, "Restore power to " .. group end
        if not self:save(a.id) then return false, "Unknown chapter" end
        return true, "Checkpoint saved  •  " .. a.id
    elseif kind == "Circuit" then
        local available = self.fuses[group] or 0
        if available < a.required then
            return false, ("Find %d more fuses"):format(a.required - available)
        end
        self.fuses[group] = available - a.required
        self.powered[group] = true
    elseif kind == "Door" or kind == "Exit" then
        if group ~= "" and not self.powered[group] then return false, "Restore power to " .. group end
        if kind == "Exit" then
            if a.id ~= "" then
                if not self.checkpoints[a.id] then return false, "Unknown chapter" end
                self.used[a] = true
                self:save(a.id)
                return true, "Chapter  •  " .. a.id
            end
            self.phase = "Complete"
        end
    elseif kind == "Crash" then
        if not self.checkpoints[a.id] then return false, "Unknown chapter" end
        self.used[a] = true
        self:save(a.id)
        return true, "Signal lost  •  " .. a.id
    elseif State.isFuse(a) then
        self.fuses[group] = (self.fuses[group] or 0) + 1
    elseif kind == "Search" then
        if a.loot ~= "Medkit" then self.supplies[a.loot] = (self.supplies[a.loot] or 0) + 1 end
    else
        return false, "Unknown action"
    end
    self.used[a] = true
    if kind == "Door" then return true, "Door opened" end
    if kind == "Circuit" then return true, "Power restored  •  " .. group end
    if kind == "Exit" then return true, "Escape complete" end
    if a.loot == "Medkit" then return true, "First aid applied" end
    return true, "+1  " .. (kind == "Fuse" and "Fuse" or a.loot)
end

-- Read once per part in the plugin validator or the server. Dynamic values are
-- retained in State, so changing an attribute cannot rewrite an active run.
function State.read(part)
    return {
        part = part, label = part.Name, kind = part:GetAttribute("W13Kind"),
        id = part:GetAttribute("W13Id") or "", circuit = part:GetAttribute("W13Circuit") or "",
        from = part:GetAttribute("W13From") or "",
        start = part:GetAttribute("W13Start") == true, required = part:GetAttribute("W13Required"),
        loot = part:GetAttribute("W13Loot"), cue = part:GetAttribute("W13Cue"),
    }
end

return State
