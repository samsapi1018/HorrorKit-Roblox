# Tune and inspect an encounter

Start with the runtime installed in a test place. The DevKit packages the repository's [EncounterRuntime](../../src/EncounterRuntime.lua), [TacticalBrain](../../src/TacticalBrain.lua) and [Navigator](../../src/Navigator.lua). One server controller owns a registered rig.

## Make the first drill harmless

1. Place a floor part with clearance above it. On **Enemies**, choose **Listener**, set **Damage per hit** to 0, click **Place enemy**, then click the floor in the 3D view. To place at the center of a selected part use **Insert training rig**. A profile change resets the sliders, so set damage after choosing the profile.
2. Select the new Model. Use **Read rig** to load saved values, then **See ranges**. A blind listener should have an amber hearing circle and no blue vision fan. Change the hearing radius and preview again. Use **Apply to rig** to save.
3. Select the Model and a destination part together. **Trace route to selected part** asks Studio for a path using radius 2 and height 5. Check door width, floor gaps and ceiling clearance if it fails. The editor draws at most 48 nodes.
4. Play, open **F4** or **TEST** and choose **Show sight + path**. Approach quietly. Use **Emit footstep** to send one noise with a 60-stud radius at your position. Watch the state and memory while backing away quietly. The panel follows the nearest registered rig within 350 studs.
5. Stop, switch to **Hunter**, reapply zero damage and repeat with a solid wall between you and the rig. Compare a visible chase with pursuit of a remembered position. Use **Clear guides** when finished.

### Starting values

| Profile | Sight / FOV | Hearing | Memory | Windup | Damage |
| --- | --- | --- | --- | --- | --- |
| Listener | Blind | 65 studs | 9 s | 0.40 s | 20 |
| Hunter | 65 studs / 110° | 46 studs | 12 s | 0.45 s | 30 |
| Warden | 92 studs / 125° | 85 studs | 20 s | 0.75 s | 70 |

The sample station uses a slower Listener with damage 10. Rigs created from the in-play test panel always have damage 0. A rig inserted in edit mode retains the configured damage.

**Level placement.** Use [Level](machines.md#break-a-pillar-when-a-player-enters) to save floor heights or click through a ceiling. Select an existing DevKit rig and choose **Move spawn**, then click its new position. Set **Rig name** and use **Apply to rig** to rename it. The underlying preset still controls behavior. **Sight priority** protects recent visual evidence from unrelated noise. **Search radius** sets how far a sighted rig investigates beyond the last clue.

**Own rigs.** Select a Model with a Humanoid and HumanoidRootPart. All body parts must be unanchored and properly assembled. **Apply to rig** saves the [profile](../runtime/Profiles.lua) as attributes and adds `W13Enemy`. A rig already using the standalone `HKEnemy` tag is excluded to prevent duplicate controllers. Remove any independent AI scripts before binding. **Unbind rig** releases the tag. The saved attributes stay available for reuse.

**Patrol.** Set a short patrol group, apply it to a sighted rig, then choose **Draw patrol**. Click the floor once per stop, then **Finish route**. Alternatively, mark anchored parts in the same group. Use noncolliding markers with names like `01`, `02`, `03` under one parent. The runtime orders them by full name. Listeners rely on sound. Restart Play after editing stops or profiles. Use [Cinematic](look.md#stage-sounds-and-motion) to bind animations. Generated rigs have a procedural gait until custom motion takes over.

## Pace the encounter

In **Director**, read the current pacing, change one setting and click **Apply pacing**. Restart Play. The defaults run Build for 25 seconds, Peak for 12 and Recovery for 22. The minimum event interval is 10 seconds. The seed controls event selection among eligible events. Movement, pressure, cooldowns and line of sight still affect each session.

- **Flicker** marks an actual PointLight, SpotLight or SurfaceLight. The Build event briefly dims enabled tagged lights and restores brightness. Avoid effects that fight another script for the same properties.
- **Decoy** marks a BasePart. A Peak event looks for a marked point near a player and emits a 45-stud AI noise. To let players hear it, place an allowed one-shot sound named `Knock` near the point using Cinematic.
- **Field controls** opt into the sample flashlight and quiet walk. The default quiet limit is 6 studs/s. Tap Left Ctrl to toggle walking at 5 studs/s. Faster movement produces footsteps. Keep the limit below normal walking speed when changing movement settings.

A gameplay action can also produce a noise and play the nearest matching one-shot sound. The cue names are `Door`, `Circuit`, `Search`, `Fuse` and `Crash`. Sound detection works without any audio asset. The director and tracked enemies pause during a team wipe. Rigs return to their initial positions and pacing enters Recovery.

## Read the overlay

Amber marks maximum hearing range. Blue samples occlusion across a horizontal sight fan. Green marks the current route or goal. Red marks a remembered position. The display samples about every 0.35 seconds and sends up to 32 upcoming nodes. A clear blue ray is an approximation. Actual target selection depends on server-side vision, obstruction and threat tests.

When a rig does nothing, check **Test → Scan place**, the root's anchored state, the Humanoid's health, competing tags and any error in Output. If the measured path fails only during Play, inspect the live door state and dynamic obstacles. See [Studio checks](testing.md) for recovery and co-op tests.
