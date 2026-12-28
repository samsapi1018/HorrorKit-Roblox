# Example scripts

Use one server entry point per encounter. Install the [server modules](../docs/director.md) before starting either script.

| ServerScriptService Script | Enemy | Patrol marker | Lighting | Distraction |
| --- | --- | --- | --- | --- |
| [Ward13Integration](Ward13Integration.server.lua) | `HKEnemy` | `HKPatrol` | `HKLight` | `HKScarePoint` |
| [DirectorDemo](DirectorDemo.server.lua) | `HK_Enemy` | `HK_Patrol` | `HK_Flicker` | `HK_Scare` |

[Ward13Integration supports per-rig tuning and patrol groups](../docs/director.md#tagged-integration). Set the boolean `Blind` attribute before tagging a rig. Both scripts use the same runtime. The original DirectorDemo also exposes `HK_Phase` and `HK_Tension` on Workspace. Use complete rigs in Workspace before applying its tags.

[Showcase](Showcase.server.lua) is an optional arena builder for an empty Studio place with Ward13Integration installed. It changes lighting and adds objects to Workspace. Keep it outside existing maps.

[FlashlightDemo](FlashlightDemo.client.lua) is a separate LocalScript for StarterPlayerScripts. See the [client guide](../docs/flashlight.md).
