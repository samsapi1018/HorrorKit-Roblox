# Jumpscare machines and level control

A machine pairs a trigger with a personal scare and optional changes to the map. The server chooses who receives the effect. Each client draws it in a separate viewport and can reduce it or turn it off.

## Play the lab

Open [Ward13ScareLab.rbxlx](../dist/Ward13ScareLab.rbxlx) as a place in Studio and press **Play**. The entry card gives way to the room when the server starts. No plugin or uploaded art is required. Expect sudden sounds, changes in light and a figure moving toward the screen. **J** cycles Full, Reduced and Off.

| Station | Action | What to check |
| --- | --- | --- |
| 01 · Walk in | Cross the amber line and pause | The Watcher appears once. The overhead light cuts out and two eyes appear. Step out and back in after six seconds to repeat. |
| 02 · Inspect | Hold **E** at the center switch | The pillars break and the shutter opens for four seconds. A second player receives the same cue. |
| 03 · Talk | Hold **E** near the orderly and choose **2**, then talk again and choose **1** | Staying quiet gives a reply. Knocking darkens the screen, lights up the enclosure and sends a noise to the blind Listener. Stay still to isolate the lure. The lab rig deals zero damage. |

Open **F4 → Preview scare** for a silent preview of the nearest enabled visual trigger. **Reset all cues** cancels pending scares, restores scenery, clears counters and rearms machines for everyone. Step outside an entry volume first or the next scan will detect you inside. Choose **Show sight + path** near the glass to inspect the Listener.

For an editable copy, install the [DevKit](../README.md#install-the-editor) and choose **Start → Build scare lab** on a fresh Baseplate. This moves a single default spawn to the deck or creates a spawn. Build the benchmark in a different place.

## Break a pillar when a player enters

1. Select the ground floor block. In **Level**, click **Use selected floor**. The surface height is the top of that block. Give it a name and click **Save floor**. **Load by name** restores it. **Lock to Y** accepts a height directly.
2. Open **Scares**. Choose **Enter**, **Lunge** and **Party**. Type `WestWing` into **Level channel**. Under **Timing & reach**, set **Level hold** to 4 seconds. Set **Uses** to 0 for repeated tests.
3. Click **Place machine**, then click the floor in the 3D view. This creates an invisible, noncolliding 10 × 8 × 6 stud box by default. **Show bounds** outlines up to 200 machines. **Next machine** cycles the selection. **Read selected** loads its settings. Move or rotate it with Studio and use **Apply to selected** to save panel changes.
4. Select a separate anchored pillar. Keep `WestWing` in the channel field. Under **Level outputs**, choose **Shatter → Link selection**. Select a nearby lamp, choose **Blackout** and link it too. Link a noise marker with **Decoy** to draw enemies.
5. Use **Test → Scan place**. Resolve missing channel links, then press **Play** and walk into the box. Other players see the map change even if they disable personal effects.

The first edit that needs the runtime installs it when all four slots are empty. The plugin stops on an unknown or partial installation. Cancel placement with **Finish** or **Cancel placement**, by switching tabs, or by closing the dock. Each insertion has its own Studio undo recording.

## Choose a trigger

| Trigger | Where to apply it |
| --- | --- |
| Enter | Place a zone or bind a separate volume. The server tests a character root in local coordinates, so rotated boxes work. Allow extra depth for fast players. |
| Prompt | Place an inspection post or bind an anchored prop. The prompt appears within 9 studs. |
| Dialogue | Place a post or use **Place guide NPC**. A risky reply attempts the cue. A safe reply displays a line. **1 / 2**, controller **X / B** and on-screen buttons all work. |
| Fuse, Search, Circuit, Door, Checkpoint, Crash, Exit | Select the matching [Gameplay action](gameplay.md) and use **Apply to selected**. A successful server action triggers the machine. A fuse found in a search case uses Search. A failed interaction spends no use. |
| Manual | Apply to an anchored part. Call the module from a trusted server Script after validating your own action. |

For a custom R6 or R15 guide, provide a Model with a Humanoid and HumanoidRootPart. Remove competing AI and movement scripts. Select **Dialogue**, set **Guide roam** and click **Apply to selected**. Zero leaves movement to the map. A positive radius enables slow pathfinding around the start point on a movable rig. A player within 14 studs causes the guide to pause. Use **Cinematic** for custom motion. A guide cannot also be a DevKit enemy.

This server example assumes a Manual host named `WestBell`. Supply the player from your validated action.

~~~lua
local modules = game:GetService("ServerScriptService"):WaitForChild("Ward13ServerModules")
local Machines = require(modules:WaitForChild("MachinesServer"))

local function ringBell(player)
    return Machines.trigger(workspace.WestBell, player)
end
~~~

The return value reports whether the cue was accepted. With a lead-in, the player must still be alive in the same character and chapter when the cue fires.

## Stage an effect

**Lunge** brings an animated mask forward. **Watcher** moves it in from the edge. **Blackout** darkens the scene. **None** runs level outputs alone. The dock preview uses the same animation with sound disabled. Optional image and sound fields take numeric Roblox asset IDs permitted for your experience. Blank fields use the procedural model and a stock impact sound.

- **Chance** rolls once per attempt. Even a miss starts the rearm timer. Staying in a zone never rerolls.
- **Lead-in** delays the effect. **Scare** sets its duration. **Intensity** sets its strength. A short pause between personal effects prevents several masks from playing at once. Shared outputs still run.
- **Player** gives each player their own cooldown and use count. **Nearby** includes the initiator and active players within the radius. **Party** includes all active players. The latter two share a cooldown and count.
- **Uses** defaults to 1. Zero allows unlimited attempts. **Level hold** defaults to four seconds. Zero keeps outputs changed until reset. Retriggering updates the deadline while preserving the original state.
- **Reduced** uses a soft dim with no mask, impact sound or fragments. **Off** hides personal effects. Both keep dialogue, shared lights, doors and level sounds. Set the Workspace boolean attribute `W13SoftCues` to true to start in Reduced mode.

The server checks player membership, character, range, line of sight, dialogue ID, lifetime and choice. Responses expire after 12 seconds. Clients cannot select a remote machine, target, asset or position. Entry checks run about ten times per second. Restart Play after changing parameters.

## Link level outputs

One target takes one channel and one operation. Multiple targets may share a channel. Use letters, digits, underscores or hyphens, up to 32 characters. **Unlink** removes the output binding. **Unbind** removes machine settings and preserves the object.

| Operation | Target and behavior |
| --- | --- |
| Blackout / Illuminate | Disable or enable lights. Selecting a fixture finds its child lights. |
| Shatter | Hide anchored scenery and disable collision, queries and touches. Nearby clients see temporary local fragments. |
| Open / Seal | Make an anchored barrier invisible and passable or visible and solid. Keep the closing area clear of spawns and player paths. |
| Reveal | Show a hidden part while preserving its collision settings. |
| Decoy | Emit a 65-stud acoustic event for HorrorKit AI at a marker. Pair it with a sound for players. |
| Play sound | Start a permitted, non-looping Sound if idle. Reset or hold expiry stops playback started by this cue. |

Use separate props for outputs and objectives. Avoid a second script changing the same properties. Batch links accept up to 100 targets. A whole-place scan checks both ends of each channel. Selection scans skip missing counterparts outside the selection.

**Level** supports material, hex tint, anchoring and collision edits for up to 500 scenery parts. **Move to click**, **Copy to click** and **Rotate 90°** work on one prop or model at a time. Return to **Surface mode** when working on slopes.

## Design references

The [Horror NPC System](https://github.com/kaiaja/-Roblox-Horror-NPC-System) informed the roaming conversation and chance-based scare workflow. [ZonePlus](https://github.com/1ForeverHD/ZonePlus) informed the separation of entry and occupancy. [RbxCameraShaker](https://github.com/Sleitnick/RbxCameraShaker) informed the short impulse and fade. These features use original Luau, geometry and tests. No third-party code, assets or runtime dependency from those projects is included.
