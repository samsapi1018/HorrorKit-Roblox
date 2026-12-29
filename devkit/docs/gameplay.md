# Gameplay workshop

Use **Gameplay** in the dock widget. Start in a new place or a copy. The authoring actions use Studio undo. Install the runtime once before Play. Restart Play after editing tags, positions or vehicle settings.

## Try the relay station

1. Select a large flat part or clear the selection and aim at the ground. Choose **Place test course**. Reserve a clear 52 × 64 stud rectangle. The station faces the selected part's forward direction.
2. Choose **Validate objectives**. The standalone station has ten actions and starts at Outpost. Only one start is allowed in the place.
3. Play solo or launch a two-player server. Take the three cyan fuses and search the amber case for the fourth. Both players contribute to one inventory. Use the breaker next to the striped gate, open the gate, save on the far pad and use the lit exit block.
4. Test recovery by resetting a character before and after saving a checkpoint. Both players should return together with one fewer shared life. Use the medical cabinet near the wall after taking damage.

## Author a route

Select a single anchored BasePart and choose **Bind selected**. Binding writes the `W13Action` tag and replaces the DevKit action attributes on the selection. **Unbind** removes that tag and its configuration. The runtime scans Workspace once at startup and creates prompts, the HUD and shared run state. Keep the original parts in Workspace throughout Play. A disabled native prompt has no effect on this separate runtime.

| Action | Inputs and behavior |
| --- | --- |
| Checkpoint | Set **Chapter ID** and enable **Starting checkpoint** on exactly one. Saving records collected items, enabled circuits, opened doors and the common respawn point. Place clear of walls. Two optional attachments named `W13Spawn1` and `W13Spawn2` override the default locations. Set their world positions at character pivot height. |
| Fuse | Set **Power circuit** to the associated breaker ID. The part hides on collection. Use a standalone part without decorative children. |
| Search | Choose a fuse, medkit, battery or clue. A fuse needs a circuit. A medkit heals up to 40 HP and waits until the user is injured. Batteries and clues increment shared counters. Battery pickup increments the collector's `W13BatterySerial` for a flashlight adapter. |
| Circuit | Set a unique circuit name and a requirement of 1–32 fuses. An interaction removes that many fuses and powers the circuit. |
| Door | Use a single anchored door slab. It becomes transparent and noncolliding when opened. An empty circuit name allows entry without power. |
| Exit | A destination ID saves and transfers both players. Leave **Chapter ID** blank to complete a run. Clear **Power circuit** unless power is required. |
| Crash | Make an invisible noncolliding trigger part spanning the downhill route. Use the destination checkpoint's ID. A tagged sled carrying a party member crossing the volume transfers both players, resets the sleds and preserves lives. Use a camera track for the cinematic. |

Set **Required chapter** (`W13From`) on actions to limit where they can be used. A blank value allows any chapter except for crash triggers, which default to the start chapter. A checkpoint can always be saved again in its own chapter. Use **Power-gated save** to require a powered circuit at a checkpoint. This guards the save interaction itself. Bind separate requirements to any exit or crash leading there. Each transfer exit and crash is single-use within a run. The demo requires Relay power at the Gate checkpoint and requires Gate to finish.

IDs are case sensitive. Use 1–40 letters, digits, underscores, hyphens or internal spaces. An optional **Camera track** starts a saved shot sequence on both clients after a successful interaction. **Validate objectives** checks IDs, required links and fuse counts. It cannot establish whether a path is navigable or a key was placed behind its own locked door.

## Snowmobile

Select `SledStart` in the World benchmark and press **Add sled**. Repeat at `SledStart2` for a second rider. Jump onto the Pilot seat. Use the standard driving controls (W/S for throttle and reverse, A/D to steer, jump to dismount). Select the vehicle's Pilot seat in edit mode to **Apply tuning**. Start at speed 68 studs per second, grip 5 and suspension 90. Reduce grip to widen the drift. Test steering and ground clearance after each change.

- The server runs a spring and damper from three downward rays, aligns the chassis to the grade and resists sideways slip. Client input consists of throttle and steering. Only the current live driver can submit controls, subject to server range and rate checks. Stale commands expire.
- An empty sled returns to its original position after 18 seconds. Chapter warps and retries reset the fleet. Place starts clear of walls and obstacles. Trigger volumes should be at least 20 studs long to allow for simulation steps at speed.
- A map with only sleds does not activate co-op respawns. The controller supports up to eight unanchored tagged seats. The suspension assumes a chassis built around the supplied seat height and standard Workspace gravity. Live terrain transitions and latency need driving tests.

## Server contract

The first two players form one party. One can play alone during development. Set the production place capacity to two. Other players receive no slot until a vacancy opens. Use default automatic character loading or supply respawns yourself. The controller waits for both living avatars before resuming a retry. The fifth failure enters `Out` and disables progress. Even a surviving player cannot use the exit or change checkpoint in this state. Server-connected scripts outside this module continue running and the surviving avatar can still move. A server-controlled menu or host can start a new run with `PlayServer:Restart()`. A completed run similarly waits for a restart.

The state is per server, in memory. It does not persist across servers. It rolls back its own inventory and interactions. It does not rewind unrelated NPCs, custom script state or flashlight charge. Both characters regain full health on a retry.

```lua
-- In another server Script after runtime installation. The bootstrap starts the module.
local server = game:GetService("ServerScriptService")
local play = require(server.Ward13ServerModules.PlayServer)
play.Actions.Event:Connect(function(player, part, kind, loot)
    print(player.Name, part.Name, kind, loot)
end)
print(play:Inspect())
```

The server also exposes `play:Fail()` and `play:SetCheckpoint(id)` for tests. Setting a checkpoint saves current progress and moves the party. It does not award items or solve objectives. Do not expose these methods to arbitrary clients. Production game code remains responsible for movement checks, permissions and mission-specific sequencing. The prompt handler checks the live character, party membership, action state, cooldown, distance and line of sight on the server.

The replicated Workspace attributes `W13Chapter`, `W13Lives`, `W13Phase`, `W13Objectives` and `W13Checkpoints` support external test dashboards. The action cap is 256 parts per server. Keep individual names and counts brief so the compact HUD stays readable.
