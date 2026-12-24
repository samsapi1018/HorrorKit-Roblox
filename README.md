# HorrorKit-Roblox

A free, modular, open-source horror game development toolkit for Roblox, written in Luau.

## Status

Early development. A flashlight development preview is available in source form; Roblox Studio validation is pending. No stable release yet.

## Flashlight preview

- [Source module](src/Flashlight.lua)
- [Installation and API guide](docs/flashlight.md)
- [Demo LocalScript](examples/FlashlightDemo.client.lua)
- [Smoke test](tests/FlashlightSmoke.client.lua)

Features: camera-following spotlight, configurable battery drain, recharge, low-battery flicker and cleanup. Client-only; multiplayer replication is not implemented.

## Goals

Help creators build atmospheric horror experiences with reusable, configurable systems. The first module is a flashlight with battery consumption, recharge and flickering. Future modules may cover enemy AI, power outages, stamina and dynamic horror events.

## Project layout

- [src](src/) — source modules
- [docs](docs/) — documentation
- [examples](examples/) — demonstrations
- [tests](tests/) — validation plans
- [Roadmap](ROADMAP.md) — planned milestones
- [Contributing](CONTRIBUTING.md) — contribution guidelines

## License

[MIT](LICENSE). This independent project is not affiliated with Roblox Corporation.
