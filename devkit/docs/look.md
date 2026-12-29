# Light, camera and sound

Use **Visuals** to grade a scene, then **Cinematic** to stage the shot. Keep a copy of the place while evaluating new tools. The controls work in Studio edit mode. Install the runtime for player-specific weather, transitions, co-op camera cues, ambience and rig playback.

## Set up the first shot

1. Use a mountain scene from [World](world.md). Face north toward negative Z. Set Lighting's **LightingStyle** to **Realistic** in Properties for adjustable shadow softness. Keep the same view and graphics quality for comparisons.
2. In **Visuals**, choose **Aurora**. Click **Apply lighting + weather**, then **Preview sky**. Inspect the snow texture near the camera and the silhouette of the distant peaks. Save **A**.
3. Switch on **Apply on release**. Choose **Whiteout** and save **B**. Compare the route markers with **Apply A** and **Apply B**. If the next turn disappears, reduce fog before raising exposure. Stop the preview or hide the plugin to remove its temporary effects.
4. Play through a room from the castle tools. One player can see its interior grade while a second stays outside. Confirm a path remains readable at lower graphics settings. Use Studio Undo for accidental grade changes and **Load place** to refresh the sliders.

| Look | Use it for | What to check |
| --- | --- | --- |
| Aurora | Camp and moonlit downhill | Cold skylight, green ribbons, snow highlights |
| Whiteout | Narrow forest descent | Gusts, dense haze, nearby signage |
| Dawn | Morning inspection | Warm shadows and fine terrain detail |
| Ward | Infirmary | Low fill, controlled bloom around lamps |
| Flood | Sump | Warm spill against low blue-green light from other rooms |

**Saved data.** The place stores one active outdoor grade in `ReplicatedStorage/W13Look`. A/B slots are local plugin settings, shared across places on the same computer. A slot stores the current slider values. Selecting a stock profile resets the controls. **Apply** updates Lighting, including any existing Atmosphere, and adds named bloom and grading effects. Other existing effects may stack. An already occupied name without the kit's ownership attribute stops the operation. Preview sky uses only the weather controls and does not commit a grade.

**Performance.** The aurora uses 48 translucent beams mounted relative to the camera. Snow uses two local particle emitters, wind and an overhead ray for nearby roofs. Narrow overhangs and trees can interrupt the snow, and particles do not simulate individual collisions. Storm strength controls gusts and particle acceleration. Sheet lightning enables a slow camera brightness pulse. All presets ship with that control off. Set Northern lights, Snowfall and Sheet lightning to zero to disable this rig. Test quality on target devices before selecting defaults.

### Local zones

To author a new room, use an anchored rectangular part large enough to contain the player's root. For a dedicated invisible volume set Transparency to 1 and CanCollide, CanTouch and CanQuery to false. Select it and choose **Assign selected volume**. The plugin adds the `W13LookZone` tag, the stock `Preset` name and `W13Priority`. This leaves the part's geometry and physics untouched.

Each client blends to the highest-priority occupied volume, using depth inside the volume to break ties. A camera track uses the camera position in place of the character. Zones need an applied base look. They return to the base look on exit. Avoid other scripts writing the same Lighting properties during a transition.

## Direct a camera track

1. In **Cinematic** choose a track name such as `Arrival`. Use up to 40 letters, digits, underscores, hyphens and interior spaces. Names are case sensitive.
2. Position the Studio camera high over camp. Set **Seconds** to 3, choose **Smooth**, click **Use view FOV**, then **Append current view**.
3. Move down near the headlights. Set FOV to 58 and Seconds to 1. Append this view. Press **Play** to see a three-second move and a one-second hold. **Linear** moves at constant interpolation speed. **Cut** holds for the specified interval and jumps to the next view.
4. Use **Edit key** to pick a one-based key index. **Load timing** reads its duration, transition and FOV. **Set timing** writes them. **Replace view** changes only the pose. **Scrub** holds a position until **Stop / restore**. Stop before recording new views.
5. Select a tagged gameplay action and choose **Link track to selected action part**. A successful [gameplay action](gameplay.md) broadcasts the track to the party. Keep shots short around hazards. The camera system does not freeze physics, teleport players or grant immunity.

Tracks use `ReplicatedStorage/W13Shots/<name>` with up to 128 numbered CFrameValues. Their names set the order. Track assets replicate to clients. Keep them free of secrets. Preview speed affects the editor only. A new track cancels the old one. Removing a character stops playback and restores the previous camera. Check streaming coverage when a shot travels far from its players.

To start a shot in a server script for one player after the client has initialized, set both attributes in order.

```lua
player:SetAttribute("W13Cue", "Arrival")
player:SetAttribute("W13CueSerial", (player:GetAttribute("W13CueSerial") or 0) + 1)
```

## Stage sounds and motion

**Positional cues.** Select an emitter part in Workspace. Enter a sound name, an allowed Roblox audio asset ID, range, gain and room preset. Use **Audition** nearby to hear the effect. Click **Write emitter to selected part** to keep it. A name already assigned to a kit sound on that part updates it. The **One shot** option creates a `W13Sound` tagged Sound. A server script can play the closest matching emitter within its rolloff range, capped at 120 studs.

```lua
local modules = game:GetService("ServerScriptService"):WaitForChild("Ward13ServerModules")
local cues = require(modules:WaitForChild("LookServer"))
local sound = cues.cue(workspace.SpawnLocation.Position, "Knock")
if not sound then warn("Move closer to a Knock emitter") end
```

**Room loops.** Choose **Zone loop** on a volume part like the one used for lighting. The local listener fades the `W13ZoneAudio` sound up inside the volume and stops it after exit. Size the range to cover the room. Audition checks the source sound with normal distance attenuation. Walk through the boundary in Play to check the fade. Overlapping zones can layer audio.

**Motion.** Select a rigged NPC Model containing a Humanoid or AnimationController. Bind permitted animation IDs under **Motion by AI state**. Set a looping Idle first. Add Patrol, Investigate, Search, Chase, Attack and Stunned as needed. Disable looping for one-off attacks. **Try state** attempts a Studio preview. Check Output for permission or rig errors and confirm on a server playtest. The kit creates an Animator if needed and stores clips in `W13Animations`. Its server controller watches `HorrorKitState` on rigs tagged `W13Rig`, crossfades between clips and uses Idle for missing states. Binding animations does not start enemy AI.

The toolkit ships without licensed audio or animation clips. Asset permissions and rig compatibility must be tested in the intended experience. Studio may handle editor playback differently from Play.
