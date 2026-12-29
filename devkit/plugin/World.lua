local Plan = require(script.Parent.WorldPlan)
local Build = require(script.Parent.WorldBuild)
local World = {}

local function level(cf)
    local dir = cf.LookVector * Vector3.new(1, 0, 1)
    assert(dir.Magnitude > 0.1, "Choose a marker facing along the ground")
    return CFrame.lookAt(cf.Position, cf.Position + dir.Unit)
end

-- Also callable by the demo's runtime Script. No Studio service required.
function World.benchmark(origin)
    return Build.pass(level(origin), Plan.gates(640, 104, 13), 13, 70)
end

local function selection()
    local items = game:GetService("Selection"):Get()
    assert(#items <= 1, "Select just one object")
    local item = items[1]
    if item then
        assert(item:IsDescendantOf(workspace), "Select an object in Workspace")
    end
    return item
end

local function origin(drop)
    local item = selection()
    if item then
        assert(item:IsA("BasePart"), "Select a launch marker Part or clear selection")
        return level(item.CFrame)
    end
    local pos = workspace.CurrentCamera.Focus.Position
    return if drop then CFrame.new(pos.X, math.max(0, pos.Y) + drop + 24, pos.Z) else CFrame.new(pos)
end

local function selectAndFrame(item, cf, behind)
    game:GetService("Selection"):Set({item})
    if cf then
        local cam = workspace.CurrentCamera
        local target = cf*CFrame.new(0, 4, -9)
        cam.CFrame = CFrame.lookAt((cf*CFrame.new(0, 7, behind)).Position, target.Position)
        cam.Focus = target
    end
end

local function selectedGuides()
    local item = selection()
    while item and item ~= workspace do
        if item:GetAttribute("W13Route") then return item end
        local nested = item:FindFirstChild("Guides")
        if nested and nested:GetAttribute("W13Route") then return nested end
        item = item.Parent
    end
    error("Select a pass, a guide group or one of its gates")
end

local function readGuides()
    local gates, points = {}, {}
    for _, p in ipairs(selectedGuides():GetChildren()) do
        local index = p:GetAttribute("W13Order")
        assert(p:IsA("BasePart") and type(index) == "number" and index == math.floor(index)
            and index >= 1 and index <= 32 and not gates[index], "Give each gate a unique W13Order of 1–32")
        gates[index] = p
    end
    assert(gates[1], "Missing first gate")
    local cf = level(gates[1].CFrame)
    local function snap(n)
        return math.round(n * 100) / 100
    end
    for i = 1, 32 do
        local gate = gates[i]
        if gate then
            assert(i == #points+1, "Use consecutive W13Order numbers")
            local p = cf:PointToObjectSpace(gate.Position)
            table.insert(points, {x = snap(p.X), y = snap(p.Y), d = snap(-p.Z)})
        end
    end
    Plan.segments(points)
    return cf, points
end

-- Reject scripts, references, constraints and non-art instances before cloning.
local function templateSize(asset)
    assert(asset and (asset:IsA("Model") or asset:IsA("BasePart")), "Select one static tree or prop")
    local list = asset:GetDescendants()
    table.insert(list, asset)
    assert(#list <= 180, "Use a smaller template (180 instances maximum)")
    local count = 0
    for _, node in ipairs(list) do
        local static = node.ClassName == "Part" or node.ClassName == "MeshPart" or node.ClassName == "UnionOperation"
            or node.ClassName == "WedgePart" or node.ClassName == "CornerWedgePart" or node.ClassName == "TrussPart"
        assert(node.Archivable and (static or node:IsA("Model") or node:IsA("Folder")
            or node:IsA("DataModelMesh") or node:IsA("Decal") or node:IsA("SurfaceAppearance")),
            "Template requires static, archivable art only. Check " .. node.Name)
        if static then count = count + 1 end
    end
    assert(count > 0, "Template needs geometry")
    return #list
end

local function prepareArt(asset, foliage)
    local wrapper = Instance.new("Model")
    wrapper.Name = asset.Name
    local copy = asset:Clone()
    copy.Parent = wrapper
    for _, node in ipairs(wrapper:GetDescendants()) do
        for _, tag in ipairs(node:GetTags()) do node:RemoveTag(tag) end
        for key in pairs(node:GetAttributes()) do node:SetAttribute(key, nil) end
        if node:IsA("BasePart") then
            node.Anchored, node.CanTouch = true, false
            if foliage then node.CanCollide = false node.CanQuery = false end
        end
    end
    wrapper.WorldPivot = CFrame.new(wrapper:GetBoundingBox().Position)
    return wrapper
end

local function cloneArt(asset, parent, cf, scale)
    local wrapper = asset:Clone()
    wrapper:ScaleTo(scale)
    local _, size = wrapper:GetBoundingBox()
    wrapper:PivotTo(cf * CFrame.new(0, size.Y/2, 0))
    wrapper.Parent = parent
end

local function firTemplate(asset)
    assert(asset and asset:IsDescendantOf(workspace), "Select a fir mesh or model from Workspace")
    assert(templateSize(asset) <= 18, "Use lightweight fir art with at most 18 instances")
    local source = prepareArt(asset, true)
    local _, size = source:GetBoundingBox()
    assert(size.Y >= 1 and math.max(size.X,size.Z) <= size.Y*0.6,
        "Firs must be upright and at least 1 stud tall. Keep width and depth below 60% of height.")
    return function(group, cf, height)
        cloneArt(source, group, cf, height/size.Y)
    end
end

local function trailParts()
    local strips = {}
    for _, root in ipairs(workspace:GetChildren()) do
        if root:GetAttribute("W13TreeCount") ~= nil then
            local snow = root:FindFirstChild("Snowfield", true)
            if snow then
                for _, node in ipairs(snow:GetChildren()) do
                    if node:IsA("BasePart") and node:GetAttribute("W13Trail") then table.insert(strips, node) end
                end
            end
        end
    end
    return strips
end

local function scatter(seed, radius, count, spacing, slope, custom)
    local template = custom and selection() or nil
    local cost = custom and templateSize(template) + 1 or 14
    assert(cost*count <= 2400, "Reduce brush count to keep the stamp under 2,400 instances")
    local source = if template then prepareArt(template, false) else nil
    local params = RaycastParams.new()
    if template then params.FilterDescendantsInstances = {template} end
    params.RespectCanCollide = true
    local focus = workspace.CurrentCamera.Focus.Position
    local strips = trailParts()
    local minY = math.cos(math.rad(slope))
    local picks = Plan.scatter(seed, radius, count, spacing, function(x, z)
        local hit = workspace:Raycast(focus + Vector3.new(x, 120, z), Vector3.new(0, -360, 0), params)
        if not hit or hit.Normal.Y < minY or hit.Material == Enum.Material.Water then return end
        for _, trail in ipairs(strips) do
            local p = trail.CFrame:PointToObjectSpace(hit.Position)
            if math.abs(p.X) < trail.Size.X/2 + 6 and math.abs(p.Z) < trail.Size.Z/2 + 6
                and math.abs(p.Y) < 12 then return end
        end
        return hit.Position
    end)
    assert(#picks > 0, "Aim the camera focus over collidable ground away from the course")
    local m = Instance.new("Model")
    m.Name = "Scatter_" .. tostring(seed)
    for _, p in ipairs(picks) do
        local cf = CFrame.new(p.hit) * CFrame.Angles(0, p.yaw, 0)
        if source then cloneArt(source, m, cf, p.scale)
        else Build.pine(m, cf, p.scale*24, true) end
    end
    return m, #picks
end

-- Sculpt a native, separate 192×96×192 snow ridge only in empty voxels.
local function terrainPatch(ctx, seed)
    local item = selection()
    assert(item and item:IsA("BasePart"), "Select a Part at the base of the new ridge")
    local center = item.Position + Vector3.new(0, item.Size.Y/2, 0)
    local bounds = Region3.new(center-Vector3.new(96, 0, 96), center+Vector3.new(96, 96, 96)):ExpandToGrid(4)
    local terrain = workspace.Terrain
    local channels = terrain:ReadVoxelChannels(bounds, 4, {"SolidMaterial", "SolidOccupancy", "LiquidOccupancy"})
    local size = channels.Size
    local material, occupancy = channels.SolidMaterial, channels.SolidOccupancy
    for x = 1, size.X do
        for z = 1, size.Z do
            local a, b = 2*x/size.X-1, 2*z/size.Z-1
            local ridge = 1 - math.sqrt(a*a + b*b)
            local detail = 0.33*math.noise(a*2.3, b*2.3, seed*0.17) + 0.16*math.noise(a*6, b*6, seed*0.37)
            local top = math.clamp(ridge * (0.92+detail) * size.Y, 0, size.Y-1)
            for y = 1, size.Y do
                assert(occupancy[x][y][z] == 0 and channels.LiquidOccupancy[x][y][z] == 0
                    and material[x][y][z] == Enum.Material.Air, "Occupied terrain. Move the marker to empty space")
                local v = math.clamp(top-(y-1), 0, 1)
                if v > 0 then
                    material[x][y][z] = y > top-1.4 and Enum.Material.Snow or Enum.Material.Rock
                    occupancy[x][y][z] = v
                end
            end
        end
    end
    ctx:edit("Sculpt snow ridge", function()
        terrain:WriteVoxels(bounds, 4, material, occupancy)
    end)
end

function World.build(ui, ctx)
    local page = ui:page("World")
    local function insert(title, m)
        ctx:edit(title, function() m.Parent = workspace end)
    end
    page:section("Mountain pass", "Clear selection to start above camera focus, or select one Part for exact launch height and heading.")
    local seed = page:slider("Seed", 1, 999, 1, 13)
    local length, drop, showGrade
    local function updateGrade()
        if showGrade then
            local grade = drop:get() / (length:get() - 24)
            showGrade(string.format("%.1f%% grade after 24-stud launch. %s", grade*100,
                if grade > 0.35 then "Reduce drop or extend the pass to stay under 35%." else "Ready to draft."))
        end
    end
    length = page:slider("Length", 400, 960, 20, 640, updateGrade)
    drop = page:slider("Drop", 20, 200, 4, 104, updateGrade)
    showGrade = page:note("")
    updateGrade()
    local density = page:slider("Forest %", 0, 100, 5, 70)
    local fir
    local showFir = page:note("Forest art · built-in firs")
    page:row("Pin selected fir", function()
        ctx:assertEdit()
        local asset = selection()
        firTemplate(asset)
        fir = asset
        showFir("Forest art · " .. asset.Name .. ". Clear selection or select a launch marker.")
        game:GetService("Selection"):Set({})
    end, "Use built-in", function()
        fir = nil
        showFir("Forest art · built-in firs")
    end)
    local function publish(cf, points)
        for _, other in ipairs(workspace:GetChildren()) do
            if other:IsA("Model") and other:GetAttribute("W13TreeCount") and other.PrimaryPart then
                assert((other.PrimaryPart.Position - cf.Position).Magnitude > 80,
                    "A pass already starts here. Use a new marker or copy the guides 900 studs right.")
            end
        end
        local m = Build.pass(cf, points, seed:get(), density:get(), fir and firTemplate(fir))
        insert("Build mountain pass", m)
        selectAndFrame(m.Landscape.SledStart, cf, 22)
        ctx:status("Pass ready · " .. m:GetAttribute("W13TreeCount") .. " firs · SledStart selected")
    end
    page:button("Build mountain pass", function()
        ctx:assertEdit()
        publish(origin(drop:get()), Plan.gates(length:get(), drop:get(), seed:get()))
    end, "primary")
    page:section("Route editor", "Edit the draft with Studio’s Move tool. Keep gates 1 and 2 level. Building makes a new pass and leaves your source intact.")
    page:row("Draft route", function()
        ctx:assertEdit()
        local cf = origin(drop:get())
        local guides = Build.guides(nil, cf, Plan.gates(length:get(), drop:get(), seed:get()), true)
        insert("Draft pass", guides)
        selectAndFrame(guides, cf, 22)
        ctx:status("Move Gate03 and later. Select any gate to check the route.")
    end, "Check route", function()
        ctx:assertEdit()
        local _, points = readGuides()
        ctx:status(string.format("%d gates · %.0f studs · %.0f drop", #points, points[#points].d, -points[#points].y))
    end)
    local function reveal(visible)
        ctx:assertEdit()
        local guides = selectedGuides()
        local targets = {}
        for _, node in ipairs(guides:GetChildren()) do
            if node:IsA("BasePart") and node:GetAttribute("W13Order") then table.insert(targets, node) end
        end
        assert(#targets > 0, "No route gates found")
        ctx:edit("Route gate visibility", function()
            for _, node in ipairs(targets) do node.Transparency = visible and 0.35 or 1 end
        end)
        selectAndFrame(guides)
    end
    page:row("Show gates", function() reveal(true) end, "Hide gates", function() reveal(false) end)
    local offset = page:toggle("Copy 900 studs right", false)
    page:button("Build from selected guides", function()
        ctx:assertEdit()
        local cf, points = readGuides()
        if offset:get() then cf = cf*CFrame.new(900, 0, 0) end
        publish(cf, points)
    end)

    page:section("Scatter brush", "Stamps around camera focus. Use the same seed and view to reproduce a layout. Nearby tracks stay clear.")
    local custom = page:toggle("Use selected static art", false)
    local radius = page:slider("Radius", 12, 180, 2, 80)
    local count = page:slider("Max copies", 1, 100, 1, 24)
    local gap = page:slider("Spacing", 4, 36, 1, 12)
    local slope = page:slider("Slope limit °", 0, 60, 1, 26)
    page:button("Scatter on ground", function()
        ctx:assertEdit()
        local m, n = scatter(seed:get(), radius:get(), count:get(), gap:get(), slope:get(), custom:get())
        insert("Scatter art", m)
        selectAndFrame(m)
        ctx:status("Placed " .. n .. " of " .. count:get() .. " candidates")
    end)

    page:section("Native terrain", "Select a level marker at the base. Writes a 192 × 96 × 192 ridge above it, rounded to the voxel grid. Requires empty terrain.")
    page:button("Sculpt snow ridge", function()
        ctx:assertEdit()
        terrainPatch(ctx, seed:get())
        ctx:status("Snow ridge created in Terrain")
    end)
    page:section("Castle interiors", "Select a Part for the entrance or use camera focus. The exit stays selected for the next room.")
    local kind = page:choice("Module", {"Cell block", "Theatre", "Sump"}, "Cell block")
    page:button("Attach room", function()
        ctx:assertEdit()
        local cf = origin(nil)
        local m = Build.room(cf, kind:get())
        insert("Attach " .. kind:get(), m)
        selectAndFrame(m.Exit, cf, -2)
        ctx:status(kind:get() .. " attached · Exit selected")
    end)
end

return World
