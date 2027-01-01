# Ward 13 DevKit

Build and test a two-player horror encounter in Roblox Studio. Lay out a mountain descent, grade the weather at each bend, then inspect what a listener heard when the players reached the power room.

**0.2.0 developer preview** · [MIT](../LICENSE) · [Studio checks](docs/testing.md) · [Build from source](#build-and-test)

| Start here | What to do |
| --- | --- |
| [Ward13ScareLab.rbxlx](dist/Ward13ScareLab.rbxlx) | **Fastest test.** Open the place, press **Play** and try the three stations. Use **J** to change the scare level and **F4** for testing. [Lab guide](docs/machines.md) |
| [Ward13Benchmark.rbxlx](dist/Ward13Benchmark.rbxlx) | Download the raw file. Open it as a **place** in Studio and press **Play**. The scenery appears during play and resets on Stop. No plugin required. |
| [Ward13DevKit.rbxmx](dist/Ward13DevKit.rbxmx) | Download the raw file. Install it as a **local plugin** for an editable scene and the authoring dock. |
| Repository ZIP | Choose **Code → Download ZIP** on this branch. Extract once. All three files are in `devkit/dist`. The source, builder, guides and tests are included. |

The scene uses original procedural geometry, a jointed test rig and a stock particle texture. No uploaded art or HTTP access is required. Supply permitted asset IDs for custom sound and animation. The sample is a test course with its own objectives. Keep your game's maps, final art and unreleased content in your own project.

## First run

1. Open the benchmark and press **Play**. Look for **Camp**, five shared lives, two sleds and an orange skip post. To bring a partner, start a Studio server with two clients.
2. Jump onto a sled. Drive with **WASD** and jump to dismount. Cross the orange finish beacons or use **E** at the skip post. Either path moves the team into separate cells without spending a life.
3. Use **F** for the flashlight and tap **Left Ctrl** to toggle quiet walking. Cross the theatre entrance to meet the Watcher and search the battery for a second scare. Continue to the sump. Hold **E** at the glowing relay access block.
4. Collect the three cyan fuses and search the amber supply case for the fourth. Try **F4 → Show sight + path** to see the listener react. The relay listener can damage you.
5. Use the breaker beside the service gate, open the door, save at **Gate** and evacuate. During a run, either player's death costs the team one shared life. A retry restores the last saved progress. Choose **Restart run** in the test panel to start over.

**Sudden sounds and flashing lights.** Press **J** to reduce or disable personal scares. Shared lights and doors still change. The example includes short light disturbances. For a steady scene, remove the `W13Flicker` tags from the editable version before testing and leave sheet lightning at zero. The flashlight can flicker at low battery. Disable the example field controls in **Director** to omit it.

## Install the editor

1. Put the downloaded `.rbxmx` in Studio's local **Plugins Folder** and restart Studio. If using [Save as Local Plugin](https://create.roblox.com/docs/studio/plugins) instead, insert the file into a disposable place, select the top-level Ward13DevKit script with its children, save it as a local plugin and discard that place. Use one installation method.
2. Open a fresh Baseplate. Find **Ward 13 → DevKit** in Plugins. Select **Start → Build scare lab** for three editable trials. Choose **Build playable benchmark** in a separate empty place for the longer course, camera track and runtime. The benchmark changes Lighting. Use Undo to remove the insertion.
3. Choose **Test → Scan place**. See Output for findings. Use **Play** to test the course. Stop testing before editing. Leave the standalone test place for local tests only. Its scene factory requires Studio.

Studio can request permission when a plugin adds scripts. Review the [bootstrap scripts](bootstrap) and [installer](plugin/Install.lua) first. The plugin clones bundled modules. It has no external package loader, network telemetry or publishing step.

## Eleven tabs

| Tab | Main tools |
| --- | --- |
| Start | Install the runtime, archive a known 0.1.0 install or build one of the two sample places |
| [Level](docs/machines.md#break-a-pillar-when-a-player-enters) | Lock floor height, place and rotate scenery, change materials, tint and collision |
| [Scares](docs/machines.md) | Place triggers, script conversations, preview effects, link lights, breakable pillars and AI distractions |
| [World](docs/world.md) | Edit route gates, generate a seeded forest, fit static art to slopes, sculpt a snow ridge and connect rooms |
| [Gameplay](docs/gameplay.md) | Bind fuses, loot, power gates, checkpoints, crashes and exits. Build and tune sleds |
| [Visuals](docs/look.md) | Compare two grades, preview aurora and snow, blend outdoor and room looks per player |
| [Cinematic](docs/look.md#direct-a-camera-track) | Record, scrub and link shots. Stage positional audio, room loops and animation by AI state |
| [Enemies](docs/encounters.md) | Click to place or move enemies, name rigs, tune three profiles, draw patrols and preview perception |
| [Director](docs/encounters.md#pace-the-encounter) | Set phase lengths, noise threshold and event seed. Tag light disturbances and decoys |
| [Test](docs/testing.md) | Check rigs, objectives, camera links and scene budgets. Select flagged objects |
| [Locations](docs/testing.md) | Scout checkpoints, remember six editor views and measure distance, rise and grade |

## Work on an existing map

Save a separate copy. Choose **Start → Install runtime** once. Start with one enemy or one camera cue. Add gameplay actions only when ready for the party controller to manage checkpoints. Leave the optional field controls off if the game already owns its camera, flashlight or movement. Avoid two weather controllers, two scripts driving one rig or overlapping spawn systems.

**Updating from 0.1.0.** Replace the local plugin file and restart Studio. In a copy of your editable place, choose **Start → Archive 0.1.0 and install 0.2.0**. This moves the four previous components into `ServerStorage/Ward13Backup_0_1_0` and installs the new versions in one undo recording. Review and transfer any custom script changes yourself. If the backup already exists or any component is missing, duplicated or unidentified, the upgrade stops. For standalone test places open the new download directly.

The normal installer reserves the following locations and refuses to replace objects there.

| Path | Purpose |
| --- | --- |
| `ReplicatedStorage/Ward13Kit` | Shared configuration, client modules and runtime communication |
| `ServerScriptService/Ward13ServerModules` | HorrorKit, authoritative encounters, interactions, vehicles and Studio diagnostics |
| `ServerScriptService/Ward13Server` | Server startup and shutdown |
| `StarterPlayer/StarterPlayerScripts/Ward13Client` | Per-player startup, visuals, inputs and inspector |

For a local XML workflow, run this from the repository root with two different filenames. The output must be new. This uses the same source as the plugin and copies only the runtime. It leaves existing scenes, scripts and references in place. Open the copy in Studio and press **Play** for the F4 inspector.

```sh
python3 devkit/tools/attach.py Original.rbxlx DevelopmentCopy.rbxlx
```

Use a trusted Studio XML v4 place with the services listed above. If they are missing, save a copy in Studio or use the plugin. Binary places need the plugin or a Studio XML export. Keep personal input and output files outside this repository.

## Build and test

Use Python 3.9+ to generate the Studio files. For regression tests, use Node.js 22+ with npm. Run from the repository root. On Windows, use the Python 3 launcher available on your machine.

```sh
cd devkit
python3 tools/build.py
npm ci --ignore-scripts
npm test
```

The builder reads [HorrorKit.project.json](../HorrorKit.project.json) and [Flashlight](../src/Flashlight.lua). Change the Luau source and rebuild all three XML files together. The builder checks script activation, source round trips and static module paths. The tests use a Luau VM with simulated Roblox services, compare the committed packages to a fresh build and exercise the XML installer. Run the [HorrorKit simulations](../tests/README.md) separately.

Before a release, follow the [Studio checklist](docs/testing.md). Luau simulation cannot establish visual quality, device performance, real pathfinding, asset permissions, physics or multiplayer timing. Report issues with a minimal reproduction, the DevKit version and any Output errors. Follow the [contribution guide](../CONTRIBUTING.md).
