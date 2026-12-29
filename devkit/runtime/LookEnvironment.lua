--!nonstrict
local Math = require(script.Parent.LookMath)
local Environment = {}

-- Check every reserved name before changing anything. A Studio place may already
-- contain a customized Atmosphere, which is a singleton for rendering purposes.
function Environment.validate(light)
    for name, kind in pairs({W13Air="Atmosphere", W13Grade="ColorCorrectionEffect", W13Bloom="BloomEffect"}) do
        local obj = light:FindFirstChild(name)
        if obj then
            assert(obj:IsA(kind) and obj:GetAttribute("W13Owned") == true, "Reserved Lighting name in use: " .. name)
        end
    end
end

local function effect(light, kind, name)
    local obj = light:FindFirstChild(name)
    if not obj then
        obj = Instance.new(kind)
        obj.Name = name
        obj:SetAttribute("W13Owned", true)
        obj.Parent = light
    end
    return obj
end

function Environment.lighting(light, p)
    Environment.validate(light)
    local air = light:FindFirstChildOfClass("Atmosphere") or effect(light, "Atmosphere", "W13Air")
    local grade = effect(light, "ColorCorrectionEffect", "W13Grade")
    local bloom = effect(light, "BloomEffect", "W13Bloom")
    local warmth = (p.Temperature + 1) * 0.5
    local sky = Color3.fromRGB(120, 175, 245):Lerp(Color3.fromRGB(252, 155, 116), warmth)
    local function tint(scale)
        return Color3.new(sky.R * scale, sky.G * scale, sky.B * scale)
    end
    light.GlobalShadows = true
    light.ShadowSoftness = p.Shadow
    light.ClockTime, light.Brightness = p.Hour, p.Brightness
    light.ExposureCompensation = p.Exposure
    light.Ambient, light.OutdoorAmbient = tint(p.Ambient), tint(p.Sky)
    light.EnvironmentDiffuseScale = 0.4
    light.EnvironmentSpecularScale = 0.8
    air.Color = Color3.fromRGB(170, 206, 241):Lerp(Color3.fromRGB(239, 171, 142), warmth)
    air.Decay, air.Offset = tint(0.62), 0.11
    air.Density, air.Haze, air.Glare = p.Fog, p.Haze, 0.05
    grade.TintColor = Color3.fromRGB(205, 234, 255):Lerp(Color3.new(1, 1, 1), math.min(1, 2 * warmth))
        :Lerp(Color3.fromRGB(255, 173, 148), math.max(0, p.Temperature))
    grade.Contrast, grade.Saturation, grade.Enabled = p.Contrast, p.Saturation, true
    bloom.Enabled, bloom.Intensity, bloom.Threshold, bloom.Size = p.Bloom > 0, p.Bloom, 1.25, 28
end

local function anchor(name, size, parent)
    local p = Instance.new("Part")
    p.Name = name
    p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
    p.Transparency, p.CastShadow, p.Archivable = 1, false, false
    p.Size = size
    p.Parent = parent
    return p
end

local function flakes(parent, near)
    local s = Instance.new("ParticleEmitter")
    s.Name = near and "Drift" or "Flurry"
    -- Keep a thin layer with the moving viewport so a fast sled cannot
    -- outrun every particle before it reaches eye level. Distant ice stays
    -- in world space, giving a second, independent parallax cue.
    s.LockedToPart = near
    s.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    s.Color = ColorSequence.new(Color3.fromRGB(198, 223, 247), Color3.fromRGB(229, 240, 255))
    s.LightEmission, s.LightInfluence = 0.23, 0.35
    s.Size = NumberSequence.new(near and 0.24 or 0.12)
    s.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.13, near and 0.21 or 0.33),
        NumberSequenceKeypoint.new(0.72, 0.31), NumberSequenceKeypoint.new(1, 1),
    })
    s.EmissionDirection, s.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(18, 18)
    s.Lifetime = near and NumberRange.new(2.2, 3.6) or NumberRange.new(1.7, 3.1)
    s.Speed = near and NumberRange.new(8, 11) or NumberRange.new(12, 17)
    s.Rotation, s.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-100, 100)
    s.Rate, s.Enabled, s.Parent = 0, false, parent
    return s
end

-- A north-facing curtain made from translucent light ribbons. The camera-relative
-- mount stops the aurora from sliding past the player as the snowmobile moves.
local function curtain(root)
    local ribbons = {}
    local colors = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 255, 157)),
        ColorSequenceKeypoint.new(0.38, Color3.fromRGB(59, 237, 198)),
        ColorSequenceKeypoint.new(0.76, Color3.fromRGB(101, 178, 243)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(169, 116, 245)),
    })
    for i = 1, 48 do
        local a, b = Instance.new("Attachment"), Instance.new("Attachment")
        a.Parent, b.Parent = root, root
        local beam = Instance.new("Beam")
        beam.Name = "Ribbon"
        beam.Attachment0, beam.Attachment1 = a, b
        beam.Color, beam.Segments, beam.FaceCamera = colors, 8, true
        beam.Width0, beam.Width1 = 58, 82
        beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 1.4
        beam.Parent = root
        ribbons[i] = {a, b, beam}
    end
    return ribbons
end

local function updateCurtain(ribbons, t, strength)
    for i, strip in ipairs(ribbons) do
        local u = (i - 1) / (#ribbons - 1)
        local a = 3 * u - 1.5
        local r = 455 + 62 * math.sin(u * 14 + t * 0.10)
        local h = 159 + 42 * math.sin(u * 11 - t * 0.12) + 11 * math.sin(u * 27 + t * 0.11)
        local low = Vector3.new(r * math.sin(a), h, -r * math.cos(a))
        strip[1].Position = low
        strip[2].Position = low + Vector3.new(-28, 145 + 58 * math.sin(29*u + t*0.16), 32)
        local glow = math.sin(math.pi * u) * strength * (0.21 + 0.06 * math.cos(i * 2.7 + t*0.28))
        strip[3].Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.09, 1 - glow),
            NumberSequenceKeypoint.new(0.4, 1 - glow * 0.41), NumberSequenceKeypoint.new(1, 1),
        })
    end
end

-- Call step at 8-12 Hz for both Studio preview and game clients. No remotes,
-- scripts or persistent geometry in the camera rig.
function Environment.weather()
    local root, drizzle, powder, ice, ribbons, camera, sheet
    local clock, skyUpdate, nextSheet = 0, 0, 5
    local follow, drift
    local function reset()
        if follow then follow:Disconnect() follow = nil end
        if root then root:Destroy() end
        if sheet then sheet:Destroy() sheet = nil end
        root, drizzle, powder, ice, ribbons, camera = nil, nil, nil, nil, nil, nil
    end
    local function step(p, dt, ignore)
        local cam = workspace.CurrentCamera
        if not cam or (p.Snow < 0.01 and p.Aurora < 0.01 and p.Lightning < 0.01) then reset() return end
        if camera ~= cam or not root or root.Parent ~= cam then
            reset()
            camera = cam
            root = anchor("W13Sky", Vector3.new(1,1,1), cam)
            drizzle = anchor("W13Snow", Vector3.new(61, 1, 61), root)
            powder, ice = flakes(drizzle, true), flakes(drizzle, false)
            skyUpdate, nextSheet = 0, clock + 5
            -- Keep the skydome stable during fast vehicle travel. Expensive
            -- curve updates still run at only five ticks per second.
            follow = game:GetService("RunService").Heartbeat:Connect(function()
                if root and root.Parent == cam then
                    if ribbons then root.CFrame = CFrame.new(cam.CFrame.Position) end
                    if drift and drizzle.Parent then drizzle.CFrame = CFrame.new(cam.CFrame.Position + drift) end
                end
            end)
        end
        clock = clock + dt
        root.CFrame = CFrame.new(cam.CFrame.Position)
        if p.Aurora >= 0.01 then
            skyUpdate = skyUpdate - dt
            if not ribbons or skyUpdate <= 0 then
                ribbons = ribbons or curtain(root)
                updateCurtain(ribbons, clock, p.Aurora)
                skyUpdate = 0.19
            end
        elseif ribbons then
            for _, strip in ipairs(ribbons) do
                for _, node in ipairs(strip) do node:Destroy() end
            end
            ribbons = nil
        end
        if p.Lightning >= 0.01 then
            if not sheet then
                sheet = Instance.new("ColorCorrectionEffect")
                sheet.Name, sheet.Archivable, sheet.Parent = "W13Sheet", false, cam
            end
            local age = clock - nextSheet
            sheet.Brightness = 0.26 * p.Lightning * Math.lightning(age)
            if age >= 2 then nextSheet = clock + 11 + 5 * math.sin(clock) end
        elseif sheet then
            sheet:Destroy()
            sheet = nil
        end
        local wind = p.Wind + math.sin(clock * 0.64) * (1 + 4 * p.Storm)
        -- Avoid spawning particles beneath roofs and clear old outdoor particles on entry.
        drift = Vector3.new(-wind, 17, 0)
        drizzle.CFrame = root.CFrame + drift
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignore and {cam, ignore} or {cam}
        local hidden = p.Snow < 0.01 or workspace:Raycast(cam.CFrame.Position, Vector3.new(0, 75, 0), params) ~= nil
        if hidden and powder.Enabled then powder:Clear() ice:Clear() end
        powder.Enabled, ice.Enabled = not hidden, not hidden
        local strength = p.Snow * (0.76 + 0.24 * p.Storm)
        powder.Rate, ice.Rate = 150 * strength, 320 * strength
        powder.Acceleration = Vector3.new(wind * 0.73, -1 - p.Storm * 3, -1)
        ice.Acceleration = Vector3.new(wind * 1.16, -1 - p.Storm * 4, -2)
    end
    return step, reset
end

function Environment.read(folder)
    if not folder or not folder:IsA("Folder") then return nil end
    local preset = folder:FindFirstChild("Preset")
    if not preset or not preset:IsA("StringValue") then return nil end
    return Math.settings(preset.Value, folder:GetAttributes())
end

return Environment
