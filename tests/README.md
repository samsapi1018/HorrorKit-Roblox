# Testing HorrorKit

## Local server simulations

From the repository root with Lua 5.4 installed, run the following command.

```sh
lua5.4 tests/run.lua
```

If your Lua 5.4 executable is named `lua`, use `lua tests/run.lua`. No external test library is required. The runner reports failing cases and exits with an error when any assertion fails.

[The suite](run.lua) loads the actual server modules. [Fixtures](fakes.lua) supply a deterministic clock, a small task scheduler, players, rigs, sounds, obstruction results and delayed paths. Keep the Lua simulation files outside Studio.

| Area | Regression checks |
| --- | --- |
| Hearing | Silence, attributable footsteps, decoys, bystanders, cue expiry and respawn |
| Pursuit | Exposed heads, competing cues, observed motion, failed searches, reacquisition and expiry |
| Work per tick | One player list shared by 16 rigs, skip rays for candidates who cannot win |
| Combat | Sight angle, windup, wall and range checks, target changes, cooldown and stun |
| Navigation | Jump actions, blocked and failed routes, delayed results, redirects and shutdown |
| Runtime | Quiet movement, teleport filtering, pressure, restart, deregistration and event timing |

## Studio editor simulation

Run `lua5.4 tests/studio.lua` to exercise the [editor fixture](studio.lua). It runs the plugin button handlers, checks edit-mode and duplicate-install guards, tests invalid input and selection changes, then starts the tagged server example with the saved rig settings and grouped patrol markers. Studio rendering, undo history, plugin permissions and actual place loading require engine checks.

## Optional stress run

Run `lua5.4 tests/stress.lua` from the same directory. This [simulation](stress.lua) cycles 16 enemies and four players through 4,096 updates with stuns, respawns, failed routes and restarts. It checks bounds on pending jobs and sounds, then asserts that every mock path and connection is released after shutdown. The result measures resource cleanup in the fixtures. Profile actual server performance separately.

## Roblox Studio

These checks require the engine. Use an isolated Baseplate and the [server modules](../src/README.md). Keep gameplay scripts disabled during the smoke tests.

1. Copy [EnemySmoke.server.lua](EnemySmoke.server.lua) into a Script in ServerScriptService. Start single-player **Play** with a default avatar. Stand still with open space around you. The script waits up to 20 seconds for spawn protection to expire. It checks silence, a real raycast obstruction, a one-point hit, cooldown, stun and removal, then restores health and removes its fixtures. Look for `HorrorKit enemy smoke test passed` in Output.
2. Stop Play. Disable the enemy test. Run [DirectorSmoke.server.lua](DirectorSmoke.server.lua) in ServerScriptService to check phase transitions and event cooldowns.
3. For client behavior, install [Flashlight](../docs/flashlight.md) and run [FlashlightSmoke.client.lua](FlashlightSmoke.client.lua) as a LocalScript in StarterPlayerScripts.
4. Remove test scripts before publishing a place.

## Map and multiplayer checks

Use a server with two clients, the [tagged integration](../examples/Ward13Integration.server.lua) and your own unanchored rigs. Wait for spawn protection to expire.

| Scenario | Expected observation |
| --- | --- |
| Stand quietly beside a listener while the other player runs past | The listener moves toward the footsteps. The silent player takes no damage. |
| Shut a queryable door during windup | The hit is cancelled. A reachable alternate path can be selected. |
| Hide behind a low counter with your head exposed | The hunter continues pursuit but cannot strike through the counter. |
| Round a corner at speed, then turn quietly behind cover | The hunter visits the last observation, checks the earlier heading, sweeps and eventually resumes patrol. |
| Emit a distraction immediately after sight loss and another two seconds later | Only the second can redirect the hunter with default settings. |
| Stun while a route is computing, then remove the tag | Old movement commands never restart. Reapplying the tag creates a fresh brain. |
| Put a jump or stairs between a rig and a goal | The rig traverses the route if the agent dimensions and map permit it. |
| Run with the expected peak NPC and player counts | Inspect server frame time, path requests and memory before choosing final tuning. |

The local suite cannot validate Roblox physics, pathfinding meshes, network ownership, client replication or live performance.
