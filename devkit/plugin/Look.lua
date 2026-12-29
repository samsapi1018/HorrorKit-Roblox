--!nonstrict
local Math = require(script.Parent.Parent.runtime.LookMath)
local Environment = require(script.Parent.Parent.runtime.LookEnvironment)
local Camera = require(script.Parent.Parent.runtime.LookCamera)
local Motion = require(script.Parent.Parent.runtime.LookMotion)
local Look = {}

local function storage()
    return game:GetService("ReplicatedStorage")
end

local function selected(kind)
    local selection = game:GetService("Selection"):Get()
    local o = selection[1]
    assert(#selection == 1 and o:IsA(kind) and o:IsDescendantOf(workspace), "Select one " .. kind .. " in Workspace")
    return o
end

local function owned(parent, name, kind, create)
    local obj = parent:FindFirstChild(name)
    if obj then
        assert(obj:IsA(kind) and obj:GetAttribute("W13Owned") == true, "Name in use by unrelated content: " .. name)
    elseif create then
        obj = Instance.new(kind)
        obj.Name = name
        obj:SetAttribute("W13Owned", true)
        obj.Parent = parent
    end
    return obj
end

-- Also usable by an isolated demo script. Changes are recorded by the caller.
function Look.apply(name, overrides)
    local p = assert(Math.settings(name, overrides), "Unknown lighting preset")
    local light = game:GetService("Lighting")
    Environment.validate(light)
    local folder = owned(storage(), "W13Look", "Folder", true)
    local preset = owned(folder, "Preset", "StringValue", true)
    Environment.lighting(light, p)
    for key, value in pairs(p) do folder:SetAttribute(key, value) end
    preset.Value = name
    return p
end

local function visuals(page, ctx)
    page:section("Lighting desk", "Apply writes Lighting and adjusts the current Atmosphere. Undo steps back one change. Press Play with the runtime for weather and zones.")
    local fields, profile, auto = {}, nil, nil
    local weatherStep, weatherClear = Environment.weather()
    local preview, nextUpdate
    local function stopWeather()
        if preview then preview:Disconnect() preview = nil end
        weatherClear()
    end
    ctx:onHide(stopWeather)
    ctx:cleanup(stopWeather)
    local function read()
        local values = {}
        for key, field in pairs(fields) do values[key] = field:get() end
        return Math.settings(profile:get(), values)
    end
    local function apply()
        local name, p = profile:get(), read()
        ctx:edit("Grade scene", function() Look.apply(name, p) end)
        ctx:status("Applied " .. name .. " with current sliders")
    end
    local function set(name, p)
        local nextValues = assert(Math.settings(name, p), "Invalid preset")
        profile:set(name)
        for k, field in pairs(fields) do field:set(nextValues[k]) end
    end
    local function changed(_, final)
        if final and auto:get() then apply() end
    end
    profile = page:choice("Scene", Math.presets, "Aurora", function(name)
        set(name)
        if auto:get() then apply() end
    end)
    auto = page:toggle("Apply on release", false)
    page:button("Apply lighting + weather", apply, "primary")
    page:row("Load place", function()
        local folder = storage():FindFirstChild("W13Look")
        local values = assert(Environment.read(folder), "Apply a look in this place first")
        set(folder.Preset.Value, values)
        ctx:status("Loaded place controls")
    end, "Reset sliders", function()
        set(profile:get())
        if auto:get() then apply() end
    end)
    page:row("Preview sky", function()
        ctx:assertEdit()
        stopWeather()
        nextUpdate = 0
        preview = game:GetService("RunService").Heartbeat:Connect(function(dt)
            nextUpdate = nextUpdate + dt
            if nextUpdate >= 0.1 then
                local ok, err = pcall(weatherStep, read(), nextUpdate)
                nextUpdate = 0
                if not ok then stopWeather() ctx:status(tostring(err), true) end
            end
        end)
        ctx:status("Weather preview on. Look north (-Z) for aurora")
    end, "Stop sky", stopWeather)
    page:section("Compare", "Save local presets on this computer. Applying a slot also loads its controls.")
    local function save(slot)
        local values = read()
        values.Preset = profile:get()
        ctx.plugin:SetSetting("W13Color" .. slot, values)
        ctx:status("Saved look " .. slot)
    end
    local function recall(slot)
        local values = ctx.plugin:GetSetting("W13Color" .. slot)
        assert(type(values) == "table", "Save look " .. slot .. " first")
        set(values.Preset, values)
        apply()
    end
    page:row("Save A", function() save("A") end, "Save B", function() save("B") end)
    page:row("Apply A", function() recall("A") end, "Apply B", function() recall("B") end)
    local initial = Math.settings("Aurora")
    for _, d in ipairs(Math.controls) do
        if d[1] == "Hour" then page:section("Light and shadows") end
        if d[1] == "Fog" then page:section("Air and color") end
        if d[1] == "Snow" then page:section("Snow and aurora", "Storm adds gusts and drives snow down faster. Increase snowfall for a denser squall.") end
        fields[d[1]] = page:slider(d[2], d[3], d[4], d[5], initial[d[1]], changed)
    end
    page:section("Interior transition", "Select an existing volume part. The runtime blends to a stock look inside it. Higher priority wins.")
    local zone = page:choice("Inside", Math.presets, "Ward")
    local priority = page:slider("Priority", -10, 10, 1, 1)
    page:button("Assign selected volume", function()
        local part = selected("BasePart")
        if not part:HasTag("W13LookZone") then
            assert(part:GetAttribute("Preset") == nil, "Existing Preset attribute on selected part")
        end
        ctx:edit("Set look zone", function()
            part:SetAttribute("Preset", zone:get())
            part:SetAttribute("W13Priority", priority:get())
            part:AddTag("W13LookZone")
        end)
        ctx:status("Assigned " .. zone:get() .. " to " .. part.Name)
    end)
end

local function shots(page, ctx)
    page:section("Camera tracks", "Move the Studio camera. Add each view in order. Travel belongs to the view you are leaving. The last view holds.")
    local name = page:input("Track", "Arrival")
    local seconds = page:slider("Seconds", 0.1, 30, 0.1, 2)
    local ease = page:choice("Transition", {"Smooth", "Linear", "Cut"}, "Smooth")
    local fov = page:slider("FOV", 10, 100, 1, 65)
    local function track(create)
        local label = assert(Math.trackName(name:get()), "Track needs 1-40 letters, digits, spaces, - or _")
        local store = assert(owned(storage(), "W13Shots", "Folder", create), "Add the first view")
        return assert(owned(store, label, "Folder", create), "Track missing: " .. label)
    end
    local function ordered(t)
        local result = {}
        for _, o in ipairs(t:GetChildren()) do
            if o:IsA("CFrameValue") and o:GetAttribute("W13Key") then table.insert(result, o) end
        end
        table.sort(result, function(a,b) return a.Name < b.Name end)
        return result
    end
    local function setTiming(key)
        key:SetAttribute("Seconds", seconds:get())
        key:SetAttribute("Ease", ease:get())
        key:SetAttribute("FOV", fov:get())
    end
    local function report(t)
        local keys, total = Math.shots(t)
        assert(keys, total)
        ctx:status(string.format("%s / %d views / %.1fs", t.Name, #keys, total))
    end
    local stopShot
    local function stop()
        if stopShot then stopShot() stopShot = nil end
    end
    ctx:onHide(stop)
    ctx:cleanup(stop)
    page:row("Use view FOV", function()
        local camera = assert(workspace.CurrentCamera, "No camera")
        fov:set(Math.limit(math.floor(camera.FieldOfView + 0.5), 10, 100, 65))
    end, "Track info", function() report(track(false)) end)
    local index = page:slider("Edit key", 1, 128, 1, 1)
    local function keyAt()
        local t = track(false)
        return assert(ordered(t)[index:get()], "Choose a key on this track"), t
    end
    page:button("Append current view", function()
        assert(not stopShot, "Stop preview before recording")
        local view = assert(workspace.CurrentCamera, "No camera").CFrame
        local t, count
        ctx:edit("Record camera", function()
            t = track(true)
            local keys = ordered(t)
            count = #keys + 1
            assert(count <= 128, "Choose another track")
            local id = count == 1 and 1 or (tonumber(keys[count-1].Name) or 999) + 1
            assert(id <= 999 and not t:FindFirstChild(string.format("%03d", id)), "Keep numbered key names")
            local key = Instance.new("CFrameValue")
            key.Name = string.format("%03d", id)
            key:SetAttribute("W13Key", true)
            key.Value = view
            setTiming(key)
            key.Parent = t
        end)
        index:set(count)
        report(t)
    end, "primary")
    page:row("Load timing", function()
        local key = keyAt()
        seconds:set(Math.limit(key:GetAttribute("Seconds"), 0.1, 30, 2))
        fov:set(Math.limit(key:GetAttribute("FOV"), 10, 100, 65))
        ease:set(key:GetAttribute("Ease") or "Smooth")
    end, "Set timing", function()
        local key, t = keyAt()
        ctx:edit("Retime shot", function() setTiming(key) end)
        report(t)
    end)
    page:row("Replace view", function()
        assert(not stopShot, "Stop preview before recording")
        local key, t = keyAt()
        local view = assert(workspace.CurrentCamera, "No camera").CFrame
        ctx:edit("Replace shot", function() key.Value = view end)
        report(t)
    end, "Delete key", function()
        stop()
        local key, t = keyAt()
        ctx:edit("Remove shot", function() key:Destroy() end)
        index:set(math.max(1, index:get()-1))
        ctx:status("Removed key from " .. t.Name)
    end)
    local speed = page:slider("Preview speed", 0.1, 3, 0.1, 1)
    local function play(scrub)
        ctx:assertEdit()
        stop()
        stopShot = Camera.play(track(false), speed:get(), scrub, function() stopShot = nil end)
    end
    page:slider("Scrub %", 0, 100, 1, 0, function(percent, final)
        if final then play(percent/100) end
    end)
    page:row("Play", function() play(nil) end, "Stop / restore", stop)
    page:button("Link track to selected action part", function()
        local part = selected("BasePart")
        local t = track(false)
        assert(Math.shots(t))
        ctx:edit("Link camera cue", function() part:SetAttribute("W13Cue", t.Name) end)
        ctx:status("Linked " .. t.Name .. " to " .. part.Name)
    end)
end

local function audio(page, ctx)
    page:section("Sound design", "Select a part for a one-shot emitter or a volume for looping ambience. Use an audio ID permitted in this experience.")
    local name = page:input("Cue", "Knock")
    local asset = page:input("Audio ID", "")
    local mode = page:choice("Type", {"One shot", "Zone loop"}, "One shot")
    local space = page:choice("Acoustics", {"Dry", "Corridor", "Vault"}, "Dry")
    local gain = page:slider("Volume", 0, 2, 0.05, 0.5)
    local radius = page:slider("Range", 8, 320, 1, 70)
    local function soundSettings()
        local label = assert(Math.trackName(name:get()), "Enter a short cue name")
        local id = assert(Math.asset(asset:get()), "Enter a valid audio asset ID")
        return label, id, mode:get() == "Zone loop"
    end
    local function configure(sound, id, loop)
        sound.SoundId, sound.Looped = id, loop
        sound.RollOffMode = Enum.RollOffMode.InverseTapered
        sound.RollOffMinDistance, sound.RollOffMaxDistance = 6, radius:get()
        sound.Volume = loop and 0 or gain:get()
        sound:SetAttribute("W13Gain", gain:get())
        local reverb = owned(sound, "W13Room", "ReverbSoundEffect", true)
        reverb.Enabled = space:get() ~= "Dry"
        reverb.DecayTime = if space:get() == "Vault" then 3.4 else 1.3
        reverb.WetLevel, reverb.DryLevel = -12, 0
    end
    page:button("Write emitter to selected part", function()
        local part = selected("BasePart")
        local label, id, loop = soundSettings()
        local existing = owned(part, label, "Sound", false)
        if existing then owned(existing, "W13Room", "ReverbSoundEffect", false) end
        ctx:edit("Assign audio", function()
            local sound = owned(part, label, "Sound", true)
            configure(sound, id, loop)
            sound:RemoveTag(loop and "W13Sound" or "W13ZoneAudio")
            sound:AddTag(loop and "W13ZoneAudio" or "W13Sound")
        end)
        ctx:status("Wrote " .. label .. " on " .. part.Name)
    end)
    local audition
    local function stop()
        if audition then audition:Destroy() audition = nil end
    end
    ctx:cleanup(stop)
    ctx:onHide(stop)
    page:row("Audition", function()
        ctx:assertEdit()
        stop()
        local part = selected("BasePart")
        local _, id, loop = soundSettings()
        audition = Instance.new("Sound")
        audition.Archivable = false
        configure(audition, id, loop)
        audition.Volume, audition.Parent = gain:get(), part
        audition:Play()
        ctx:status("Listen near the part. Check Output for ID permissions")
    end, "Stop sound", stop)
end

local function animation(page, ctx)
    page:section("Motion by AI state", "Select a rig with a Humanoid or AnimationController. Use compatible clips permitted for this place.")
    local state = page:choice("State", Motion.states, "Idle")
    local id = page:input("Animation ID", "")
    local speed = page:slider("Speed", 0.1, 3, 0.1, 1)
    local fade = page:slider("Fade", 0, 1, 0.05, 0.15)
    local loop = page:toggle("Loop clip", true)
    local cancel
    local function stop()
        if cancel then cancel() cancel = nil end
    end
    ctx:cleanup(stop)
    ctx:onHide(stop)
    page:button("Bind clip to rig state", function()
        stop()
        local rig, url = selected("Model"), assert(Math.asset(id:get()), "Enter a valid animation asset ID")
        local host = assert(Motion.host(rig), "Rig needs a Humanoid or AnimationController")
        ctx:edit("Bind motion", function()
            local clips = owned(rig, "W13Animations", "Folder", true)
            local clip = owned(clips, state:get(), "Animation", true)
            clip.AnimationId = url
            clip:SetAttribute("Speed", speed:get())
            clip:SetAttribute("Fade", fade:get())
            clip:SetAttribute("Loop", loop:get())
            if not host:FindFirstChildOfClass("Animator") then Instance.new("Animator", host) end
            rig:AddTag("W13Rig")
        end)
        ctx:status("Bound " .. state:get() .. " to " .. rig.Name)
    end)
    page:row("Try state", function()
        ctx:assertEdit()
        stop()
        local rig = selected("Model")
        local set, cleanup = Motion.bind(rig)
        cancel = cleanup
        assert(rig.W13Animations:FindFirstChild(state:get()), "Bind this state first")
        set(state:get())
        ctx:status("Check Studio Output for asset permissions")
    end, "Stop clip", stop)
end

function Look.build(ui, ctx)
    visuals(ui:page("Visuals"), ctx)
    local page = ui:page("Cinematic")
    shots(page, ctx)
    audio(page, ctx)
    animation(page, ctx)
end

return Look
