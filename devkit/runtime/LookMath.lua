--!nonstrict
-- Scalar grading, zone falloffs and shot timing. No services or state.
local M = {}
-- key, display name, minimum, maximum, step
M.controls = {
    {"Hour", "Clock / hour", 0, 23.9, 0.1},
    {"Brightness", "Sun or moon", 0, 5, 0.05},
    {"Exposure", "Exposure / EV", -3, 2, 0.05},
    {"Ambient", "Interior fill", 0, 1, 0.01},
    {"Sky", "Sky fill", 0, 1, 0.01},
    {"Shadow", "Shadow softness", 0, 1, 0.01},
    {"Fog", "Fog density", 0, 0.85, 0.01},
    {"Haze", "Haze", 0, 6, 0.05},
    {"Temperature", "Cool to warm", -1, 1, 0.01},
    {"Contrast", "Contrast", -0.5, 0.6, 0.01},
    {"Saturation", "Saturation", -1, 0.5, 0.01},
    {"Bloom", "Bloom", 0, 1.5, 0.01},
    {"Snow", "Snowfall", 0, 1, 0.01},
    {"Wind", "Crosswind", -20, 20, 1},
    {"Aurora", "Northern lights", 0, 1, 0.01},
    {"Storm", "Storm strength", 0, 1, 0.01},
    {"Lightning", "Sheet lightning", 0, 1, 0.01},
}
M.presets = {"Aurora", "Whiteout", "Dawn", "Ward", "Flood"}
local palette = {
    -- time, sun, EV, interior, sky, shadow, fog, haze, tint, contrast, sat, bloom, snow, wind, aurora, storm, lightning
    Aurora   = {0.3, 2.2, 0.05, 0.10, 0.41, 0.37, 0.25, 1.10, -0.58, 0.09, -0.15, 0.28, 0.28, -3, 0.88, 0, 0},
    Whiteout = {5.4, 1.8, 0.15, 0.14, 0.54, 0.83, 0.54, 3.55, -0.63, 0.06, -0.38, 0.17, 0.95, 16, 0, 0.7, 0},
    Dawn     = {6.6, 2.4, 0.10, 0.15, 0.47, 0.58, 0.28, 1.75, 0.27, 0.07, -0.16, 0.29, 0.13, 3, 0, 0, 0},
    Ward     = {1.6, 1.6, -0.45, 0.06, 0.23, 0.22, 0.37, 1.90, -0.41, 0.14, -0.29, 0.18, 0, 0, 0, 0, 0},
    Flood    = {2.1, 0.8, -0.50, 0.08, 0.18, 0.31, 0.45, 2.55, 0.87, 0.12, -0.14, 0.43, 0, 0, 0, 0, 0},
}
function M.limit(x, lo, hi, default)
    if type(x) ~= "number" or x ~= x or math.abs(x) == math.huge then return default end
    return math.max(lo, math.min(hi, x))
end

function M.settings(name, overrides)
    local base = palette[name]
    if not base then return nil end
    local out = {}
    for i, field in ipairs(M.controls) do
        out[field[1]] = M.limit(overrides and overrides[field[1]], field[3], field[4], base[i])
    end
    return out
end

function M.blend(a, b, alpha)
    local out = {}
    alpha = M.limit(alpha, 0, 1, 0)
    for _, field in ipairs(M.controls) do
        local k = field[1]
        local d = b[k] - a[k]
        if k == "Hour" then d = ((d + 12) % 24) - 12 end
        out[k] = a[k] + d * alpha
    end
    out.Hour = out.Hour % 24
    return out
end

-- Optional slow, single pulse across the sky, never a sequence of flashes.
function M.lightning(t)
    if t < 0 or t > 2 then return 0 end
    return math.sin(math.pi * t / 2)^2
end

-- Smallest signed distance to an interior face in object space.
function M.depth(part, worldPoint)
    local p, size = part.CFrame:PointToObjectSpace(worldPoint), part.Size
    return math.min(size.X/2 - math.abs(p.X), size.Y/2 - math.abs(p.Y), size.Z/2 - math.abs(p.Z))
end

function M.zoneGain(depth, fade)
    if depth < 0 then return 0 end
    if fade <= 0 then return 1 end
    local t = math.min(1, depth/fade)
    return t*t*(3 - 2*t)
end

function M.trackName(s)
    if type(s) ~= "string" or #s > 40 or not s:match("^[%w_%-][%w_ %-]*$") then return nil end
    return (s:gsub(" +$", ""))
end

-- IDs stay strings. Converting long asset IDs to floating point can damage precision.
function M.asset(s)
    if type(s) ~= "string" then return nil end
    local id = s:match("^%s*rbxassetid://([1-9]%d*)%s*$") or s:match("^%s*([1-9]%d*)%s*$")
    if id and #id <= 19 then return "rbxassetid://" .. id end
    return nil
end

function M.shots(track)
    local keys = {}
    for _, value in ipairs(track:GetChildren()) do
        if value:IsA("CFrameValue") and value:GetAttribute("W13Key") then
            if #keys >= 128 then return nil, "Maximum 128 keys per track" end
            table.insert(keys, {
                name = value.Name, value = value.Value,
                seconds = M.limit(value:GetAttribute("Seconds"), 0.1, 30, 2),
                fov = M.limit(value:GetAttribute("FOV"), 10, 100, 65),
                ease = value:GetAttribute("Ease") or "Smooth",
            })
        end
    end
    if #keys == 0 then return nil, "Empty track" end
    table.sort(keys, function(a, b) return a.name < b.name end)
    local total = 0
    for i, key in ipairs(keys) do
        if i > 1 and key.name == keys[i - 1].name then return nil, "Duplicate key " .. key.name end
        total = total + key.seconds
    end
    return keys, total
end

-- A key's Seconds is the travel time TO the next key. The last key holds.
function M.phase(keys, t)
    for i = 1, #keys - 1 do
        local k = keys[i]
        if t < k.seconds then
            local a = math.max(0, t/k.seconds)
            if k.ease == "Cut" then a = 0
            elseif k.ease == "Smooth" then a = a*a*(3 - 2*a) end
            return i, i + 1, a
        end
        t = t - k.seconds
    end
    return #keys, #keys, 1
end

return M
