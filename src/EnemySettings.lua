-- Shared by the tagged example and the Studio editor. The brain itself accepts
-- direct options independently of these authoring ranges and preset defaults.
local Settings = {}

Settings.fields = {
    { key = "VisionRange", label = "Sight (studs)", default = 60, max = 500, sight = true },
    { key = "FOV", label = "View angle (degrees)", default = 110, max = 360, sight = true },
    { key = "HearingRange", label = "Hearing (studs)", default = 65, max = 150 },
    { key = "MemorySeconds", label = "Memory (s)", default = 12, max = 120 },
    { key = "SightPrioritySeconds", label = "Sight priority (s)", default = 1.25, max = 30, sight = true },
    { key = "SearchRadius", label = "Search radius (studs)", default = 14, max = 100, sight = true },
    { key = "SoundAttackSeconds", label = "Sound window (s)", default = 1.25, max = 10, hearingOnly = true },
    { key = "WalkSpeed", label = "Walk speed", default = 8, max = 100 },
    { key = "ChaseSpeed", label = "Chase speed", default = 19, max = 100 },
    { key = "AttackRange", label = "Melee reach (studs)", default = 4, max = 30 },
    { key = "Windup", label = "Windup (s)", default = 0.45, max = 10 },
    { key = "AttackCooldown", label = "Hit cooldown (s)", default = 2, max = 60 },
    { key = "Damage", label = "Damage per hit", default = 70, listener = 25, max = 1000 },
}

local function valid(field, value)
    return type(value) == "number" and value >= 0 and value <= field.max
end

function Settings.defaults(blind)
    local options = { Blind = blind == true }
    for _, field in ipairs(Settings.fields) do
        options[field.key] = options.Blind and field.listener or field.default
    end
    return options
end

-- Malformed attributes on one map rig must not prevent other rigs starting.
function Settings.read(model)
    local blind = model:GetAttribute("Blind")
    local options = Settings.defaults(blind)
    local invalid = {}
    if blind ~= nil and type(blind) ~= "boolean" then table.insert(invalid, "Blind") end
    for _, field in ipairs(Settings.fields) do
        local name = "HK" .. field.key
        local value = model:GetAttribute(name)
        if valid(field, value) then
            options[field.key] = value
        elseif value ~= nil then
            table.insert(invalid, name)
        end
    end
    return options, invalid
end

-- Validate the whole form before writing the first attribute. Hidden fields
-- retain the current preset so switching back cannot reveal stale inputs.
function Settings.parse(blind, inputs)
    local options = Settings.defaults(blind)
    for _, field in ipairs(Settings.fields) do
        if not ((field.sight and blind) or (field.hearingOnly and not blind)) then
            local value = tonumber(inputs[field.key])
            if not valid(field, value) then
                return nil, field.label .. " must be between 0 and " .. field.max .. "."
            end
            options[field.key] = value
        end
    end
    return options
end

function Settings.write(model, options)
    model:SetAttribute("Blind", options.Blind)
    for _, field in ipairs(Settings.fields) do
        model:SetAttribute("HK" .. field.key, options[field.key])
    end
end

return Settings
