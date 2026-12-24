-- Place this LocalScript in StarterPlayerScripts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local Flashlight = require(ReplicatedStorage:WaitForChild("HorrorKit"):WaitForChild("Flashlight"))
local controller = Flashlight.new({Capacity = 30})
local gui = Instance.new("ScreenGui")
gui.Name = "HorrorKitDemo"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(240, 40)
label.Position = UDim2.fromOffset(16, 16)
label.BackgroundTransparency = 0.35
label.BackgroundColor3 = Color3.new(0,0,0)
label.TextColor3 = Color3.new(1,1,1)
label.TextSize = 16
label.Parent = gui
local function toggle(_, state)
 if state == Enum.UserInputState.Begin then controller:Toggle() end
 return Enum.ContextActionResult.Sink
end
local function recharge(_, state)
 if state == Enum.UserInputState.Begin then controller:Recharge(15) end
 return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("HorrorKitToggle", toggle, true, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
ContextActionService:SetTitle("HorrorKitToggle", "Torch")
ContextActionService:SetPosition("HorrorKitToggle", UDim2.fromScale(0.72, 0.55))
ContextActionService:BindAction("HorrorKitRecharge", recharge, true, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("HorrorKitRecharge", "Recharge")
ContextActionService:SetPosition("HorrorKitRecharge", UDim2.fromScale(0.72, 0.35))
local connection = RunService.RenderStepped:Connect(function()
 label.Text = string.format("Battery: %d%% | %s", math.floor(controller:GetBatteryFraction()*100), controller.enabled and "ON" or "OFF")
end)
script.Destroying:Connect(function()
 connection:Disconnect()
 ContextActionService:UnbindAction("HorrorKitToggle")
 ContextActionService:UnbindAction("HorrorKitRecharge")
 controller:Destroy()
 gui:Destroy()
end)
