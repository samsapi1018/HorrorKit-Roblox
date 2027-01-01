# Enemy behavior and tuning

## Upgrading

`EncounterRuntime` loads `TacticalBrain` directly. The old `EnemyBrain` name imports the same implementation. Update the [whole server folder](../src/README.md) together, including `Navigator` and `NoiseBus`. Both `Visible(character, range, fov)` and `Visible(root, character)` work. A blind rig always reports false for visibility.

The tactical defaults include a short windup, a 70-stud sight range, 12 seconds of memory and a walk speed of 8. Set these explicitly if your place depends on a different balance. A blind rig ignores patrol points. The two [integration scripts](../examples/README.md) keep separate tag conventions.

## What a player can exploit

| Player action | Sighted hunter | Blind listener |
| --- | --- | --- |
| Stand still in full view | Can acquire a target within its field of view | Remains idle without a cue |
| Run behind cover | Investigates footsteps or searches the last seen area | Rushes to the recorded footstep |
| Move quietly after making noise | Can reacquire by sight | Keeps the old destination until arrival or expiry |
| Trigger a distant decoy | Investigates after visual priority expires | Investigates the decoy without identifying a player |
| Break contact during windup | Losing sight or range interrupts the swing | Leaving the cue area or blocking the hit interrupts the swing |

Sighted selection favors close, injured targets and gives a small preference to the current target. A valid swing stays on the same victim. Pursuit predicts up to eight studs of horizontal motion, falling back to the observed position if pathfinding fails. After a blocked torso ray, the hunter can still see an exposed head within the same cone and range. It needs a clear line to the torso to land a hit.

## Search after losing sight

A hunter heads to the last observation first. For the next 1.25 seconds it can follow footsteps from that same character, even if a louder decoy fires. The priority window starts at the last sighting. Footsteps can refresh location memory but cannot extend visual priority. Once it expires, a new decoy can redirect the hunter. Set `SightPrioritySeconds = 0` to allow immediate distractions.

At the clue, the first search point lies along the last observed horizontal velocity or the direction between two sounds from one character. Without a direction the hunter starts at a random angle. It checks alternating sides, widens the sweep and rotates the next circuit. Arrival, three seconds or two navigation failures advance the search. The sweep never reads a hidden character's new position or velocity. Search points stay within `SearchRadius` of the clue. Paths to those points may extend outside that radius. Seeing the player again starts a fresh pursuit. Memory expiry returns the hunter to patrol or idle.

## Listener combat

The listener has no visual target selection. A strike must land before memory expires and within the sound attack window. It can hit only a current, living player whose own recent cue is near both the listener and that player. The server checks the path of the strike with a ray. A wall can block a strike even when the listener hears through it. An earlier character's sounds cannot damage a respawned character. Cooldown belongs to the attacker across target switches.

## Sounds

The runtime measures horizontal movement between consecutive grounded samples. At or below `QuietSpeed` (6 studs/s) the player makes no footsteps. Sitting, jumping, respawning and large position changes at 60 studs/s or more do not produce footsteps. Moving platforms and smaller teleports may still register as motion.

```lua
-- Call from trusted server code after validating the gameplay action.
runtime.bus:Emit(character.HumanoidRootPart.Position, 65, character)
runtime.bus:Emit(alarm.Position, 45, alarm)
```

Pass a Player or its current character for an attributable sound. Use a prop or omit the source for a decoy. An event is an AI signal. Play any corresponding audio separately. Keep source identity, location and radius under server control.

`NoiseBus:Hear(position, range, maxAge, ignore, afterId, minTime, onlyCharacter)` returns the strongest eligible event or nil. The last four arguments are optional. Pass a character Model as `onlyCharacter` to filter by the emitting life before scoring cues. Each brain consumes new cues independently, favoring nearby and recent ones. The bus holds at most 128 events, caps radius at 150 studs and ignores events older than 10 seconds. Brains sample the last three seconds. `Clear()` empties the buffer without reusing event IDs.

## Per-rig options

Pass these to `runtime:AddEnemy(rig, options)`. Distances are in studs, speeds in studs per second and durations in seconds.

| Setting | Default | Effect |
| --- | --- | --- |
| `Blind` | false | Disables vision, patrol and roaming search |
| `VisionRange`, `FOV` | 70, 110 | Sight distance and full viewing angle in degrees |
| `HearingRange` | 75 | Maximum audible distance, also limited by the emitted radius |
| `MemorySeconds` | 12 | How long to follow a location without new evidence |
| `SightPrioritySeconds` | 1.25 | Ignore unrelated sounds after losing sight, up to the memory deadline |
| `SearchRadius` | 14 | Maximum horizontal sweep radius. Zero holds at the clue. |
| `SoundAttackSeconds` | 1.25 | Maximum cue age at impact and duration of a listener's rush |
| `AttackRange`, `Damage` | 4, 25 | Maximum melee distance and damage per hit |
| `Windup`, `AttackCooldown` | 0.45, 2 | Delay before a strike and minimum time between hits |
| `WalkSpeed`, `ChaseSpeed` | 8, 19 | Normal and pursuit speeds |
| `PatrolPoints` | empty | Ordered list of Vector3 locations for a sighted rig |
| `RepathSeconds`, `StuckSeconds` | 0.5, 1.5 | Minimum plan interval and stalled movement timeout, with floors of 0.2 and 0.5 |
| `AgentParameters` | radius 2, height 5, jumping enabled | Options forwarded to PathfindingService |

Allow enough time for the windup plus a sampling tick within the sound window. For a large rig adjust agent height, radius and melee range together. The navigator allows one path computation per rig at a time. It discards obsolete results, disconnects replaced paths and retries blocked routes. An in-flight engine request has to return before the next one starts.

## Control and diagnostics

```lua
local hunter = runtime:AddEnemy(rig, { Damage = 70, FOV = 95 })
-- When a server-validated stun lands
hunter:Stun(1.5)
```

A stun immediately stops movement and cancels the swing. Repeated stuns extend the deadline up to ten seconds from the latest call. Sounds during a stun cannot mask fresh footsteps after recovery.

Inspect `brain.state` or the model's `HorrorKitState` attribute for `Idle`, `Patrol`, `Investigate`, `Chase`, `Search`, `Attack` or `Stunned`. For custom scheduling use `TacticalBrain.new(model, bus, options)`, call `Step()` at a regular interval and call `Destroy()` when done. `Stop()` clears the current action and restores walk speed. A runtime-managed brain is already stepped for you.
