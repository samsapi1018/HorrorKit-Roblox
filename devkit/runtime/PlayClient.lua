-- Sends two normalized controls only. No targeting, teleport or inventory API.
local Client = {}

function Client.start()
    local localPlayer = game:GetService("Players").LocalPlayer
    local links, gui, line, detail, tip, control = {}, nil, nil, nil, nil, nil
    local function connect(signal, callback)
        table.insert(links, signal:Connect(callback))
    end

    local function display()
        if not localPlayer:GetAttribute("W13Slot") then
            if gui then gui.Enabled = false end
            return
        end
        if not gui then
            gui = Instance.new("ScreenGui")
            gui.Name = "W13Run"
            gui.ResetOnSpawn = false
            local function label(name, offset, color)
                local box = Instance.new("TextLabel")
                box.Name = name
                box.AnchorPoint = Vector2.new(0.5, 0)
                box.Position = UDim2.new(0.5, 0, 0, offset)
                box.Size = UDim2.new(0.82, 0, 0, 21)
                box.BackgroundTransparency = 1
                box.TextStrokeTransparency = 0.4
                box.TextColor3 = color
                box.Font = Enum.Font.GothamMedium
                box.TextSize = 14
                box.Text = ""
                box.TextTruncate = Enum.TextTruncate.AtEnd
                box.Parent = gui
                return box
            end
            line = label("Run", 8, Color3.fromRGB(189, 238, 239))
            detail = label("Bag", 29, Color3.fromRGB(228, 236, 241))
            tip = label("Cue", 54, Color3.fromRGB(255, 221, 162))
            gui.Parent = localPlayer:WaitForChild("PlayerGui")
        end
        gui.Enabled = true
        local phase = workspace:GetAttribute("W13Phase") or ""
        local lives = workspace:GetAttribute("W13Lives") or 0
        local ending = { Retry = "Regrouping", Out = "Run over", Complete = "Escaped" }
        line.Text = ("%s    /    %s"):format(workspace:GetAttribute("W13Chapter") or "",
            ending[phase] or (lives == 1 and "1 life" or lives .. " lives"))
        detail.Text = workspace:GetAttribute("W13Objectives") or ""
    end
    for _, attr in ipairs({ "W13Chapter", "W13Phase", "W13Lives", "W13Objectives" }) do
        connect(workspace:GetAttributeChangedSignal(attr), display)
    end
    connect(localPlayer:GetAttributeChangedSignal("W13Slot"), display)
    connect(localPlayer:GetAttributeChangedSignal("W13MessageSerial"), function()
        local ticket = localPlayer:GetAttribute("W13MessageSerial")
        if not tip then return end
        tip.Text = localPlayer:GetAttribute("W13Message") or ""
        task.delay(3, function()
            if tip and ticket == localPlayer:GetAttribute("W13MessageSerial") then tip.Text = "" end
        end)
    end)
    display()

    local kit = script.Parent
    local function bind(remote)
        if remote.Name ~= "W13DriveInput" or not remote:IsA("RemoteEvent") then return end
        if control then control:Disconnect() end
        local last = -1
        control = game:GetService("RunService").Heartbeat:Connect(function()
            local now = os.clock()
            if now - last < 1/18 then return end
            last = now
            local avatar = localPlayer.Character
            local h = avatar and avatar:FindFirstChildOfClass("Humanoid")
            local seat = h and h.SeatPart
            if seat and seat:IsA("VehicleSeat") and seat:HasTag("W13Sled") then
                remote:FireServer(seat.ThrottleFloat, seat.SteerFloat)
            end
        end)
    end
    connect(kit.ChildAdded, bind)
    connect(kit.ChildRemoved, function(child)
        if child.Name == "W13DriveInput" and control then control:Disconnect() control = nil end
    end)
    for _, child in ipairs(kit:GetChildren()) do bind(child) end
    return function()
        if control then control:Disconnect() end
        for _, link in ipairs(links) do link:Disconnect() end
        if gui then gui:Destroy() tip = nil end
    end
end

return Client
