-- One server, one two-player party. The first slot supports solo Studio tests.
local Players = game:GetService("Players")
local Collection = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local State = require(RS:WaitForChild("Ward13Kit"):WaitForChild("PlayState"))
local Sled = require(script.Parent.PlaySledServer)
local Play = { Actions = Instance.new("BindableEvent"), Restarted = Instance.new("BindableEvent") }
local active
local inactive = "Build a course with a start checkpoint first."
local prompts = { Checkpoint = "Save", Fuse = "Take", Search = "Search",
    Door = "Open", Exit = "Continue", Circuit = "Install fuses" }
local attributes = { "W13Chapter", "W13Phase", "W13Lives", "W13Objectives", "W13Checkpoints" }

local function tagged(name)
    local entries = {}
    for _, part in ipairs(Collection:GetTagged(name)) do
        if part:IsA("BasePart") and part:IsDescendantOf(workspace) then table.insert(entries, part) end
    end
    return entries
end

local function serial(player, name)
    player:SetAttribute(name, (tonumber(player:GetAttribute(name)) or 0) + 1)
end

local function notify(player, text)
    player:SetAttribute("W13Message", text)
    serial(player, "W13MessageSerial")
end

local function render(a, used, running)
    local part = a.part
    if not part.Parent then return end
    a.prompt.Enabled = running and not used
    if a.kind == "Door" or a.kind == "Fuse" then
        part.Transparency = used and 1 or a.alpha
        part.CanCollide = not used and a.collide
        part.CanQuery = not used and a.query
    elseif a.kind == "Circuit" then
        part.Color = used and Color3.fromRGB(95, 255, 183) or a.color
        part.Material = used and Enum.Material.Neon or a.material
    end
end

local function sync(run)
    local s = run.state
    workspace:SetAttribute("W13Lives", s.lives)
    workspace:SetAttribute("W13Chapter", s.chapter)
    workspace:SetAttribute("W13Objectives", s:objectives())
    workspace:SetAttribute("W13Phase", s.phase)
    for _, a in ipairs(run.actions) do
        if a.prompt then render(a, s.used[a] == true, s.phase == "Running") end
    end
end

local function rig(player)
    local model = player.Character
    if not model or not model:IsDescendantOf(workspace) then return end
    local h = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if h and h.Health > 0 and root then return model, h, root end
end

local function place(run, player, heal)
    local slot = run.party[player]
    local model, h, root = rig(player)
    if not model or not slot then return end
    local checkpoint = run.state.checkpoints[run.state.chapter].part
    local target = checkpoint.CFrame * CFrame.new(slot.index == 1 and -2.5 or 2.5, checkpoint.Size.Y/2 + 3.6, 0)
    local spawn = checkpoint:FindFirstChild("W13Spawn" .. slot.index)
    if spawn and spawn:IsA("Attachment") then target = spawn.WorldCFrame end
    local seat = h.SeatPart
    h.Sit = false
    if heal then h.Health = h.MaxHealth end
    slot.warp = (slot.warp or 0) + 1
    local ticket = slot.warp
    task.spawn(function()
        -- Let Roblox release the SeatWeld before moving a character.
        for _ = 1, 15 do
            if not h.SeatPart and not (seat and seat:FindFirstChild("SeatWeld")) then break end
            task.wait()
        end
        if active ~= run or run.party[player] ~= slot or slot.warp ~= ticket
            or player.Character ~= model or not root.Parent or h.Health <= 0 or h.SeatPart then return end
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        model:PivotTo(target)
    end)
end

local function warp(run, heal)
    run.resetSleds()
    for player in pairs(run.party) do place(run, player, heal) end
end

function Play:Inspect()
    if not active then return inactive end
    local s = active.state
    return ("%s  •  %s  •  %d lives  •  %s"):format(s.phase, s.chapter, s.lives, s:objectives())
end

function Play:SetCheckpoint(id)
    local run = active
    if not run then return inactive end
    if not run.state.checkpoints[id] then return "Unknown checkpoint" end
    if not run.state:save(id) then return "Restart the run first" end
    sync(run)
    warp(run, true)
    return self:Inspect()
end

function Play:Restart()
    local run = active
    if not run then return inactive end
    run.generation = run.generation + 1
    run.state:restart()
    sync(run)
    -- Running → Running leaves the phase attribute unchanged.
    Play.Restarted:Fire()
    warp(run, true)
    return self:Inspect()
end

function Play:Fail()
    local run = active
    if not run then return inactive end
    if not run.state:fail() then return self:Inspect() end
    sync(run)
    run.resetSleds()
    local generation = run.generation
    if run.state.phase == "Retry" then
        task.delay(1.5, function()
            -- Died may arrive from both avatars. Re-arm only after both
            -- have respawned, otherwise one wipe costs more than one life.
            while active == run and generation == run.generation do
                local ready = true
                for p in pairs(run.party) do
                    if not rig(p) then ready = false break end
                end
                if ready then
                    if run.state:resume() then
                        sync(run)
                        warp(run, true)
                    end
                    return
                end
                task.wait(0.2)
            end
        end)
    end
    return self:Inspect()
end

local function join(run, p)
    if run.party[p] then return end
    local index = run.slots[1] and 2 or 1
    if run.slots[index] then return end
    local slot = { index = index, last = -1 }
    run.slots[index], run.party[p] = p, slot
    p:SetAttribute("W13Slot", index)
    local function spawned(model)
        local h = model:WaitForChild("Humanoid", 10)
        if not h or not model:WaitForChild("HumanoidRootPart", 10) then return end
        if active ~= run or p.Character ~= model or run.party[p] ~= slot then return end
        if slot.death then slot.death:Disconnect() end
        slot.death = h.Died:Connect(function()
            if active == run and run.party[p] == slot and p.Character == model then
                Play:Fail()
            end
        end)
        -- CharacterAdded can precede the avatar being parented to Workspace.
        -- Let Roblox finish applying the SpawnLocation transform first.
        task.defer(function()
            for _ = 1, 50 do
                if active ~= run or p.Character ~= model or run.party[p] ~= slot then return end
                if rig(p) then
                    if run.state.phase == "Running" then place(run, p, false) end
                    return
                end
                task.wait(0.1)
            end
        end)
    end
    slot.spawn = p.CharacterAdded:Connect(spawned)
    if p.Character then task.spawn(spawned, p.Character) end
end

local function leave(run, p)
    local slot = run.party[p]
    if not slot then return end
    slot.spawn:Disconnect()
    if slot.death then slot.death:Disconnect() end
    run.slots[slot.index], run.party[p] = nil, nil
    p:SetAttribute("W13Slot", nil)
    p:SetAttribute("W13Message", nil)
    p:SetAttribute("W13MessageSerial", nil)
end

local function allowed(p, part)
    local model, h, root = rig(p)
    if not model or not part:IsDescendantOf(workspace) or not part.Anchored then return end
    if (part.Position - root.Position).Magnitude > 10 then return end
    local origin = model:FindFirstChild("Head") or root
    local query = RaycastParams.new()
    query.FilterType = Enum.RaycastFilterType.Exclude
    query.FilterDescendantsInstances = { model }
    query.RespectCanCollide = true
    local hit = workspace:Raycast(origin.Position, part.Position - origin.Position, query)
    if not hit or hit.Instance == part then return h end
end

local function operate(run, a, p)
    local slot = run.party[p]
    if active ~= run or not slot or run.state.phase ~= "Running" then return false end
    local h
    if a.prompt then
        if not a.prompt.Enabled or os.clock() - slot.last < 0.32 then return false end
        slot.last = os.clock()
        h = allowed(p, a.part)
        if not h then return false end
        if a.kind == "Search" and a.loot == "Medkit" and h.Health >= h.MaxHealth then
            notify(p, "Already at full health")
            return false
        end
    end
    local ok, message = run.state:apply(a)
    if not ok then notify(p, message) return false end
    if a.kind == "Search" and a.loot == "Medkit" then
        h.Health = math.min(h.MaxHealth, h.Health + 40)
    elseif a.kind == "Search" and a.loot == "Battery" then
        serial(p, "W13BatterySerial")
    end
    sync(run)
    if a.kind == "Crash" or (a.kind == "Exit" and a.id ~= "") then warp(run, false) end
    for member in pairs(run.party) do
        notify(member, message)
        if State.validName(a.cue) then
            member:SetAttribute("W13Cue", a.cue)
            serial(member, "W13CueSerial")
        end
    end
    Play.Actions:Fire(p, a.part, a.kind, a.loot)
    return true
end

local function bind(run, a)
    local part = a.part
    if a.kind == "Crash" then table.insert(run.crashes, a) return end
    a.alpha, a.query, a.collide = part.Transparency, part.CanQuery, part.CanCollide
    a.material, a.color = part.Material, part.Color
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "W13Use"
    prompt.ActionText = prompts[a.kind]
    prompt.ObjectText = a.kind == "Checkpoint" and a.id or part.Name
    prompt.MaxActivationDistance = 9
    prompt.HoldDuration = a.kind == "Search" and 0.7 or 0.18
    prompt.RequiresLineOfSight = false -- camera may be behind the driver. Server checks from character.
    a.prompt = prompt
    prompt.Triggered:Connect(function(p) operate(run, a, p) end)
    prompt.Parent = part
end

function Play.start()
    assert(not active, "Party controller already active")
    local actions = {}
    for _, part in ipairs(tagged("W13Action")) do
        assert(part.Anchored, "Anchor action part " .. part.Name)
        table.insert(actions, State.read(part))
    end
    local run = { party = {}, slots = {}, actions = actions, crashes = {}, generation = 0 }
    if #actions > 0 then run.state = State.new(actions) end
    local function checkCrash(player, point)
        if not run.state or run.state.phase ~= "Running" or not run.party[player] or not rig(player) then return false end
        for _, a in ipairs(run.crashes) do
            local size = a.part.Size / 2
            local v = a.part.CFrame:PointToObjectSpace(point)
            local source = a.from ~= "" and a.from or run.state.start
            if source == run.state.chapter and not run.state.used[a] and a.part:IsDescendantOf(workspace)
                and math.abs(v.X) <= size.X and math.abs(v.Y) <= size.Y and math.abs(v.Z) <= size.Z then
                return operate(run, a, player)
            end
        end
        return false
    end
    local finish
    run.resetSleds, finish = Sled.start(tagged("W13Sled"), checkCrash)
    if not run.state then return finish end
    active = run
    local names, previous = {}, {}
    for _, key in ipairs(attributes) do previous[key] = workspace:GetAttribute(key) end
    for id in pairs(run.state.checkpoints) do table.insert(names, id) end
    table.sort(names)
    workspace:SetAttribute("W13Checkpoints", table.concat(names, ","))
    for _, a in ipairs(actions) do bind(run, a) end
    sync(run)
    local added = Players.PlayerAdded:Connect(function(p) join(run, p) end)
    local removed = Players.PlayerRemoving:Connect(function(p)
        leave(run, p)
        for _, other in ipairs(Players:GetPlayers()) do
            if other ~= p then join(run, other) end
        end
    end)
    for _, p in ipairs(Players:GetPlayers()) do join(run, p) end
    return function()
        if active ~= run then return end
        active = nil
        added:Disconnect()
        removed:Disconnect()
        for p in pairs(run.party) do leave(run, p) end
        for _, a in ipairs(actions) do
            if a.prompt then
                render(a, false, false)
                a.prompt:Destroy()
            end
        end
        for _, key in ipairs(attributes) do workspace:SetAttribute(key, previous[key]) end
        finish()
    end
end

return Play
