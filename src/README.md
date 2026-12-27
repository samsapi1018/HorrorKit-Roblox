# Source modules

Install these as sibling ModuleScripts under `ServerScriptService/HorrorKit`. Use each filename without the extension.

| Module | Requires | Purpose |
| --- | --- | --- |
| [EncounterRuntime](EncounterRuntime.lua) | Director, TacticalBrain, NoiseBus | Starts and stops the encounter loop |
| [Director](Director.lua) | No siblings | Paces events using player activity |
| [NoiseBus](NoiseBus.lua) | No siblings | Records recent server sounds |
| [TacticalBrain](TacticalBrain.lua) | Navigator | Handles perception, movement choices and combat |
| [Navigator](Navigator.lua) | No siblings | Manages paths and waypoint movement |
| [EnemyBrain](EnemyBrain.lua) | TacticalBrain | Keeps the original import working |
| [Atmosphere](Atmosphere.lua) | No siblings | Flickers tagged lights for the original integration |

The [server project](../HorrorKit.project.json) includes all seven. Install [Flashlight](Flashlight.lua) separately in ReplicatedStorage for the [client example](../docs/flashlight.md).

[Installation](../docs/director.md) · [Enemy settings](../docs/enemies.md) · [Tests](../tests/README.md)
