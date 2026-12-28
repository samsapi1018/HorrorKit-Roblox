-- Optional LocalScript template under the showcase Script. The server copies
-- it to each PlayerGui. The only client request is a toggle, never a speed.
local Actions = game:GetService("ContextActionService")
local player = game:GetService("Players").LocalPlayer
local arena = workspace:WaitForChild("HorrorKitShowcase")
local pace = arena:WaitForChild("TogglePace")
local rgb = Color3.fromRGB
local panel = Instance.new("Frame")
panel.Size, panel.Position = UDim2.new(0.87, 0, 0, 77), UDim2.fromOffset(16, 16)
panel.BackgroundColor3, panel.BackgroundTransparency = rgb(14, 18, 24), 0.12
panel.BorderSizePixel, panel.Parent = 0, script.Parent
local limit = Instance.new("UISizeConstraint")
limit.MaxSize, limit.Parent = Vector2.new(352, 77), panel
Instance.new("UICorner").Parent = panel

local function line(y, size, color)
    local label = Instance.new("TextLabel")
    label.Size, label.Position = UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, y)
    label.BackgroundTransparency, label.TextColor3 = 1, color
    label.TextXAlignment, label.Font, label.TextSize = Enum.TextXAlignment.Left, Enum.Font.GothamMedium, size
    label.Parent = panel
    return label
end
local goal = line(7, 16, rgb(255, 255, 255))
local mode = line(29, 13, rgb(108, 227, 194))
line(50, 12, rgb(204, 211, 222)).Text = "Red hunts by sight. Amber follows sound."

local function update()
    local left = arena:GetAttribute("FusesRemaining")
    local quiet = player:GetAttribute("HorrorKitQuiet")
    if player:GetAttribute("HorrorKitEscaped") then
        goal.Text = "Escaped  /  Circuit restored"
    elseif left == 0 then
        goal.Text = "Reach the green exit"
    else
        goal.Text = ("Collect amber fuses    %d / 3"):format(3 - left)
    end
    mode.Text = (quiet and "Quiet walk" or "Run") .. "     [Ctrl / L3]  Switch pace"
    Actions:SetTitle("HorrorKitPace", quiet and "Run" or "Quiet")
end
Actions:BindAction("HorrorKitPace", function(_, state)
    if state == Enum.UserInputState.Begin then pace:FireServer() end
    return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL3)
script.Destroying:Connect(function() Actions:UnbindAction("HorrorKitPace") end)
arena:GetAttributeChangedSignal("FusesRemaining"):Connect(update)
player:GetAttributeChangedSignal("HorrorKitQuiet"):Connect(update)
player:GetAttributeChangedSignal("HorrorKitEscaped"):Connect(update)
update()

-- Pose only the two sample rigs on this client. The server controls all
-- locomotion, contact checks and damage. No animation asset is required.
local simulation = game:GetService("RunService").PreSimulation
local function animate(name)
    local rig = arena:WaitForChild(name, 15)
    if not rig then return end
    local torso = rig:WaitForChild("Torso", 5)
    local root = rig:WaitForChild("HumanoidRootPart", 5)
    if not torso or not root then return end
    local leftLeg, rightLeg = torso:WaitForChild("Left Hip", 5), torso:WaitForChild("Right Hip", 5)
    local leftArm, rightArm = torso:WaitForChild("Left Shoulder", 5), torso:WaitForChild("Right Shoulder", 5)
    if not (leftLeg and rightLeg and leftArm and rightArm) then return end
    local phase, amount, reach = 0, 0, 0
    local connection
    connection = simulation:Connect(function(dt)
        if not root.Parent then connection:Disconnect() return end
        local v = root.AssemblyLinearVelocity
        local speed = math.min(24, math.sqrt(v.X * v.X + v.Z * v.Z))
        local blend = 1 - math.exp(-12 * dt)
        phase = phase + dt * speed * 0.9
        amount = amount + (math.min(speed / 12, 1) - amount) * blend
        local target = rig:GetAttribute("HorrorKitState") == "Attack" and 1.3 or 0
        reach = reach + (target - reach) * blend
        local swing = math.sin(phase) * amount * 0.65
        leftLeg.Transform = CFrame.Angles(swing, 0, 0)
        rightLeg.Transform = CFrame.Angles(-swing, 0, 0)
        leftArm.Transform = CFrame.Angles(reach - swing * 0.75, 0, 0)
        rightArm.Transform = CFrame.Angles(reach + swing * 0.75, 0, 0)
    end)
    script.Destroying:Connect(function() connection:Disconnect() end)
end
task.spawn(animate, "Stalker")
task.spawn(animate, "Listener")
