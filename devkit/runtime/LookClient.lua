--!nonstrict
local Math = require(script.Parent.LookMath)
local Camera = require(script.Parent.LookCamera)
local Environment = require(script.Parent.LookEnvironment)

local Client = {}

local function resolve(zones, position, base)
    local best, weight, bestDepth = base, -math.huge, -math.huge
    for _, part in ipairs(zones) do
        if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
            local depth = Math.depth(part, position)
            local priority = Math.limit(part:GetAttribute("W13Priority"), -100, 100, 0)
            if depth >= 0 and (priority > weight or (priority == weight and depth > bestDepth)) then
                local preset = Math.settings(part:GetAttribute("Preset"))
                if preset then best, weight, bestDepth = preset, priority, depth end
            end
        end
    end
    return best
end

local function different(a, b)
    if not a then return true end
    for key, value in pairs(b) do
        local dist = math.abs(a[key] - value)
        if key == "Hour" then dist = math.min(dist, 24 - dist) end
        if dist > 0.002 then return true end
    end
    return false
end

local function updateSounds(active, tags, position, dt)
    for sound in pairs(active) do
        if not sound:IsDescendantOf(workspace) or not tags:HasTag(sound, "W13ZoneAudio")
            or not sound.Parent:IsA("BasePart") then
            sound:Stop()
            sound.Volume, active[sound] = 0, nil
        end
    end
    for _, sound in ipairs(tags:GetTagged("W13ZoneAudio")) do
        if sound:IsA("Sound") and sound:IsDescendantOf(workspace) and sound.Parent:IsA("BasePart") then
            local part = sound.Parent
            local fade = math.min(part.Size.X, part.Size.Y, part.Size.Z) * 0.2
            local wanted = Math.zoneGain(Math.depth(part, position), fade)
                * Math.limit(sound:GetAttribute("W13Gain"), 0, 2, 0.5)
            if wanted > 0 and not active[sound] then
                sound.Volume = 0
                sound:Play()
                active[sound] = true
            end
            if active[sound] then
                sound.Volume = sound.Volume + (wanted - sound.Volume) * (1 - math.exp(-dt * 6))
                if wanted == 0 and sound.Volume < 0.002 then
                    sound:Stop()
                    sound.Volume, active[sound] = 0, nil
                end
            end
        end
    end
end

function Client.start()
    local storage, light = game:GetService("ReplicatedStorage"), game:GetService("Lighting")
    local player = game:GetService("Players").LocalPlayer
    local tags = game:GetService("CollectionService")
    local weather, reset = Environment.weather()
    local active, stopShot = {}, nil
    local function stop()
        if stopShot then stopShot() stopShot = nil end
    end
    local function cue()
        local name = Math.trackName(player:GetAttribute("W13Cue"))
        local shots = storage:FindFirstChild("W13Shots")
        local track = shots and name and shots:FindFirstChild(name)
        if track and track:GetAttribute("W13Owned") and track:IsA("Folder") then
            stop()
            local ok, result = pcall(Camera.play, track, 1, nil, function() stopShot = nil end)
            if ok then stopShot = result else warn("[W13] Camera", result) end
        end
    end
    local triggered = player:GetAttributeChangedSignal("W13CueSerial"):Connect(cue)
    local death = player.CharacterRemoving:Connect(stop)
    local elapsed, current, baseLook, blocked = 0, nil, nil, false
    local function stopWeather()
        reset()
        if current and baseLook and different(current, baseLook) then
            pcall(Environment.lighting, light, baseLook)
        end
        current, baseLook = nil, nil
    end
    local function stopAmbience()
        for sound in pairs(active) do
            sound:Stop()
            sound.Volume, active[sound] = 0, nil
        end
    end
    local function tickScene(dt)
        local cam = workspace.CurrentCamera
        if not cam then return end
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local position = if root and not stopShot then root.Position else cam.CFrame.Position
        updateSounds(active, tags, position, dt)
        local base = Environment.read(storage:FindFirstChild("W13Look"))
        if not base then
            if current then stopWeather() end
            return
        end
        baseLook = base
        local goal = resolve(tags:GetTagged("W13LookZone"), position, base)
        if different(current, goal) then
            current = if current then Math.blend(current, goal, 1 - math.exp(-3 * dt)) else goal
            Environment.lighting(light, current)
        end
        weather(current, dt, character)
    end
    local update = game:GetService("RunService").Heartbeat:Connect(function(dt)
        if blocked then return end
        elapsed = elapsed + dt
        if elapsed < 0.10 then return end
        local ok, message = pcall(tickScene, elapsed)
        elapsed = 0
        if not ok then
            blocked = true
            stopWeather()
            stopAmbience()
            warn("[W13] Look updates suspended", message)
        end
    end)
    return function()
        update:Disconnect()
        triggered:Disconnect()
        death:Disconnect()
        stop()
        stopWeather()
        stopAmbience()
    end
end

return Client
