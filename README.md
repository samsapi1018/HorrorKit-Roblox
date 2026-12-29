# HorrorKit-Roblox

Give Roblox enemies a reason to chase, and players a way to escape. A sighted hunter anticipates a runner's path, then searches the last place it saw them. A blind listener rushes toward a footstep. If the player slips away quietly, the listener stops at the sound.

HorrorKit is an MIT-licensed Luau toolkit. Combat, perception, pathfinding and encounter pacing run on the server. The [flashlight](docs/flashlight.md) is a separate client module.

**Development preview** · [Install](docs/director.md) · [Tune an enemy](docs/enemies.md) · [Run the tests](tests/README.md) · [Roadmap](ROADMAP.md)

## Add a listener

Install the [server modules](docs/director.md) in `ServerScriptService/HorrorKit`. Place a movable NPC rig named `Listener` in Workspace. Give it a Humanoid and a HumanoidRootPart. Add this Script to ServerScriptService.

```lua
local Runtime = require(script.Parent.HorrorKit.EncounterRuntime)
local runtime = Runtime.new({ QuietSpeed = 6 })

runtime:AddEnemy(workspace:WaitForChild("Listener"), {
    Blind = true,
    HearingRange = 65,
    Damage = 25,
    Windup = 0.45,
})

script.Destroying:Connect(function() runtime:Destroy() end)
runtime:Start()
```

Press **Play** and let spawn protection expire. Stand still behind the listener, then run past it. Watch the rig's `HorrorKitState` attribute. Try closing a door during an attack. A queryable barrier should block the hit.

For a tagged map, use the [server integration](examples/Ward13Integration.server.lua) in place of the snippet. Run one controller per rig.

## Ward 13 Studio DevKit

Try the [Studio test place](devkit/dist/Ward13Benchmark.rbxlx) or [install the local plugin](devkit/README.md). Ride a mountain pass, wake up in separate cells and restore power while a blind listener tracks noise. Press **F4** during a Studio test to see its last known position, route and response to footsteps.

The [DevKit](devkit/README.md) includes nine editor tabs, an optional runtime, a two-player checkpoint system and an offline installer. The generated place builds its scenery when you press **Play**. This preview still needs [engine and multiplayer verification](devkit/docs/testing.md).

## What ships

| Module | What it does |
| --- | --- |
| [EncounterRuntime](src/EncounterRuntime.lua) | Samples movement, tracks exposed players and manages NPC lifetimes |
| [TacticalBrain](src/TacticalBrain.lua) | Selects targets, investigates sounds, searches and rechecks melee hits |
| [Navigator](src/Navigator.lua) | Follows waypoints, handles jumps and retries blocked routes |
| [NoiseBus](src/NoiseBus.lua) | Shares bounded sound events with independent cursors for each listener |
| [Director](src/Director.lua) | Schedules weighted events through Build, Peak and Recovery |
| [Atmosphere](src/Atmosphere.lua) | Flickers tagged lights and restores their prior state |
| [Flashlight](src/Flashlight.lua) | Controls a local spotlight and battery |

Existing places can keep importing [EnemyBrain](src/EnemyBrain.lua). Install its [new dependencies](docs/enemies.md#upgrading) with it.

## Verification

Run `lua5.4 tests/run.lua` from the repository root. The suite executes the server modules with simulated Roblox services. Real physics, navigation meshes and multiplayer timing still need [Studio playtesting](tests/README.md#roblox-studio).

[Contributing](CONTRIBUTING.md) · [License](LICENSE) · [Example scripts](examples/README.md)

Independent project. No affiliation with Roblox Corporation.
