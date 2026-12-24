# Flashlight — development preview

## Install in Roblox Studio
1. Create a Folder named HorrorKit in ReplicatedStorage.
2. Create a ModuleScript named Flashlight inside that folder. Replace its contents with src/Flashlight.lua.
3. Create a LocalScript in StarterPlayer > StarterPlayerScripts. Paste examples/FlashlightDemo.client.lua.
4. Press Play (not Run). Use F to toggle and R to recharge. Gamepad X/Y and touch buttons are supported by the example.
5. Test in a dark room with walls and props.

The example starts with 30 battery units and consumes one unit per second while on. R adds 15 units, capped at capacity. This unlimited recharge is a demonstration only.

## API
- Flashlight.new(config): creates a client-local controller.
- SetEnabled(boolean), Toggle(): return requested resulting on/off state.
- Recharge(amount): adds positive battery units, returns remaining units.
- GetBatteryFraction(): returns 0–1.
- Destroy(): disconnects and removes the light.

Optional config: Capacity (120), DrainRate (1), Brightness (3), Range (45), Angle (65), LowBatteryFraction (0.2), Color (cool white).

## Limitations
Client-only light and battery state; other players do not see it. For multiplayer pickups, validate inventory and battery changes on the server and implement replication separately. No assets or external dependencies. Studio runtime validation is pending.
