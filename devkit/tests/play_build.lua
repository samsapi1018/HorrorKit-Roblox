return function(import)
    import("helpers/scene").install()
    local State, Play = import("runtime/PlayState"), import("plugin/Play")
    local origin = CFrame.new(14, 50, 290) * CFrame.Angles(0, 1.3, 0)
    local station, list, items = Play.demo(origin), {}, {}
    for _, p in ipairs(station:GetDescendants()) do
        if p:HasTag("W13Action") then
            assert(p:IsA("BasePart") and p.Anchored)
            local a = State.read(p)
            table.insert(list, a)
            items[a.kind] = a
        end
    end
    assert(#list == 10 and station.PrimaryPart == station.Outpost and station.Parent == nil)
    assert((origin:PointToObjectSpace(station.Outpost.Position)-Vector3.new(0,0.1,24)).Magnitude < 0.001)
    local s = State.new(list)
    assert(s.chapter == "Outpost" and not s:apply(items.Door))
    for _, a in ipairs(list) do if State.isFuse(a) then assert(s:apply(a)) end end
    assert(s:objectives() == "Relay  4/4")
    assert(s:apply(items.Circuit) and s:apply(items.Door))
    assert(s:apply(s.checkpoints.Gate) and s:fail() and s:resume())
    assert(s.used[items.Door] and s.chapter == "Gate" and s:apply(items.Exit))
    local rig = Play.sled(origin)
    assert(rig.PrimaryPart == rig.Pilot and rig.Pilot:HasTag("W13Sled"))
    assert((origin:PointToObjectSpace(rig.Pilot.Position)-Vector3.new(0,2.15,0)).Magnitude < 0.001)
    local count = 0
    for _, p in ipairs(rig:GetChildren()) do
        if p:IsA("BasePart") and p ~= rig.Pilot then
            local weld = p:FindFirstChild("WeldConstraint")
            assert(weld and weld.Part0 == rig.Pilot and weld.Part1 == p and not p.Anchored)
            count += 1
        end
    end
    assert(count >= 16 and not rig.Pilot.Anchored)
end
