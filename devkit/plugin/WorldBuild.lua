-- Each builder stages a complete Model off the DataModel. The plugin owns insertion.
local Plan = require(script.Parent.WorldPlan)
local Build = {}

local function model(parent, name)
    local m = Instance.new("Model")
    m.Name, m.Parent = name, parent
    return m
end

local function part(parent, name, cf, size, material, rgb, solid, class)
    local p = Instance.new(class or "Part")
    p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
    p.CanCollide = solid == true
    p.CanQuery, p.CanTouch = p.CanCollide, false
    p.Material, p.Color = Enum.Material[material], Color3.fromHex(rgb)
    p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end

local function marker(parent, name, cf, size)
    local p = part(parent, name, cf, size or Vector3.new(2, 0.25, 2), "Neon", "4DDCCA")
    p.Transparency = 1
    p.CastShadow = false
    return p
end

local function lamp(p, range, intensity)
    local light = Instance.new("PointLight")
    light.Color, light.Brightness, light.Range, light.Parent = p.Color, intensity, range, p
    return light
end

local function ridge(parent, cf, width, height, radius, name, mat, rgb)
    for i = 0, 1 do
        part(parent, name, cf * CFrame.Angles(0, math.pi*i, 0) * CFrame.new(0, height/2, -radius/2),
            Vector3.new(width, height, radius), mat, rgb, false, "WedgePart")
    end
end

function Build.pine(group, cf, size, solid)
    local m = model(group, "Fir")
    local C, V = CFrame.new, Vector3.new
    part(m, "Bark", cf * C(0, 0.29*size, 0), V(0.048, 0.66, 0.048)*size, "Wood", "514540", solid)
    for i = 1, 3 do
        local span = size * (0.22 - 0.036*i)
        local h = size * (0.41 - 0.02*i)
        local tier = cf * C(0, (0.18*i - 0.04)*size, 0) * CFrame.Angles(0, i*1.94, 0)
        ridge(m, tier, span*1.06, h, span, "Needles", "Grass", i == 1 and "142F32" or "254748")
        ridge(m, tier * C(0, 0.026*size, 0), span*1.08, h*1.05, span*0.94, "Rime", "Snow", "C1D5E0")
    end
end

local function summit(parent, cf, height, rand)
    local m = model(parent, "Ridge")
    for i = 1, 3 do
        local p = cf * CFrame.new((i-2)*42, -40, 0) * CFrame.Angles(0, rand()*math.pi, (rand()-0.5)*0.58)
        local h = (height + 40) * (0.65 + rand()*0.35)
        local w, depth = 35 + 39*rand(), 60 + 55*rand()
        ridge(m, p, w, h, depth, "Scree", "Slate", i == 2 and "4E626C" or "61737F")
        ridge(m, p * CFrame.new(0, h*0.47, 0), w + 0.8, h*0.56, depth*0.56, "Icecap", "Snow", "CEE1EF")
    end
end

local function camp(parent, origin)
    local C, V, R = CFrame.new, Vector3.new, CFrame.Angles
    local m = model(parent, "FieldStation")
    local cf = origin * C(-30, 0, 7) * R(0, math.rad(66), 0)
    part(m, "Floor", cf * C(0, 0.2, 0), V(16, 0.7, 14), "WoodPlanks", "65534A", true)
    part(m, "Rear", cf * C(0, 4.3, -6), V(16, 8, 0.8), "WoodPlanks", "66423E", true)
    for _, s in ipairs({-1, 1}) do
        part(m, "Wall", cf * C(7.5*s, 4.3, 0), V(1, 8, 12), "WoodPlanks", "6E493C", true)
        part(m, "Wall", cf * C(5*s, 4.3, 6), V(5.5, 8, 0.8), "WoodPlanks", "6E493C", true)
        part(m, "WarmGlass", cf * C(4.9*s, 4.5, 6.45), V(3.8, 3.4, 0.1), "Neon", "F4A554")
        for _, size in ipairs({V(4, 0.16, 0.18), V(0.18, 3.6, 0.18)}) do
            part(m, "Mullion", cf * C(4.9*s, 4.5, 6.6), size, "Wood", "413432")
        end
        local roof = cf * C(4.6*s, 9.05, 0) * R(0, 0, -s*0.43)
        part(m, "Roof", roof, V(10.5, 0.55, 16), "Wood", "3D3841", true)
        part(m, "Cornice", roof * C(0, 0.6, 0), V(10.7, 0.78, 16.5), "Snow", "DAE4EC")
    end
    part(m, "StovePipe", cf * C(5, 10.6, -4), V(1.5, 7, 1.5), "Metal", "514849")
    lamp(part(m, "PorchLight", cf * C(0, 7.1, 6.8), V(0.5, 0.85, 0.5), "Neon", "FFBE72"), 22, 2.7)
    for i = 1, 4 do
        part(m, "SupplyCase", cf * C(5, 1.3, -6 + i*2.5), V(3, 1.75, 2.3), "WoodPlanks", "B58C62", true)
    end
    -- A pair of reflective launch poles frames the track without obstructing it.
    for _, s in ipairs({-1, 1}) do
        local post = origin * C(19*s, 0, -10)
        part(m, "Pole", post * C(0, 4, 0), V(0.35, 8, 0.35), "Metal", "7C827D", true)
        part(m, "Flag", post * C(s*1.8, 6.8, 0), V(3.5, 2.1, 0.15), "Fabric", "C15332")
        part(m, "Band", post * C(0, 3.8, 0), V(0.4, 0.55, 0.4), "Neon", "FFD999")
    end
end

function Build.guides(parent, origin, gates, visible)
    local m = model(parent, "Guides")
    m:SetAttribute("W13Route", true)
    for i, p in ipairs(gates) do
        local gate = marker(m, string.format("Gate%02d", i), origin * CFrame.new(p.x, p.y, -p.d), Vector3.new(2, 2, 2))
        gate:SetAttribute("W13Order", i)
        gate.Transparency = visible and 0.35 or 1
        if i == 1 then m.PrimaryPart = gate end
    end
    return m
end

local function crossing(parent, cf, width)
    local C, V = CFrame.new, Vector3.new
    local m = model(parent, "FrozenFord")
    part(m, "Channel", cf * C(0, 0.03, 0), V(87, 0.05, 10), "Ice", "569AA9")
    for _, s in ipairs({-1, 1}) do
        for i = 1, 7 do
            part(m, "Shelf", cf * C(s*(width*0.5 + 3*i), 0.15, 4.3*(-1)^i)
                * CFrame.Angles(0, i*0.7, 0.22), V(3.3, 1, 2.2), "Glacier", "A9D6E0")
        end
    end
    for i = -4, 4 do
        part(m, "Timber", cf * C(0, 0.095, i*1.22), V(width - 1, 0.105, 1.17), "WoodPlanks", "66544A")
    end
end

function Build.pass(origin, gates, seed, density, plant)
    assert(density >= 0 and density <= 100, "Set density between 0 and 100")
    local segments = Plan.segments(gates)
    local C, R, V = CFrame.new, CFrame.Angles, Vector3.new
    local rand, forest = Plan.random(seed + 177), Plan.random(seed + 779)
    local root = model(nil, "MountainPass")
    root:SetAttribute("W13Seed", seed)
    root:SetAttribute("W13Density", density)
    local guides = Build.guides(root, origin, gates, false)
    root.PrimaryPart = guides.PrimaryPart
    local land = model(root, "Landscape")
    local trees, horizon, snow = model(land, "Forest"), model(land, "Range"), model(land, "Snowfield")
    marker(land, "SledStart", origin*C(-5, 0, 0))
    marker(land, "SledStart2", origin*C(5, 0, 0))
    marker(land, "CampSpawn", origin*C(-7, 0, 12))
    marker(land, "CampSpawn2", origin*C(7, 0, 12))
    local finish = gates[#gates]
    local last = origin * C(finish.x, finish.y, -finish.d)
    marker(land, "SledFinish", last)
    part(snow, "Plateau", origin * C(0, -6, 22), V(212, 12, 44.04), "Snow", "E3ECF5", true)
    part(snow, "Runout", last * C(0, -6, -45), V(160, 12, 90.04), "Snow", "E0EDF4", true)
    camp(land, origin)
    local treeCount = 0
    local nextPeak = -10
    for i, segment in ipairs(segments) do
        local a, b = segment.a, segment.b
        local d, x, y = (a.d+b.d)/2, (a.x+b.x)/2, (a.y+b.y)/2
        local span, fall, bend = b.d-a.d, a.y-b.y, b.x-a.x
        local dz = math.sqrt(span^2 + fall^2)
        local bed = origin * C(x, y, -d) * R(-math.atan(fall / span), 0, 0)
        local half = 52
        local w = segment.width
        local ford = i == math.floor(#segments*0.42) or i == math.floor(#segments*0.77)
        part(snow, "Powder", bed * C(0, -6, 0), V(half*2, 12, dz + 0.04), "Snow", "E3ECF5", true)
        local trail = bed * R(0, -math.atan(bend/dz), 0)
        local strip = part(snow, "Track", trail * C(0, 0.012, 0), V(w, 0.035, math.sqrt(dz^2 + bend^2)+1.5),
            "Snow", "BCD1E1")
        strip:SetAttribute("W13Trail", true)
        if ford then crossing(land, bed, w) end
        for _, side in ipairs({-1, 1}) do
            -- Banks tilt up to meet the skyline. Current lane and banks share the same pitch.
            local bank = bed * C(side*(half - 1), 0, 0) * R(0, 0, side*0.27)
            part(snow, "Bank", bank * C(side*59, -10, 0), V(120, 20, dz+1.7), "Snow", "D6E5F4", true)
            if d >= nextPeak then
                summit(horizon, origin * C(x + side*(209+rand()*30), y+8, -d), 95 + rand()*144, rand)
            end
            if d > 26 and i%3 == 0 then
                local reflect = trail * C(side*(w/2+1.4), 0, 0)
                part(snow, "Stake", reflect * C(0, 1.6, 0), V(0.28, 3.8, 0.28), "Wood", "744539")
                part(snow, "Reflector", reflect * C(0, 3.45, 0), V(0.31, 0.52, 0.31), "Neon", "FFA665")
            end
            if d > 28 then
                local xEdge = w*0.5 + math.abs(bend)*0.5 + 6
                local frequency = 0.14 + 0.86 * math.min(1, segment.progress^1.7 * 2.4)
                for j = 1, 4 do
                    local roll, fraction, offset, height, yaw = forest(), forest(), forest(), forest(), forest()
                    local z = (fraction-0.5)*dz*0.84
                    local floor
                    if j <= 2 then
                        local distance = xEdge + (j-1+offset)*(47 - xEdge)/2
                        if not ford then floor = bed * C(side*distance, 0, z) end
                    else
                        floor = bank * C(side*((j-3+offset)*33+8), 0, z)
                    end
                    if floor and roll < density*frequency/100 and treeCount < 220 then
                        local treeCF = C(floor.Position)*R(0, yaw*math.pi*2, 0)
                        if plant then
                            plant(trees, treeCF, 16+height*18)
                            if j <= 2 then
                                local trunk = part(trees, "Trunk", treeCF*C(0,4,0), V(1.1,10,1.1), "Wood", "514540", true)
                                trunk.Transparency = 1
                            end
                        else
                            Build.pine(trees, treeCF, 16+height*18, j<=2)
                        end
                        treeCount = treeCount + 1
                    end
                end
                if not ford and i%2 == 0 then
                    part(snow, "Drift", bed*C(side*(xEdge+6), -0.6, 0)*R(rand()*0.28, rand(), side*0.2),
                        V(11, 3, 7), "Snow", "DCEAF0")
                end
            end
        end
        if d >= nextPeak then nextPeak = d + 68 end
    end
    for i = -2, 2 do
        summit(horizon, last*C(112*i, 0, -212-rand()*35), 95+rand()*126, rand)
    end
    root:SetAttribute("W13TreeCount", treeCount)
    return root
end

-- All room variants have the same 10-stud portals. The next room snaps to Exit.
function Build.room(origin, kind)
    local C, V, R = CFrame.new, Vector3.new, CFrame.Angles
    local room = model(nil, kind)
    local flooded = kind == "Sump"
    local function block(name, cf, size, material, color, solid)
        return part(room, name, origin * cf, size, material, color, solid)
    end
    room.PrimaryPart = marker(room, "Entrance", origin)
    marker(room, "Exit", origin * C(0, 0, -40))
    local zone = marker(room, "Climate", origin * C(0, 7, -20), V(36, 16, 40))
    zone:SetAttribute("Preset", flooded and "Flood" or "Ward")
    zone:AddTag("W13LookZone")
    block("Floor", C(0, -0.5, -20), V(36, 1, 40), flooded and "Concrete" or "WoodPlanks", "62544F", true)
    block("Ceiling", C(0, 14.5, -20), V(36, 1, 40), "Concrete", "555A5E", true)
    for _, s in ipairs({-1, 1}) do
        block("Masonry", C(s*17.5, 7, -20), V(1, 14, 40), "Brick", "8F9087", true)
        block("Dado", C(s*16.98, 2.5, -20), V(0.14, 5, 40), "Concrete", "405853")
        block("Rail", C(s*16.77, 5, -20), V(0.3, 0.28, 40), "Wood", "4D3532")
        for _, z in ipairs({-0.5, -39.5}) do
            block("Jamb", C(s*11, 7, z), V(12, 14, 1), "Concrete", "656B66", true)
        end
        for i = 0, 3 do
            local z = -5-i*10
            block("Pillar", C(s*16.4, 7, z), V(1.4, 14, 1.6), "Concrete", "555B58", true)
            block("Supply", C(s*6, 13, z), V(0.54, 0.63, 10), "Metal", "5B5651")
        end
    end
    for _, z in ipairs({-0.5, -39.5}) do
        block("Lintel", C(0, 12, z), V(10, 4, 1), "Concrete", "656B66", true)
    end
    for _, z in ipairs({-9, -31}) do
        block("Ballast", C(0, 13.5, z), V(5.3, 0.45, 1.2), "Metal", "3D393A")
        local bulb = block("Tube", C(0, 13.2, z), V(5, 0.3, 0.75), "Neon", flooded and "FF482E" or "B9FFD8")
        lamp(bulb, 21, 1.6):AddTag("W13Flicker")
    end

    if kind == "Cell block" then
        for _, s in ipairs({-1, 1}) do
            for i = 1, 2 do
                local z = -10 - (i-1)*20
                block("Frame", C(s*13, 1.4, z), V(5, 0.55, 9), "Metal", "534641", true)
                block("Mattress", C(s*13, 2, z), V(4.9, 0.7, 8.8), "Fabric", "8D998D", true)
                block("Pillow", C(s*13, 2.7, z-3), V(3, 0.7, 2), "Fabric", "A9AAA3")
                for j = -7, 7 do
                    if j < 2 or j > 6 then
                        block("Grate", C(s*8, 6, z+j*1.2), V(0.21, 12, 0.21), "Metal", "3D4441", true)
                    end
                end
                block("Transom", C(s*8, 11, z), V(0.5, 0.55, 19), "Metal", "333F39", true)
                marker(room, "CellStart" .. ((s+1)+i), origin*C(s*10.4, 0, z+5)*R(0, s*math.pi/2, 0))
            end
            block("Partition", C(s*12.5, 7, -20), V(9, 14, 0.5), "Brick", "646D67", true)
        end
    elseif kind == "Theatre" then
        block("Pedestal", C(0, 1.4, -20), V(1.7, 3, 3), "Metal", "57676E", true)
        block("OperatingTable", C(0, 3.1, -20), V(4.4, 0.4, 9.5), "Metal", "A1A79F", true)
        block("Cushion", C(0, 3.42, -20), V(4, 0.4, 9), "Fabric", "425D51", true)
        block("Boom", C(0, 12, -20), V(0.28, 4, 0.28), "Metal", "646761")
        for i = 1, 6 do
            local cf = C(0, 10, -20)*R(0, i*math.pi/3, 0)*C(1.25, 0, 0)
            block("Shroud", cf, V(1.4, 0.55, 1.4), "Metal", "77796C")
            local bulb = block("Lens", cf*C(0, -0.28, 0), V(0.9, 0.16, 0.9), "Neon", "DEFFEF")
            if i == 1 then lamp(bulb, 11, 3) end
        end
        for i = 1, 5 do
            local z = -5 - i*4.9
            block("Cabinet", C(14, 2.4, z), V(4, 4.8, 4.85), "Metal", "64786E", true)
            for j = 1, 3 do
                block("Pull", C(11.9, j*1.4, z), V(0.24, 0.16, 2), "Metal", "BFB59D")
            end
        end
    else
        local surface = block("FloodSurface", C(0, 0.68, -20), V(33.8, 1.36, 38), "Glass", "264451")
        surface.Transparency, surface.Reflectance = 0.38, 0.22
        for i = 1, 7 do
            block("Step", C((-1)^i*1.8, 0.82, -i*5), V(5, 1.64, 4), "Concrete", "756D65", true)
            block("Pump", C(-13, 1.8, -i*5)*R(0, 0.05*i, 0), V(4, 3.6, 3.5), "DiamondPlate", "7C5744", true)
        end
    end
    return room
end

return Build
