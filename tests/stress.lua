-- Optional lifecycle stress test. Counts resources, not engine performance.
package.path = "src/?.lua;" .. package.path
local world = require("tests.fakes")
local Runtime = require("EncounterRuntime")
local v = Vector3.new
world.reset()

local runtime = Runtime.new()
local enemies, players, ticks = 16, 4, 4096
for i = 1, players do world.player(i * 3) end
for i = 1, enemies do
    runtime:AddEnemy(world.rig(i - 8), {
        Blind = i % 2 == 0,
        PatrolPoints = { v(-10), v(10) },
    })
end
runtime:Start()

for tick = 1, ticks do
    for i, player in ipairs(world.players) do
        if player.Character.Humanoid.Health <= 0 then player.Character = world.rig(20) end
        player.Character.HumanoidRootPart.Position = v(((tick * (2 + i) + i * 5) % 64) - 32)
    end
    if tick % 13 == 0 then runtime.bus:Emit(v(0), 30) end
    world.delay = tick % 12 == 0 and 0.75 or 0.15
    world.noPath = tick % 7 == 0
    if tick % 127 == 0 then
        runtime:Stop()
        runtime:Start()
    end
    if tick % 47 == 0 then
        for _, brain in pairs(runtime.enemies) do brain:Stun(0.4) end
    end
    world.advance(0.25)
    assert(#runtime.bus.items <= 128, "Sound buffer exceeded its limit")
    assert(#world.pending <= enemies + 1, "Unexpected concurrent work")
end

runtime:Destroy()
world.advance(1)
assert(#world.paths > 0, "No paths exercised")
for _, path in ipairs(world.paths) do
    assert(path.destroyed and not path.Blocked.callback, "Leaked a path or a signal connection")
end
assert(#world.pending == 0, "Tasks survived shutdown")
print(("Passed %d ticks with %d enemies and %d players. Released %d paths."):format(
    ticks, enemies, players, #world.paths))
