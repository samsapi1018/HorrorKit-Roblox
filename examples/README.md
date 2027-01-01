# Try the three-fuse arena

Download [HorrorKitShowcase.rbxlx](HorrorKitShowcase.rbxlx) using GitHub's **Download raw file** button. Open the file in Roblox Studio and press **Play**. The room appears at runtime. The place includes the server modules, the tagged integration, two sample enemies and the HUD. It needs no plugin or asset IDs.

Collect three amber fuses, then use the green exit on the far wall. The fuses are shared. Each player must reach the exit individually. Restart Play for a new round.

| Action | What to watch |
| --- | --- |
| Toggle quiet walking with **Left Ctrl**, **L3** or the touch button | The HUD changes between running at 16 studs/s and walking at 5. The listener can still act on a recent sound. |
| Run past the amber visor, then turn quietly | The listener heads to the last footstep. A director distraction can also draw it away. |
| Duck behind a divider while the red visor is chasing | The hunter checks the last observation and searches. The low counter tests partial visibility. |
| Inspect an enemy in Explorer during Play | Watch its `HorrorKitState` attribute change. Try two clients to test sharing and target choice. |

## Build the example in a blank place

The [Studio plugin](../docs/studio.md) can install the example in a fresh Baseplate. For manual setup, install the [server modules](../docs/director.md), then add [Ward13Integration](Ward13Integration.server.lua) and [Showcase](Showcase.server.lua) as Scripts in ServerScriptService. Put [ShowcaseHUD](ShowcaseHUD.client.lua) in a disabled LocalScript named `ShowcaseHUD` directly inside the Showcase Script. The server copies and enables it in each player's GUI.

Use the showcase in an empty test place. It changes lighting, spawn locations and movement speeds during Play. It builds simple six-part practice rigs. Custom games can use their own rigs and omit both showcase scripts.

## Other entry points

Use one server entry point per encounter.

| ServerScriptService Script | Enemy | Patrol marker | Lighting | Distraction |
| --- | --- | --- | --- | --- |
| [Ward13Integration](Ward13Integration.server.lua) | `HKEnemy` | `HKPatrol` | `HKLight` | `HKScarePoint` |
| [DirectorDemo](DirectorDemo.server.lua) | `HK_Enemy` | `HK_Patrol` | `HK_Flicker` | `HK_Scare` |

[Ward13Integration supports per-rig tuning and patrol groups](../docs/director.md#tagged-integration). Set the boolean `Blind` attribute before tagging a rig. Both scripts use the same runtime. The original DirectorDemo also exposes `HK_Phase` and `HK_Tension` on Workspace. Use complete rigs in Workspace before applying its tags.

[FlashlightDemo](FlashlightDemo.client.lua) is a separate LocalScript for StarterPlayerScripts. See the [client guide](../docs/flashlight.md).
