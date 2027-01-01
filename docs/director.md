# Install the server runtime

For a prebuilt example and visual editor, see the [Studio guide](studio.md).

## Manual setup

1. Create a Folder named `HorrorKit` in ServerScriptService.
2. Make one ModuleScript per file in the [server module list](../src/README.md), using the filename without `.lua`. Paste the matching source into each module. Keep them together in that folder.
3. Start with the [single-rig script](../README.md#add-a-listener) or the [tagged integration](../examples/Ward13Integration.server.lua). Put the chosen Script directly in ServerScriptService.
4. Use a rig with an unanchored assembly, Humanoid and HumanoidRootPart. Provide walkable ground and clearance for the rig. Press **Play** and check the server Output.

If you use Rojo, you can build a server folder instead of copying the modules. From the repository root run `rojo build HorrorKit.project.json -o HorrorKit.rbxmx`. Insert the resulting folder under ServerScriptService. The [project](../HorrorKit.project.json) includes only server modules. Add your own Script to start them.

## Tagged integration

When upgrading from an earlier checkout, add [EnemySettings](../src/EnemySettings.lua) alongside the other modules before updating the [tagged script](../examples/Ward13Integration.server.lua). The standalone brain and runtime still accept options directly.

Put the tags on objects in Workspace. The script supplies movement sounds and two encounter events. You supply the map and rigs.

| Tag | Object | Behavior |
| --- | --- | --- |
| `HKEnemy` | NPC Model | The hunter preset deals 70 damage. A boolean `Blind` set to true selects the listener preset with 25 damage. |
| `HKPatrol` | BasePart | Sighted rigs collect these positions when registered. |
| `HKLight` | Enabled Light | A Build event briefly dims and restores a selected light. |
| `HKScarePoint` | BasePart with optional Sound | A Peak event emits a distraction at this position. |

Make invisible marker parts anchored, non-colliding and non-queryable so they do not obscure vision. Set attributes and place patrol markers before registering rigs. Remove and reapply the enemy tag to pick up configuration changes. To assign a route per floor, put the same string attribute `HKPatrolGroup` on the hunter and its patrol markers, for example `Upper`. A missing or empty group on a hunter includes every marker. Listeners ignore patrol points. Grouping affects patrol only. A chase can cross floors.

### Rig attributes

The [settings table](../src/EnemySettings.lua) defines the available fields, defaults and editor bounds. The tagged integration reads numeric model attributes with an `HK` prefix, such as `HKDamage`, `HKHearingRange` and `HKSearchRadius`. Missing fields use the preset. Invalid fields fall back individually and produce a server warning. `Blind` remains an unprefixed boolean. These attributes affect the tagged integration. Custom calls to `AddEnemy` can pass `EnemySettings.read(model)` or supply their own [options](enemies.md).

## Runtime lifecycle

| Call | Effect |
| --- | --- |
| `Runtime.new(options)` | Creates a director and a shared noise bus. Pass director settings and an optional `QuietSpeed`. |
| `runtime:AddEnemy(model, options)` | Registers a rig once. Returns a [brain](enemies.md) that can be stunned. |
| `runtime:RemoveEnemy(model)` | Stops the rig and disposes its brain. Returns false if unregistered. |
| `runtime:RegisterEvent(event)` | Adds a uniquely named director event. |
| `runtime:Start()` | Runs a single loop, sampling about every 0.25 seconds. |
| `runtime:Stop()` | Clears movement samples, cues and active attacks. Preserves the director and registered rigs for restart. |
| `runtime:Destroy()` | Releases all registered brains and closes this runtime permanently. |

Dead or removed rigs leave the runtime on the next update. Call `RemoveEnemy` immediately when ownership changes. Custom event callbacks that yield should check `runtime.running` and handle their own cleanup.

## Encounter pacing

The director combines noise, low health, isolation and nearby enemy activity. Each exposed player counts once toward pressure, even if surrounded. Characters with a ForceField are excluded. On each tick the runtime samples these values before the brains decide their next moves. Read `runtime.director.phase` and `runtime.director.tension` for diagnostics. Direct calls to `runtime:Snapshot(dt)` also update footstep history, so reserve those for a custom loop.

Build lasts up to 25 seconds by default and can end early at high tension. Peak lasts up to 15 seconds and can end early under intense pressure. Recovery lasts at least 20 seconds and continues until pressure falls below 0.5. The director skips events in Recovery and when no eligible players are alive.

```lua
-- Register before runtime:Start(). marker is a BasePart in your map.
runtime:RegisterEvent({
    Id = "PipeKnock",
    Phase = "Build",
    Weight = 2,
    Cooldown = 30,
    MaxPressure = 0.5,
    CanRun = function(snapshot)
        return snapshot.Alive >= 1 and marker:IsDescendantOf(workspace)
    end,
    Run = function()
        runtime.bus:Emit(marker.Position, 45, marker)
    end,
})
```

`Id` and `Run` are required. Omit `Phase` for either active phase. Keep `CanRun` fast and synchronous. The director calls `Run(snapshot)` in a separate task. `EventInterval` sets the global gap (10 seconds), while `Cooldown` belongs to a single event (30 seconds). Selection uses positive weights, a pressure ceiling of 0.85 by default, sorted IDs and an optional `Seed`.

See [enemy tuning](enemies.md) and the [Studio checklist](../tests/README.md#roblox-studio).
