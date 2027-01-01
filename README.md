# HorrorKit-Roblox

Give Roblox enemies a reason to chase, and players a way to escape. A sighted hunter anticipates a runner's path, then searches the last place it saw them. A blind listener rushes toward a footstep. If the player slips away quietly, the listener stops at the sound.

HorrorKit is an MIT-licensed Luau toolkit. Combat, perception, pathfinding and encounter pacing run on the server. The [flashlight](docs/flashlight.md) is a separate client module.

**Development preview** · [Studio setup](docs/studio.md) · [Manual install](docs/director.md) · [Tune an enemy](docs/enemies.md) · [Run the tests](tests/README.md) · [Roadmap](ROADMAP.md)

## Start with the Ward 13 DevKit

Open a place in Roblox Studio and press **Play**. Both scenes build at startup. For a ZIP with the plugin, places and source, choose **Code → Download ZIP** on this branch and extract the archive. Open `devkit/dist`.

| Download raw file | What to try |
| --- | --- |
| [Ward13ScareLab.rbxlx](devkit/dist/Ward13ScareLab.rbxlx) | Walk through the amber line, break two pillars at the center switch and decide whether to lure a blind enemy. **J** adjusts personal scares. **F4** opens the inspector. |
| [Ward13Benchmark.rbxlx](devkit/dist/Ward13Benchmark.rbxlx) | Drive the mountain pass or skip straight to the cells. Search the theatre and restore power with a partner. |
| [Ward13DevKit.rbxmx](devkit/dist/Ward13DevKit.rbxmx) | [Install the local Studio plugin](devkit/README.md#install-the-editor). Author enemies, dialogue, jumpscares, patrols, rooms and [linked level changes](devkit/docs/machines.md) across eleven tabs. |

These places include sudden effects. The [Studio test checklist](devkit/docs/testing.md) covers manual verification, accessibility settings and two-client tests.

## Try the smaller AI example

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

Run the [DevKit checks](devkit/README.md#build-and-test) and `python3 tools/check.py` from the repository root with Lua 5.4 and Python 3.9+. See the [test guide](tests/README.md) for individual checks. The suites exercise the server modules, Studio editor callbacks and arena with simulated services. Plugin loading, physics, navigation meshes and multiplayer timing still need [Studio playtesting](tests/README.md#roblox-studio).

[Contributing](CONTRIBUTING.md) · [License](LICENSE) · [Example scripts](examples/README.md)

Independent project. No affiliation with Roblox Corporation.
