-- Course + vehicle workshop. Both model factories return detached models.
local Play = {}

local function block(parent, name, frame, size, rgb, material, className)
    local p = Instance.new(className or "Part")
    p.Name = name
    p.Size = size
    p.CFrame = frame
    p.Color = Color3.fromRGB(table.unpack(rgb))
    p.Material = material or Enum.Material.Metal
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Anchored = true
    p.Parent = parent
    return p
end

local function action(p, kind, circuit, id)
    p:SetAttribute("W13Kind", kind)
    p:SetAttribute("W13Circuit", circuit)
    p:SetAttribute("W13Id", id)
    p:AddTag("W13Action")
    return p
end

local function lamp(p, range, power, shadows)
    local l = Instance.new("PointLight")
    l.Color = p.Color
    l.Range = range
    l.Brightness = power
    l.Shadows = shadows or false
    l.Parent = p
end

function Play.demo(origin)
    local out = Instance.new("Model")
    out.Name = "Relay Station"
    local iron, slate, sand = {43,51,57}, {64,72,76}, {202,155,81}
    local moss, aqua, ice = {58,74,71}, {84,223,209}, {147,180,197}
    local M = Enum.Material
    local function tile(name, x, y, z, w, h, d, color, material)
        return block(out, name, origin * CFrame.new(x,y,z), Vector3.new(w,h,d), color, material)
    end
    tile("Foundation", 0,-1,0, 52,2,64, slate, M.Concrete)
    for _, sign in ipairs({ -1, 1 }) do
        local x = sign * 25.5
        tile("Outer wall", x,6,0, 1,12,64, moss, M.CorrodedMetal)
        tile("Retaining wall", 0,6,31.5*sign, 50,12,1, slate, M.Concrete)
        tile("Bulkhead", 14.5*sign,5,-12, 21,10,1, iron, M.DiamondPlate)
        tile("Guide stripe", 4*sign,5,-11.4, 0.4,10,0.2, sand)
        for z = -26, 26, 13 do
            tile("Rib", x-sign,6,z, 1,12,1, iron)
            local tube = tile("Ballast", x-sign*1.6,9,z, 0.25,0.27,4, ice, M.Neon)
            lamp(tube, 21, 1.2)
        end
        for z = -20, 20, 4 do
            local stripe = tile("Lane", sign*2,0.025,z, 0.15,0.05,2, sand)
            stripe.CanCollide = false
        end
    end
    for i, pos in ipairs({ {-19,18},{17,12},{-12,-3},{9,2} }) do
        local x, z = pos[1], pos[2]
        tile("Locker", x,1.3,z, 4.5,2.6,3, iron, M.DiamondPlate)
        tile("Lock band", x,2.5,z, 4.6,0.16,3.1, sand)
        if i == 4 then
            local search = action(tile("Supply case", x,2.84,z, 4.4,0.45,3, sand), "Search", "Relay")
            search:SetAttribute("W13Loot", "Fuse")
        else
            action(tile("Relay fuse", x,3,z, 0.6,0.8,1.35, aqua, M.Neon), "Fuse", "Relay")
        end
    end
    tile("Medical cabinet", -22,1.5,7, 2,3,3, ice)
    local aid = action(tile("First aid", -22,3.3,7, 2,0.6,3, {173,52,49}), "Search")
    aid:SetAttribute("W13Loot", "Medkit")
    action(tile("Service gate", 0,5,-12, 8,10,0.75, slate, M.DiamondPlate), "Door", "Relay")
    tile("Header", 0,11,-12, 50,2,1, slate, M.Concrete)
    local circuit = action(tile("Breaker", -6,3,-11, 2.6,3.5,1, {189,76,51}), "Circuit", "Relay")
    circuit:SetAttribute("W13Required", 4)
    local top = tile("Safety bar", 0,10,-11, 8,0.3,0.2, sand, M.Neon)
    lamp(top, 23, 2, true)
    local function pad(id, z)
        local p = action(tile(id, 0,0.1,z, 9,0.2,4, aqua, M.Foil), "Checkpoint", nil, id)
        lamp(tile("Marker", 0,0.25,z-2, 8,0.1,0.14, aqua, M.Neon), 13, 1.2)
        return p
    end
    local start = pad("Outpost", 24)
    start:SetAttribute("W13Start", true)
    pad("Gate", -17):SetAttribute("W13Circuit", "Relay")
    local exit = action(tile("Evacuation", 0,1,-27, 3,2,2, sand, M.Neon), "Exit", "Relay")
    lamp(exit, 17, 1.5)
    for _, part in ipairs(out:GetChildren()) do
        if part:HasTag("W13Action") then
            part:SetAttribute("W13From", part == exit and "Gate" or "Outpost")
        end
    end
    out.PrimaryPart = start
    return out
end

function Play.sled(origin, tune)
    local model = Instance.new("Model")
    model.Name = "Kestrel"
    local dark, blue, copper = {22,29,33}, {66,105,123}, {218,102,47}
    local M = Enum.Material
    local seat = block(model, "Pilot", origin * CFrame.new(0,2.15,0),
        Vector3.new(2.1,0.5,2.3), dark, M.Leather, "VehicleSeat")
    seat.HeadsUpDisplay = false
    seat.MaxSpeed = 0
    seat.TurnSpeed = 0
    seat.Torque = 0
    seat.RootPriority = 127
    seat:SetAttribute("W13Speed", tune and tune.speed or 68)
    seat:SetAttribute("W13Grip", tune and tune.grip or 5)
    seat:SetAttribute("W13Spring", tune and tune.spring or 90)
    seat:AddTag("W13Sled")
    model.PrimaryPart = seat
    local function piece(name, x,y,z, w,h,d, color, pitch, mat, solid)
        local cf = origin * CFrame.new(x,y,z) * CFrame.Angles(math.rad(pitch or 0),0,0)
        local p = block(model, name, cf, Vector3.new(w,h,d), color, mat)
        p.CanCollide = solid == true
        p.Massless = not solid
        p.Anchored = false
        local weld = Instance.new("WeldConstraint")
        weld.Part0 = seat
        weld.Part1 = p
        weld.Parent = p
        return p
    end
    piece("Tunnel", 0,1.47,0, 2.6,0.86,6, blue, 0, M.Metal, true)
    piece("Tread", 0,0.78,1.45, 1.85,1,3.65, dark, 0, M.DiamondPlate)
    piece("Cowl", 0,2.08,-2.13, 2.7,1.28,2, copper, -10)
    piece("Nose", 0,1.89,-3.48, 2.2,0.78,1.35, dark, -19)
    piece("Cargo", 0,2.25,2.3, 2.3,0.7,1.35, dark, 0, M.DiamondPlate)
    piece("Tail light", 0,2.2,3.02, 1.5,0.18,0.12, {255,70,49}, 0, M.Neon)
    piece("Column", 0,2.76,-1.54, 0.2,1.05,0.2, dark, 24)
    piece("Handlebar", 0,3.24,-1.31, 2.8,0.18,0.2, dark)
    local glass = piece("Windshield", 0,3.07,-1.99, 2.28,1,0.15, blue, 28, M.Glass)
    glass.Transparency = 0.5
    for _, sign in ipairs({ -1, 1 }) do
        local x = 1.55 * sign
        piece("Runner", x,0.26,-2, 0.46,0.22,4.4, dark)
        piece("Tip", x,0.43,-4.48, 0.46,0.2,0.86, copper, 28)
        piece("Strut", x,1.03,-2.4, 0.2,1.52,0.2, blue, 14)
        piece("Footrest", x,1,0, 0.75,0.14,2.65, dark, 0, M.DiamondPlate)
        local lens = piece("Beam", sign*0.62,2.1,-4.14, 0.63,0.3,0.18, {242,224,169}, -7, M.Neon)
        local headlight = Instance.new("SpotLight")
        headlight.Color = lens.Color
        headlight.Range = 58
        headlight.Angle = 58
        headlight.Brightness = 3.4
        headlight.Face = Enum.NormalId.Front
        headlight.Parent = lens
    end
    seat.Anchored = false
    return model
end

function Play.build(ui, ctx)
    local State = require(script.Parent.Parent.runtime.PlayState)
    local Drive = require(script.Parent.Parent.runtime.PlayDrive)
    local selection = game:GetService("Selection")
    local collection = game:GetService("CollectionService")
    local function choose()
        local picked = selection:Get()
        assert(#picked == 1 and picked[1]:IsA("BasePart") and picked[1]:IsDescendantOf(workspace),
            "Select one part in the 3D scene.")
        return picked[1]
    end
    local function location()
        if #selection:Get() == 0 then
            local cam = assert(workspace.CurrentCamera, "Open a viewport first.")
            local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1250)
            assert(hit, "Aim at the ground or select a marker first.")
            return CFrame.new(hit.Position)
        end
        local p = choose()
        local pos = p.Position + Vector3.new(0,p.Size.Y/2,0)
        local look = p.CFrame.LookVector * Vector3.new(1,0,1)
        if look.Magnitude < 0.01 then return CFrame.new(pos) end
        return CFrame.lookAt(pos, pos + look)
    end
    local function place(model)
        ctx:edit("Insert " .. model.Name, function() model.Parent = workspace end)
        selection:Set({ model })
        ctx:status(model.Name .. " placed. Install the runtime before Play.")
    end

    local page = ui:page("Gameplay")
    page:section("Relay station", "Test two players, shared lives and power restoration. Select a ground part or aim at empty ground.")
    page:button("Place test course", function()
        ctx:assertEdit()
        for _, p in ipairs(collection:GetTagged("W13Action")) do
            assert(not (p:IsDescendantOf(workspace) and p:GetAttribute("W13Start")),
                "There is already a start. Use a fresh place for this demo.")
        end
        place(Play.demo(location()))
    end, "primary")
    page:section("Bind an anchored part", "Use an ID for a checkpoint, or a destination ID for a crash or exit. A blank exit destination ends the run.")
    local kind = page:choice("Action", State.kinds, "Checkpoint")
    local id = page:input("Chapter ID", "Camp")
    local from = page:input("Required chapter", "")
    local needPower = page:toggle("Power-gated save", false)
    local start = page:toggle("Starting checkpoint", true)
    local circuit = page:input("Power circuit", "Relay")
    local required = page:slider("Fuses needed", 1,32,1,4)
    local loot = page:choice("Search reward", State.loot, "Fuse")
    local cue = page:input("Camera track", "")
    page:note("Leave Power circuit empty for a free door or exit. Use a clear, level space around each checkpoint.")
    local function apply()
        local part, k = choose(), kind:get()
        assert(part.Anchored, "Anchor the part before binding it.")
        local needsId = k == "Checkpoint" or k == "Crash" or k == "Exit"
        local needsPower = (k == "Checkpoint" and needPower:get()) or k == "Circuit" or k == "Fuse" or (k == "Search" and loot:get() == "Fuse")
        local group = needsPower or k == "Door" or k == "Exit"
        if needsId and not (k == "Exit" and id:get() == "") then
            assert(State.validName(id:get()), "Use a short chapter ID, e.g. Camp.")
        end
        if needsPower or (group and circuit:get() ~= "") then
            assert(State.validName(circuit:get()), "Use a short circuit ID, e.g. Relay.")
        end
        if from:get() ~= "" then assert(State.validName(from:get()), "Use a valid required chapter ID.") end
        if cue:get() ~= "" then assert(State.validName(cue:get()), "Use a short camera track name.") end
        ctx:edit("Bind " .. k, function()
            action(part, k, group and circuit:get() or nil, needsId and id:get() or nil)
            part:SetAttribute("W13From", from:get() ~= "" and from:get() or nil)
            part:SetAttribute("W13Start", k == "Checkpoint" and start:get() or nil)
            part:SetAttribute("W13Required", k == "Circuit" and required:get() or nil)
            part:SetAttribute("W13Loot", k == "Search" and loot:get() or nil)
            part:SetAttribute("W13Cue", cue:get() ~= "" and cue:get() or nil)
        end)
        ctx:status(part.Name .. " bound as " .. k)
    end
    local function unbind()
        local p = choose()
        assert(p:HasTag("W13Action"), "Choose a bound action to remove.")
        ctx:edit("Unbind action", function()
            p:RemoveTag("W13Action")
            for _, key in ipairs({ "Kind", "Id", "From", "Start", "Circuit", "Required", "Loot", "Cue" }) do
                p:SetAttribute("W13" .. key, nil)
            end
        end)
    end
    page:row("Bind selected", apply, "Unbind", unbind)
    local setAudit = page:note("Check this map before installing or testing.")
    page:button("Validate objectives", function()
        local list = {}
        for _, part in ipairs(collection:GetTagged("W13Action")) do
            if part:IsDescendantOf(workspace) then
                assert(part:IsA("BasePart") and part.Anchored, "Expected anchored part at " .. part:GetFullName())
                table.insert(list, State.read(part))
            end
        end
        local errors, _, _, initial = State.validate(list)
        if #errors > 0 then
            setAudit(table.concat(errors, "\n", 1, math.min(#errors, 5)))
            ctx:status(#errors .. " map issues found", true)
        elseif #list == 0 then
            setAudit("No checkpoint actions. Sled-only mode.")
        else
            setAudit(#list .. " actions validated. Start at " .. initial .. ". Check reachability in Play.")
        end
    end)
    page:section("Snowmobile workshop", "Select a SledStart marker. Use one vehicle per driver. Tune existing seats by selecting the VehicleSeat.")
    local speed = page:slider("Speed", 20,110,1,68)
    local grip = page:slider("Grip", 1,12,0.5,5)
    local spring = page:slider("Suspension", 45,145,5,90)
    local function readTune() return Drive.tune(speed:get(), grip:get(), spring:get()) end
    page:row("Add sled", function()
        ctx:assertEdit()
        place(Play.sled(location(), readTune()))
    end, "Apply tuning", function()
        local p, tune = choose(), readTune()
        assert(p:IsA("VehicleSeat") and p:HasTag("W13Sled"), "Select the Pilot seat in a generated sled.")
        ctx:edit("Tune sled", function()
            p:SetAttribute("W13Speed", tune.speed)
            p:SetAttribute("W13Grip", tune.grip)
            p:SetAttribute("W13Spring", tune.spring)
        end)
        ctx:status("Updated handling. Press Play to drive.")
    end)
end

return Play
