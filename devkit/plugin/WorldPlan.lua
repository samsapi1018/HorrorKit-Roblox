-- Route coordinates are studs right, up, downhill (-Z) from the first gate.
-- Keep planning independent of Studio so bad edits fail before geometry is created.
local Plan = {}

function Plan.random(seed)
    local state = math.floor(seed) % 2147483646 + 1
    return function()
        state = (state * 48271) % 2147483647
        return state / 2147483647
    end
end

function Plan.gates(length, drop, seed)
    local rand = Plan.random(seed)
    local points = {{x = 0, y = 0, d = 0}, {x = 0, y = 0, d = 24}}
    local bend = math.min(1, (length - 24) / 620)
    for i, x in ipairs({14, 30, 6, -22, -37, -14, 19, 32, 9, -11}) do
        local t = i / 10
        table.insert(points, {
            x = (x + rand() * 8 - 4) * bend,
            y = -drop * t,
            d = 24 + (length - 24) * t,
        })
    end
    return points
end

local function between(v, a, b)
    return type(v) == "number" and v >= a and v <= b
end

function Plan.segments(gates)
    assert(#gates >= 3 and #gates <= 32, "Choose 3 to 32 route gates")
    local slopes = {}
    for i, p in ipairs(gates) do
        assert(between(p.x, -96, 96) and between(p.y, -360, 0) and between(p.d, 0, 1100),
            "Gate " .. i .. " is outside the pass bounds")
        if i == 1 then
            assert(p.x == 0 and p.y == 0 and p.d == 0, "Start at the route origin")
        else
            local a = gates[i - 1]
            local length = p.d - a.d
            assert(length >= 12 and length <= 160, "Gate " .. i .. " needs 12–160 studs forward spacing")
            assert(p.y <= a.y and a.y - p.y <= 0.35 * length, "Gate " .. i .. " needs a downhill grade of 0–35%")
            assert(math.abs(p.x - a.x) <= length * 0.8, "Gate " .. i .. " turns too sharply")
            if i == 2 then
                assert(p.x == 0 and p.y == 0 and p.d >= 24, "Keep the launch straight and level for 24 studs")
            end
            slopes[i - 1] = (p.x - a.x) / length
        end
    end
    local function tangent(i)
        local left, right = slopes[i - 1], slopes[i]
        if not left or not right or left * right <= 0 then return 0 end
        return 2 * left * right / (left + right)
    end

    -- Monotone cubic interpolation keeps turns inside the authored x bounds.
    -- Grades stay linear so each pair of adjacent snow slabs shares an edge.
    local out, last = {}, gates[1]
    local length = gates[#gates].d
    for i = 2, #gates do
        local a, b = gates[i - 1], gates[i]
        local span = b.d - a.d
        local count = math.ceil(span / 20)
        for j = 1, count do
            local t = j / count
            local p = {
                x = a.x + (b.x - a.x) * t*t*(3 - 2*t)
                    + span * t*(1 - t) * ((1 - t)*tangent(i - 1) - t*tangent(i)),
                y = a.y + (b.y - a.y) * t,
                d = a.d + span * t,
            }
            local progress = (last.d + p.d) / (2 * length)
            local open = math.max(0, math.min(1, (0.68 - progress) / 0.5))
            table.insert(out, {a = last, b = p, width = 18 + 24 * open, progress = progress})
            last = p
        end
    end
    assert(length >= 160, "The course must be at least 160 studs")
    return out
end

-- The accept callback can reject hits (steep slopes, voids, protected trails).
-- Rejected candidates don't consume an asset slot or reserve space.
function Plan.scatter(seed, radius, count, spacing, accept)
    assert(between(count, 1, 100) and between(radius, 1, 180) and spacing > 0, "Brush exceeds limits")
    local rand, out = Plan.random(seed), {}
    for _ = 1, count * 9 do
        local phi, r = rand() * math.pi * 2, math.sqrt(rand()) * radius
        local x, z = r * math.cos(phi), r * math.sin(phi)
        local free = true
        for _, p in ipairs(out) do
            if (x - p.x)^2 + (z - p.z)^2 < spacing^2 then
                free = false
                break
            end
        end
        if free then
            local hit = accept(x, z)
            if hit then
                table.insert(out, {x = x, z = z, hit = hit, yaw = rand() * math.pi * 2, scale = 0.8 + 0.4*rand()})
                if #out == count then break end
            end
        end
    end
    return out
end

return Plan
