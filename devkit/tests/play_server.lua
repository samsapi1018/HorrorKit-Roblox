-- Exercise the unmodified server and sled modules with two modelled clients.
-- The test owns fake clock, characters and collisions. No physics solver here.
return function(import)
    import("helpers/scene").install()
    local function signal()
        local event = { links = {} }
        function event:Connect(fn)
            local connection = { fn = fn }
            function connection:Disconnect() self.fn = nil end
            table.insert(self.links, connection)
            return connection
        end
        function event:Fire(...)
            for _, link in ipairs(self.links) do if link.fn then link.fn(...) end end
        end
        return event
    end
    local new = Instance.new
    Instance.new = function(class, parent)
        local obj = new(class, parent)
        if obj:IsA("BasePart") then
            obj.Transparency, obj.CanCollide, obj.CanQuery = 0, true, true
        end
        if class == "BindableEvent" then
            obj.Event = signal()
            function obj:Fire(...) self.Event:Fire(...) end
        elseif class == "ProximityPrompt" then
            obj.Triggered = signal()
        elseif class == "RemoteEvent" then
            obj.OnServerEvent = signal()
        elseif class == "VehicleSeat" then
            obj.AssemblyMass, obj.AssemblyLinearVelocity = 5, Vector3.zero
            function obj:GetConnectedParts() return {} end
            function obj:CanSetNetworkOwnership() return true end
            function obj:SetNetworkOwner(p) assert(p == nil) end
            function obj:SetNetworkOwnershipAuto() end
        end
        return obj
    end
    local pending, clock = {}, 0
    os = {clock = function() return clock end}
    task = {
        spawn = function(fn, ...) fn(...) end,
        defer = function(fn) fn() end,
        delay = function(n, fn)
            table.insert(pending, {at=clock+n, co=coroutine.create(fn)})
        end,
        wait = function(n) coroutine.yield(n or 0.02) end,
    }
    local function advance(dt)
        clock += dt
        for i = #pending, 1, -1 do
            local job = pending[i]
            if job.at <= clock then
                local ok, lag = coroutine.resume(job.co)
                assert(ok, lag)
                if lag then job.at = clock+lag else table.remove(pending,i) end
            end
        end
    end
    workspace = Instance.new("Workspace")
    local wall
    function workspace:Raycast() if wall then return {Instance=wall} end end
    RaycastParams = {new = function() return {} end}
    local collection = {}
    function collection:GetTagged(tag)
        local found = {}
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:HasTag(tag) then table.insert(found,obj) end
        end
        return found
    end
    local users = {PlayerAdded=signal(), PlayerRemoving=signal(), roster={}}
    function users:GetPlayers() return self.roster end
    function users:GetPlayerFromCharacter(model)
        for _, p in ipairs(self.roster) do if p.Character == model then return p end end
    end
    local kit = Instance.new("Folder")
    function kit:WaitForChild(name) return "runtime/"..name end
    local storage = {WaitForChild=function() return kit end}
    local update = signal()
    local services = {Players=users, CollectionService=collection, ReplicatedStorage=storage,
        RunService={PreSimulation=update}}
    game = {GetService=function(_, name) return assert(services[name], name) end}
    local function respawn(p)
        local model = Instance.new("Model",workspace)
        function model:WaitForChild(name) return self:FindFirstChild(name) end
        function model:FindFirstChildOfClass(name) return self:FindFirstChild(name) end
        local root = Instance.new("Part",model)
        root.Name = "HumanoidRootPart"
        function model:PivotTo(cf) root.CFrame = cf end
        local h = Instance.new("Humanoid",model)
        h.Health, h.MaxHealth, h.Died = 100, 100, signal()
        p.Character = model
        p.CharacterAdded:Fire(model)
        return h
    end
    local function join()
        local p = Instance.new("Player")
        p.CharacterAdded = signal()
        respawn(p)
        table.insert(users.roster,p)
        users.PlayerAdded:Fire(p)
        return p
    end
    local function die(p)
        local h = p.Character.Humanoid
        h.Health = 0
        h.Died:Fire()
        return h
    end
    local function move(p, part) p.Character.HumanoidRootPart.CFrame = part.CFrame end
    local function use(p,part)
        advance(0.45)
        move(p,part)
        part.W13Use.Triggered:Fire(p)
    end
    local function attr(name) return workspace:GetAttribute("W13"..name) end
    local Play = import("plugin/Play")
    local station = Play.demo(CFrame.identity)
    station.Outpost:SetAttribute("W13Start",false)
    station.Parent = workspace
    local function zone(x, kind, id, source)
        local part = Instance.new("Part",workspace)
        part.CFrame = CFrame.new(x,0,0)
        part.Size = Vector3.new(5,5,5)
        part.Anchored = true
        part:AddTag("W13Action")
        part:SetAttribute("W13Kind",kind)
        part:SetAttribute("W13Id",id)
        part:SetAttribute("W13From",source)
        return part
    end
    local camp = zone(120,"Checkpoint","Camp","Camp")
    camp:SetAttribute("W13Start",true)
    local cells = zone(80,"Checkpoint","Cells","Cells")
    local crash = zone(100,"Crash","Cells","Camp")
    local skip = zone(115,"Exit","Cells","Camp")
    local transfer = zone(75,"Exit","Outpost","Cells")
    local sled = Play.sled(camp.CFrame)
    sled.Parent = workspace
    local seat = sled.Pilot
    local p1 = join()
    local server = import("runtime/PlayServer")
    local count = 0
    server.Actions.Event:Connect(function(_,_,kind) if kind == "Crash" then count += 1 end end)
    local stop = server.start()
    local p2, spare = join(), join()
    assert(attr("Chapter") == "Camp" and attr("Lives") == 5)
    assert(p1:GetAttribute("W13Slot") == 1 and p2:GetAttribute("W13Slot") == 2)
    assert(not spare:GetAttribute("W13Slot"))
    use(spare,skip)
    use(p2,transfer)
    use(p1,station.Outpost)
    use(p2,cells)
    assert(attr("Chapter") == "Camp")
    seat.CFrame = crash.CFrame
    update:Fire(1/60)
    assert(count == 0)
    seat.Occupant = p1.Character.Humanoid
    update:Fire(1/60)
    assert(count == 1 and attr("Chapter") == "Cells" and attr("Lives") == 5)
    seat.Occupant = nil
    update:Fire(1/60)
    seat.Occupant, seat.CFrame = p2.Character.Humanoid, crash.CFrame
    update:Fire(1/60)
    assert(count == 1)
    seat.Occupant = nil
    use(p1,skip)
    use(p2,transfer)
    assert(attr("Chapter") == "Outpost")
    use(p1,station.Gate)
    assert(attr("Chapter") == "Outpost")
    local fuse = station["Relay fuse"]
    local door = station["Service gate"]
    advance(1)
    move(p1,camp)
    fuse.W13Use.Triggered:Fire(p1)
    wall = door
    use(p2,fuse)
    wall = nil
    assert(fuse.Transparency == 0)
    use(p1,fuse)
    use(p2,fuse)
    assert(attr("Objectives") == "Relay  1/4")
    use(p1,station.Outpost)
    local function power()
        for _, obj in ipairs(station:GetChildren()) do
            if obj.Name == "Relay fuse" and obj ~= fuse then use(p2,obj) end
        end
        use(p1,station["Supply case"])
        use(p2,station.Breaker)
        use(p1,door)
        assert(not door.CanCollide and attr("Objectives") == "Relay  ON")
    end
    power()
    use(p1,station.Evacuation)
    assert(attr("Phase") == "Running")
    local stale = die(p1)
    die(p2)
    assert(attr("Lives") == 4 and attr("Phase") == "Retry")
    advance(2)
    respawn(p1)
    advance(0.5)
    assert(attr("Phase") == "Retry")
    respawn(p2)
    advance(0.5)
    assert(attr("Phase") == "Running" and attr("Lives") == 4)
    assert(door.CanCollide and fuse.Transparency == 1 and attr("Objectives") == "Relay  1/4")
    assert(p1.Character.HumanoidRootPart.Position.X == -2.5 and p2.Character.HumanoidRootPart.Position.X == 2.5)
    stale.Died:Fire()
    assert(attr("Lives") == 4)
    power()
    use(p2,station.Gate)
    assert(attr("Chapter") == "Gate")
    -- The terminal state blocks even a legitimate survivor standing at a powered exit.
    for lives = 3, 1, -1 do
        die(p1)
        respawn(p1)
        advance(2)
        assert(attr("Lives") == lives and attr("Phase") == "Running" and not door.CanCollide)
    end
    die(p1)
    use(p2,station.Evacuation)
    use(p2,skip)
    assert(attr("Lives") == 0 and attr("Phase") == "Out" and attr("Chapter") == "Gate")
    respawn(p1)
    server:Restart()
    use(p2,skip)
    assert(attr("Chapter") == "Cells" and attr("Lives") == 5)
    server:Fail()
    server:Restart()
    advance(2)
    assert(attr("Phase") == "Running" and attr("Lives") == 5 and attr("Chapter") == "Camp")
    local restarted=0
    server.Restarted.Event:Connect(function() restarted+=1 end)
    server:Restart()
    assert(restarted==1 and attr("Phase")=="Running")
    local old = skip.W13Use.Triggered
    stop()
    assert(not attr("Chapter") and not p1:GetAttribute("W13Slot") and not skip:FindFirstChild("W13Use"))
    old:Fire(p1)
    die(p2)
    assert(not attr("Lives") and not kit:FindFirstChild("W13DriveInput"))
end
