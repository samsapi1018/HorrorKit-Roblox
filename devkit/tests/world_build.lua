return function(import)
    import("helpers/scene").install()
    local Build, World = import("plugin/WorldBuild"), import("plugin/World")
    local origin = CFrame.new(40,140,-35) * CFrame.Angles(0,0.6,0)
    local root = World.benchmark(origin)
    local land, gates = root.Landscape, root.Guides
    assert(root.Parent == nil and #gates:GetChildren() == 12)
    local n = root:GetAttribute("W13TreeCount")
    assert(n == #land.Forest:GetChildren() and n >= 60 and n <= 220)
    local count = 0
    for _, item in ipairs(root:GetDescendants()) do
        if item:IsA("BasePart") then
            count += 1
            assert(item.Size.X > 0 and item.Size.Y > 0 and item.Size.Z > 0 and item.Anchored)
            assert(item.Position.Magnitude < 1600 and math.abs(item.CFrame.LookVector.Magnitude-1) < 0.0001)
        end
    end
    print("Default pass · " .. n .. " trees · " .. count .. " parts")
    assert(count < 3500)
    local function near(a,b) assert((a-b).Magnitude < 0.001) end
    near(origin:PointToObjectSpace(land.SledStart.Position),Vector3.new(-5,0,0))
    near(origin:PointToObjectSpace(land.SledStart2.Position),Vector3.new(5,0,0))
    near(origin:PointToObjectSpace(land.CampSpawn.Position),Vector3.new(-7,0,12))
    near(origin:PointToObjectSpace(land.CampSpawn2.Position),Vector3.new(7,0,12))
    near(land.SledFinish.Position,gates.Gate12.Position)
    near(land.SledStart.CFrame.LookVector,origin.LookVector)
    local prev = Vector3.zero
    for _, p in ipairs(land.Snowfield:GetChildren()) do
        if p.Name == "Powder" then
            local top = p.CFrame*CFrame.new(0,p.Size.Y/2,0)
            local start = origin:PointToObjectSpace(top*Vector3.new(0,0,(p.Size.Z-0.04)/2))
            assert(math.abs(start.Y-prev.Y) < 0.001 and math.abs(start.Z-prev.Z) < 0.001)
            assert(math.abs(start.X-prev.X) < 35 and p.CanCollide)
            prev = origin:PointToObjectSpace(top*Vector3.new(0,0,-(p.Size.Z-0.04)/2))
        end
    end
    assert(math.abs(prev.Z+640) < 0.001 and math.abs(prev.Y+104) < 0.001)
    for _, name in ipairs({"Cell block", "Theatre", "Sump"}) do
        local room = Build.room(origin,name)
        near(origin:PointToObjectSpace(room.Exit.Position),Vector3.new(0,0,-40))
        assert(room.Climate:HasTag("W13LookZone"))
        assert(room.Climate:GetAttribute("Preset") == (name=="Sump" and "Flood" or "Ward"))
        assert(not room.Climate.CanQuery and not room.Exit.CanCollide)
        assert(room.Floor.CanCollide and room.Ceiling.CanCollide)
        if name == "Cell block" then assert(room.CellStart4) end
    end
end
