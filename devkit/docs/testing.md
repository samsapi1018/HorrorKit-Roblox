# Studio verification

This is a manual acceptance checklist for the preview. Run it in a disposable place before using the tools on a production map. For team tests use [Studio's local server and clients](https://create.roblox.com/docs/studio/testing-modes) with two clients. A solo run is useful for iteration.

## In the editor

1. Open a fresh Baseplate. Install the [local plugin](../README.md#install-the-editor). Open all eleven tabs and try one slider by dragging and by typing a number. Check Output for errors.
2. Build the playable benchmark. Undo once and inspect Lighting, Workspace, ReplicatedStorage, ServerScriptService and StarterPlayerScripts. Rebuild. A duplicate build should stop before inserting anything.
3. Run **Test → Scan place**. The generated course contains 16 actions, two sleds, one rig and two machines. Expect four checkpoint IDs. **Scan selection** only considers one subtree. **Select flagged objects** selects at most 80 object-specific findings. Budget and graph warnings appear in Output.
4. Move one fuse behind a chapter requirement that depends on its own circuit. Confirm the place scan reports a missing prerequisite. Undo and rescan. The scan checks links and resource availability. It cannot prove that a player can physically reach a key or solve every branch.
5. In **Locations**, step through the checkpoints and store two camera views. After moving, recall each one and compare focus and FOV. Slots A–F last for the editor session. Select two trail markers and check the measured elevation change and grade against their positions.
6. Preview a camera move and a weather preset, then hide the dock. Check for leftover guides, effects and camera locks. Stop and restart Play to catch duplicate callbacks.

## Scare lab and placement

1. Open the [lab](machines.md#play-the-lab) and try every station. Run a second client. Set one to **Off** and leave the other on **Full**. Check that both see the same shutter and that only the second gets the overlay.
2. Use **F4 → Preview scare**. Check the use count and world stay unchanged. Reset during a lead-in. Verify the scare never fires and all changed props return to their starting state.
3. In an editable lab, change the guide's channel to a missing key. Scan the whole place for missing links. Undo and repeat the scan. Test a roaming guide with an unanchored rig on a navigable floor.
4. Lock a ground floor under an upper story and place an enemy and a machine through the ceiling. Draw three patrol points for a Hunter. Check position and undo per click. Repeat in Surface mode. Hide the dock during placement and check the next click places nothing.
5. In a disposable 0.1.0 installation, archive and upgrade. Inspect all four originals in ServerStorage. Undo once and verify the working version and original objects return.

## During Play

Click **TEST** or press **F4** to open the Studio inspector. Try the buttons if Studio consumes a shortcut. **F5** cycles checkpoints by sorted name and **F6** simulates a team loss while the panel is open. Jumping saves the current inventory and moves the team. It can skip prerequisites. Use **Restart run** for an objective test.

| Check | Expected result |
| --- | --- |
| Spawn and drive | Separate spawns at Camp. Two working seats. Only the occupant steers their sled. Test braking, reverse, turns, dismount and return of an empty sled. |
| Transfer | Driving into the trigger moves both clients to different cells, resets the sleds and plays the Descent shot once. Neither client loses a life. Repeat using the orange skip post. |
| Effects | Compare Aurora on the trail, Whiteout near the beacons, Ward indoors and Flood in the sump. Split the clients between rooms and compare grades. Check snow under a roof. |
| Input and loot | Use F, Left Ctrl and E. Check the battery pickup, a medkit while injured, and two players attempting to take the same item together. Count one pickup. |
| Shared recovery | Collect a fuse without saving. Reset either avatar. Both return to the last checkpoint with four lives and the fuse restored to the world. Reset both together and check that the team pays once. |
| Power and exit | Three fuses plus the amber case power the breaker. The gate stays locked before power. Save beyond it, retry and check that the door stays open. Evacuate and verify both clients show completion. |
| Run over | Spend all five lives. Check that objectives stop accepting input. Restart and verify Camp, five lives, original items and door state. |
| Enemy | Follow the [harmless drill](encounters.md). Check that spawning a second test rig replaces your first. Remove it and verify the count falls. Listen for authored cues if supplied. |
| Cleanup | Stop and relaunch twice. Check for one HUD per client, one prompt per bound part, one inspector and one controller for each enemy. |

**Existing maps.** With no DevKit checkpoint, the kit leaves the game's spawn and inventory systems alone. Chapter and life commands require a DevKit course. The inspector still supports avatar status, frame sampling and temporary test rigs. It reads the local character's health, speed and location along with optional boolean `W13` field flags. The AI section inspects registered HorrorKit rigs only.

**Scope.** The server creates `StudioProbe` only inside Studio. The sample place deliberately refuses to build outside Studio. Before deploying your own runtime, check the published test environment for absence of that remote and the QA panel. Keep developer commands separate from your gameplay remotes.

## Compare two runs

Set graphics quality, window size, player count and route seed. Keep them fixed. Let the scene settle, hide the guide overlay and choose **Reset sample** at a repeatable marker. Move along the same route until the panel has recorded 240 frames. Choose **Log to Output** and repeat with a single change, such as forest density or snow rate.

- **FPS** uses frames divided by elapsed time over the rolling window.
- **p95 ms** shows the frame time at the 95th percentile. Rising values indicate longer hitches even when average FPS looks good.
- **Over 33.3 ms** counts frames taking longer than one thirtieth of a second.

Record the device, graphics setting, camera position, number of clients and both samples. Editor counts are advisory. For a final budget, profile on the intended hardware and inspect streaming, draw cost, memory and physics in Roblox's own profiling tools.
