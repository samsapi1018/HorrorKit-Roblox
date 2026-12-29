--!nonstrict
local Server = {}

-- One positional, non-looping sound from the closest matching authored emitter.
function Server.cue(position, name)
    local closest, best = nil, 120
    for _, sound in ipairs(game:GetService("CollectionService"):GetTagged("W13Sound")) do
        if sound.Name == name and sound:IsA("Sound") and not sound.Looped and sound:IsDescendantOf(workspace) then
            local host = sound.Parent
            local p = if host:IsA("Attachment") then host.WorldPosition elseif host:IsA("BasePart") then host.Position else nil
            if p then
                local distance = (p - position).Magnitude
                if distance <= math.min(best, sound.RollOffMaxDistance) then
                    closest, best = sound, distance
                end
            end
        end
    end
    if closest then
        closest:Stop()
        closest:Play()
    end
    return closest
end

function Server.start()
    local kit = assert(game:GetService("ReplicatedStorage"):WaitForChild("Ward13Kit", 15), "Missing Ward13Kit")
    local motion = require(assert(kit:WaitForChild("LookMotion", 15), "Missing LookMotion"))
    local tags = game:GetService("CollectionService")
    local bound = {}
    local function unbind(rig)
        if bound[rig] then bound[rig]() bound[rig] = nil end
    end
    local function bind(rig)
        if not rig:IsA("Model") or bound[rig] then return end
        local stop, changed
        local function mount()
            if changed then changed:Disconnect() changed = nil end
            if stop then stop() stop = nil end
            if not rig:IsDescendantOf(workspace) then return end
            local ok, set, destroy = pcall(motion.bind, rig)
            if not ok then warn("[W13] Animation setup", set) return end
            stop = destroy
            local function update()
                local state = rig:GetAttribute("HorrorKitState")
                local played, err = pcall(set, if type(state) == "string" then state else "Idle")
                if not played then warn("[W13] Animation playback", err) end
            end
            changed = rig:GetAttributeChangedSignal("HorrorKitState"):Connect(update)
            update()
        end
        local ancestry = rig.AncestryChanged:Connect(mount)
        bound[rig] = function()
            ancestry:Disconnect()
            if changed then changed:Disconnect() end
            if stop then stop() end
        end
        mount()
    end
    local add = tags:GetInstanceAddedSignal("W13Rig"):Connect(bind)
    local remove = tags:GetInstanceRemovedSignal("W13Rig"):Connect(unbind)
    for _, rig in ipairs(tags:GetTagged("W13Rig")) do bind(rig) end
    return function()
        add:Disconnect()
        remove:Disconnect()
        for rig in pairs(bound) do unbind(rig) end
    end
end

return Server
