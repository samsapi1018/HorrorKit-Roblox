# HorrorKit-Roblox

Give Roblox enemies a reason to chase, and players a way to escape. A sighted hunter anticipates a runner's path, then searches the last place it saw them. A blind listener rushes toward a footstep. If the player slips away quietly, the listener stops at the sound.

HorrorKit is an MIT-licensed Luau toolkit. Combat, perception, pathfinding and encounter pacing run on the server. The [flashlight](docs/flashlight.md) is a separate client module.

**Development preview** · [Studio setup](docs/studio.md) · [Manual install](docs/director.md) · [Tune an enemy](docs/enemies.md) · [Run the tests](tests/README.md) · [Roadmap](ROADMAP.md)

## Try it in Studio

1. Download [HorrorKitShowcase.rbxlx](examples/HorrorKitShowcase.rbxlx) with **Download raw file**, open it in Roblox Studio and press **Play**.
2. Run past the amber visor and press **Left Ctrl** to walk quietly. Watch the listener check your last footstep. Break sight with the red visor to see a directional search.
3. Collect the three amber fuses and reach the green exit. See [controls and multiplayer](examples/README.md).

To add enemies to your own place, install the [local Studio plugin](studio/HorrorKitStudio.rbxmx). Open **Enemy setup**, click **Install runtime**, then select a rig to edit its settings. [Setup and upgrade guide](docs/studio.md).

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
| [EnemySettings](src/EnemySettings.lua) | Shares hunter and listener settings between the editor and tagged rigs |
| [TacticalBrain](src/TacticalBrain.lua) | Selects targets, investigates sounds, searches and rechecks melee hits |
| [Navigator](src/Navigator.lua) | Follows waypoints, handles jumps and retries blocked routes |
| [NoiseBus](src/NoiseBus.lua) | Shares bounded sound events with independent cursors for each listener |
| [Director](src/Director.lua) | Schedules weighted events through Build, Peak and Recovery |
| [Atmosphere](src/Atmosphere.lua) | Flickers tagged lights and restores their prior state |
| [Flashlight](src/Flashlight.lua) | Controls a local spotlight and battery |

Existing places can keep importing [EnemyBrain](src/EnemyBrain.lua). Install its [new dependencies](docs/enemies.md#upgrading) with it.

## Verification

Run `python3 tools/check.py` from the repository root with Lua 5.4 and Python 3.9+. See the [test guide](tests/README.md) for individual checks. The suites exercise the server modules, Studio editor callbacks and arena with simulated services. Plugin loading, physics, navigation meshes and multiplayer timing still need [Studio playtesting](tests/README.md#roblox-studio).

[Contributing](CONTRIBUTING.md) · [License](LICENSE) · [Example scripts](examples/README.md)

Independent project. No affiliation with Roblox Corporation.
