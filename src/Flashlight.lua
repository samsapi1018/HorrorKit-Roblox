--!strict
-- Client-side flashlight controller. Battery units are seconds of light.
local RunService = game:GetService("RunService")
local Flashlight = {}
Flashlight.__index = Flashlight

export type Config = {
 Capacity: number?, DrainRate: number?, Brightness: number?,
 Range: number?, Angle: number?, LowBatteryFraction: number?,
 Color: Color3?,
}

function Flashlight.new(config: Config?)
 local c = config or {}
 local self = setmetatable({}, Flashlight)
 self.capacity = math.max(1, c.Capacity or 120)
 self.battery = self.capacity
 self.drainRate = math.max(0, c.DrainRate or 1)
 self.brightness = math.max(0, c.Brightness or 3)
 self.threshold = math.clamp(c.LowBatteryFraction or 0.2, 0, 1)
 self.enabled = false
 self.destroyed = false
 self.elapsed = 0
 self.random = Random.new()
 self.nextFlicker = 0
 self.flickerUntil = 0
 local part = Instance.new("Part")
 part.Name = "HorrorKitFlashlight"
 part.Size = Vector3.new(0.1, 0.1, 0.1)
 part.Transparency = 1
 part.Anchored = true
 part.CanCollide = false
 part.CanTouch = false
 part.CanQuery = false
 part.CastShadow = false
 local light = Instance.new("SpotLight")
 light.Face = Enum.NormalId.Front
 light.Range = math.clamp(c.Range or 45, 0, 60)
 light.Angle = math.clamp(c.Angle or 65, 0, 180)
 light.Color = c.Color or Color3.fromRGB(205, 225, 255)
 light.Brightness = self.brightness
 light.Shadows = true
 light.Enabled = false
 light.Parent = part
 part.Parent = workspace
 self.part = part
 self.light = light
 self.connection = RunService.RenderStepped:Connect(function(dt)
  self:_step(dt)
 end)
 return self
end

function Flashlight:_step(dt: number)
 if self.destroyed then return end
 local camera = workspace.CurrentCamera
 if camera then self.part.CFrame = camera.CFrame end
 self.elapsed += dt
 if self.enabled then
  self.battery = math.max(0, self.battery - dt * self.drainRate)
  if self.battery == 0 then self.enabled = false end
 end
 local low = self.battery / self.capacity <= self.threshold
 if self.enabled and low and self.elapsed >= self.nextFlicker then
  self.flickerUntil = self.elapsed + self.random:NextNumber(0.04, 0.15)
  self.nextFlicker = self.elapsed + self.random:NextNumber(0.4, 1.5)
 end
 self.light.Enabled = camera ~= nil and self.enabled and not (low and self.elapsed < self.flickerUntil)
end

function Flashlight:SetEnabled(enabled: boolean): boolean
 if self.destroyed then return false end
 self.enabled = enabled and self.battery > 0
 if not self.enabled then self.light.Enabled = false end
 return self.enabled
end

function Flashlight:Toggle(): boolean
 return self:SetEnabled(not self.enabled)
end

function Flashlight:Recharge(amount: number): number
 if self.destroyed then return self.battery end
 if amount == amount and amount > 0 then
  self.battery = math.min(self.capacity, self.battery + amount)
 end
 return self.battery
end

function Flashlight:GetBatteryFraction(): number
 return self.battery / self.capacity
end

function Flashlight:Destroy()
 if self.destroyed then return end
 self.destroyed = true
 self.enabled = false
 self.connection:Disconnect()
 self.part:Destroy()
end

return Flashlight
