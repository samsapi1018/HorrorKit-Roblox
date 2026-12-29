-- Materialize lighting and the sky rig against the shared scene double.
-- This checks structure and ownership, not appearance or GPU performance.
return function(import)
    import("helpers/scene").install()
    local Look = import("plugin/Look")
    local Env = import("runtime/LookEnvironment")
    local Server = import("runtime/LookServer")
    local data = Instance.new("ReplicatedStorage")
    local light = Instance.new("Lighting")
    workspace = Instance.new("Workspace")
    local cam = Instance.new("Camera", workspace)
    workspace.CurrentCamera = cam
    cam.CFrame = CFrame.new(0,0,0)
    local calls, audio = {}, {}
    local heartbeat = {Connect=function(_, fn)
        calls[fn] = true
        return {Disconnect=function() calls[fn] = nil end}
    end}
    local tags = {GetTagged=function(_,tag) assert(tag=="W13Sound") return audio end}
    game = {GetService=function(_, name)
        local services = {ReplicatedStorage=data, Lighting=light, CollectionService=tags, RunService={Heartbeat=heartbeat}}
        return assert(services[name], name)
    end}
    function light:FindFirstChildOfClass(kind)
        for _, item in ipairs(self:GetChildren()) do
            if item:IsA(kind) then return item end
        end
    end
    local function color(r, g, b)
        return {R=r,G=g,B=b,Lerp=function(a, other, t)
            return color(a.R + (other.R - a.R)*t, a.G + (other.G - a.G)*t, a.B + (other.B - a.B)*t)
        end}
    end
    Color3.new = color
    Color3.fromRGB = function(r,g,b) return color(r/255,g/255,b/255) end
    local pack = {new=function(...) return {...} end}
    NumberSequenceKeypoint, NumberSequence, NumberRange = pack, pack, pack
    ColorSequenceKeypoint, ColorSequence, Vector2, RaycastParams = pack, pack, pack, pack
    workspace.Raycast = function() return nil end
    local existing = Instance.new("Atmosphere", light)
    existing.Name = "MyAtmosphere"
    local conflict = Instance.new("Part", light)
    conflict.Name = "W13Grade"
    assert(not pcall(Look.apply, "Dawn"))
    assert(not data.W13Look and not existing.Haze)
    conflict:Destroy()
    Look.apply("Dawn")
    local p = Look.apply("Aurora", {Snow=0.47, Lightning=0.15})
    assert(#light:GetChildren() == 3 and existing.Density == p.Fog)
    assert(light.W13Grade.Enabled and light.W13Bloom.Intensity == p.Bloom)
    assert(data.W13Look.Preset.Value == "Aurora" and Env.read(data.W13Look).Snow == 0.47)
    local step, reset = Env.weather()
    step(p, 0.1)
    local rig = cam.W13Sky
    assert(not rig.Archivable and not rig.CanQuery and cam.W13Sheet)
    local beams, emitters = 0, 0
    for _, node in ipairs(rig:GetDescendants()) do
        if node:IsA("Beam") then
            assert(node.Attachment0 and node.Attachment1)
            beams += 1
        elseif node:IsA("ParticleEmitter") then
            assert(node.Enabled and node.Rate > 0)
            assert(node.LockedToPart == (node.Name=="Drift"))
            emitters += 1
        end
    end
    assert(beams == 48 and emitters == 2)
    cam.CFrame = CFrame.new(50,0,-50)
    for fn in pairs(calls) do fn() end
    assert(rig.Position.X==50 and rig.Position.Z==-50)
    assert(rig.W13Snow.Position.Z==-50)
    step(Look.apply("Dawn"), 0.2)
    assert(not cam.W13Sheet and #rig:GetChildren()==1)
    step(Look.apply("Ward"), 0.1)
    assert(not cam.W13Sky and next(calls)==nil)
    reset()
    reset()

    local function cue(x, loop)
        local p1 = Instance.new("Part", workspace)
        p1.Position = Vector3.new(x,0,0)
        local sound = Instance.new("Sound", p1)
        sound.Name, sound.Looped, sound.RollOffMaxDistance = "Knock", loop, 180
        sound.Stop = function(self) self.playing=false end
        sound.Play = function(self) self.playing=true end
        table.insert(audio, sound)
        return sound
    end
    local near, far, ambient = cue(10, false), cue(40, false), cue(3, true)
    assert(Server.cue(Vector3.zero, "Knock") == near and near.playing)
    assert(not far.playing and not ambient.playing)
    assert(not Server.cue(Vector3.new(-175, 0, 0), "Knock"))
    assert(not Server.cue(Vector3.zero, "Other"))
end
