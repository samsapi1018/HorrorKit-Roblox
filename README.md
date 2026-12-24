# HorrorKit-Roblox

An open-source Luau framework for adaptive horror experiences in Roblox. MIT licensed.

## Experimental development preview

HorrorKit coordinates encounter pacing, NPC perception and environmental events using server-side gameplay signals. Runtime validation in Roblox Studio is pending; not a stable release.

| Module | Purpose |
|---|---|
| [Director](src/Director.lua) | Build, peak and recovery phases; weighted events and cooldowns |
| [EnemyBrain](src/EnemyBrain.lua) | Vision, hearing, memory, patrols, pursuit and pathfinding |
| [NoiseBus](src/NoiseBus.lua) | Bounded server-side sound event memory |
| [Atmosphere](src/Atmosphere.lua) | Tagged light flickering with restoration |
| [Flashlight](src/Flashlight.lua) | Client-side battery and spotlight controller |

Start with the [framework setup guide](docs/director.md) and [server demo](examples/DirectorDemo.server.lua). See the [flashlight guide](docs/flashlight.md) for the client module. Smoke test scripts are in [tests](tests/); they have not been executed in Studio.

## Next milestones

Runtime validation, per-zone enemy navigation, server-authoritative survival systems, objective generation, visual Studio configuration plugin and performance profiling. These are planned, not shipped.

[Contributing](CONTRIBUTING.md) · [MIT license](LICENSE)

Independent project, not affiliated with Roblox Corporation.
