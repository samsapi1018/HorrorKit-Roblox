-- Run alone in Studio Play on a blank Baseplate. See tests/README.md.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local kit = game:GetService("ServerScriptService"):WaitForChild("HorrorKit")
local Runtime = require(kit.EncounterRuntime)
local TacticalBrain = require(kit.TacticalBrain)
assert(require(kit.EnemyBrain) == TacticalBrain, "EnemyBrain should use the tactical controller")

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local character = player.Character or player.CharacterAdded:Wait()
local root = assert(character:WaitForChild("HumanoidRootPart", 10))
local humanoid = assert(character:WaitForChild("Humanoid", 10))
local deadline = os.clock() + 20
repeat task.wait(0.2) until (not character:FindFirstChildOfClass("ForceField")
    and humanoid.FloorMaterial ~= Enum.Material.Air) or os.clock() >= deadline

assert(#Players:GetPlayers() == 1 and player.Character == character, "Use single-player Play")
assert(not character:FindFirstChildOfClass("ForceField"), "Wait for spawn protection to end")
local initial = humanoid.Health
assert(initial > 2, "Start with a healthy character")

local runtime = Runtime.new()
local rig = Instance.new("Model")
local barrier = Instance.new("Part")
local function run()
    local origin = root.Position + Vector3.new(0, 0, 3.75)
    local part = Instance.new("Part")
    part.Name = "HumanoidRootPart"
    part.Anchored, part.CanCollide = true, false
    part.CFrame = CFrame.lookAt(origin, root.Position)
    part.Parent = rig
    local h = Instance.new("Humanoid")
    h.RequiresNeck = false
    h.Parent = rig
    rig.Name, rig.Parent = "ListenerTest", workspace
    local brain = runtime:AddEnemy(rig, { Blind = true, Windup = 0, Damage = 1 })
    brain:Step()
    assert(brain.state == "Idle" and humanoid.Health == initial, "Detected a silent player")

    barrier.Anchored, barrier.CanCollide, barrier.CanQuery = true, false, true
    barrier.Size = Vector3.new(8, 8, 0.25)
    barrier.Position = origin - Vector3.new(0, 0, 0.75)
    barrier.Parent = workspace
    runtime.bus:Emit(root.Position, 30, character)
    brain:Step()
    assert(humanoid.Health == initial, "Damaged a player through a barrier")
    barrier:Destroy()

    runtime.bus:Emit(root.Position, 30, player)
    brain:Step()
    assert(brain.state == "Attack" and humanoid.Health == initial - 1, "Expected a single hit")
    brain:Step()
    assert(humanoid.Health == initial - 1, "Cooldown failed")
    brain:Stun(1)
    assert(rig:GetAttribute("HorrorKitState") == "Stunned", "Stun failed")
    assert(runtime:RemoveEnemy(rig) and not runtime.enemies[rig], "Rig cleanup failed")
end

local ok, err = pcall(run)
runtime:Destroy()
barrier:Destroy()
rig:Destroy()
if humanoid.Parent and humanoid.Health > 0 then humanoid.Health = initial end
assert(ok, err)
print("HorrorKit enemy smoke test passed")
