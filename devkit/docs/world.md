# World workshop

Open **World** in the Studio dock in edit mode. Start in a fresh baseplate or a copy with open space. Each build inserts a new model. Use Studio Undo to remove the last insertion. Camera position and selection are separate editor conveniences.

## Build a downhill benchmark

1. Clear the selection and aim at an open area. Choose **Build mountain pass**. The trail runs toward world −Z. Its launch sits above camera focus by the requested drop plus 24 studs, with a minimum reference height of zero. For exact placement, select an anchored marker Part instead. Its center sets the launch surface and its horizontal heading sets the direction. Keep the finish above the rest of your map.
2. The camera frames the camp and selects **SledStart**. Look for **MountainPass → Landscape** in Explorer. The 640-stud default runs from a level launch through an open field and two frozen stream crossings into a narrower forest. The descent is 104 studs. Leave room for a mountain backdrop extending several hundred studs beyond the road.
3. Apply **Aurora** on the [Visuals page](look.md). To test driving, use **Gameplay → Add sled** with the start selected. Repeat at **SledStart2**. Install the runtime and arrange your spawns before Play. For a quick Studio test, use Play Here near the cabin. See [Gameplay](gameplay.md) for controls and checkpoints.
4. Compare the same route in Whiteout. Ride the entire descent, check that stakes remain visible through each bend and measure frame time on your target devices. Lower **Forest %** or replace the stock firs if needed.

All five markers are invisible and noncolliding. **CampSpawn** and **CampSpawn2** indicate ground positions for two players. **SledStart** and **SledStart2** are ten studs apart. **SledFinish** marks the end of the descent. These are authoring references. Add actual spawn points, vehicles or a larger crash volume separately. The generated course uses anchored parts, with a continuous snow bed under the visual track and crossings. Building it leaves native Terrain unchanged.

## Shape a route

Use **Draft route** to lay down a visible Guides model. Select individual gates in Explorer and move them with Studio. **Check route** validates the selection before building. **Show gates** and **Hide gates** also work on an existing pass. Hide your draft before Play.

- Keep the first two gates straight and level for at least 24 studs. Forward is local −Z of Gate01. The route must keep moving forward.
- Give 3–32 gate Parts consecutive numeric `W13Order` attributes starting at 1. Names are for the editor. Keep gaps between 12 and 160 studs, total distance 160–1,100, lateral position within 96 studs of the launch axis and total drop at most 360.
- Each segment may descend up to 35% of its forward distance and move sideways up to 80% of that distance. These checks limit geometry. Test tight bends at driving speed.
- Choose **Build from selected guides**. The guide positions supply the course shape. The current seed and forest controls determine decorations. Use **Copy 900 studs right** for a side-by-side variant. A new pass cannot start within 80 studs of another top-level pass. Check other overlaps manually.

The generator caps fir placement at 220. The default seed of 13 and 70% forest density yield 150 stock trees. The layout is repeatable with the same settings and guide coordinates. Changing a gate after generation affects the next build. It leaves existing geometry alone.

## Use your own art

**Pin selected fir** remembers one upright Workspace mesh or static model for this plugin session. The selection clears so you can set a separate launch marker. Keep the fir at least one stud tall, at most 60% as wide or deep as its height and at most 18 instances including the root. The tool scales copies to 16–34 studs, turns off foliage collisions and adds simple trunk colliders near the path. **Use built-in** restores the procedural trees.

**Scatter on ground** samples a circular region around camera focus. Set a seed, spacing, radius and slope limit. Enable **Use selected static art** for a selected prop or leave it off for stock firs. The brush looks down from 120 studs above focus to 240 below it. It skips water, steep surfaces and the centers of generated tracks in top-level passes, with six studs of added side clearance. Spacing applies to placement centers within one stamp. Large branches, existing props and roofs still need inspection. A crowded stamp may return fewer copies than requested.

Copies are anchored and stripped of tags and attributes. Use archivable, static art with parts, meshes, textures and surface appearances. Scripts, constraints and other active components fail validation. The scatter brush allows up to 180 instances per template and limits the total cost of requested copies, including one wrapper per copy, to 2,400 instances. Prefer lightweight meshes and inspect draw cost as well as part counts.

## Sculpt a native ridge

Select a flat marker Part. **Sculpt snow ridge** uses its top center as the base of a seeded rock and snow formation in Workspace Terrain. The tool rounds a 192 × 96 × 192 stud region outward to the four-stud grid and aborts if it finds solid terrain or liquid there. The check covers terrain voxels only. Keep existing buildings and roads outside that region. Inspect the result with the Terrain Editor and use Undo if necessary.

## Connect castle rooms

Select a Part centered at floor level in the entrance or clear selection to use camera focus. Choose **Cell block**, **Theatre** or **Sump** and click **Attach room**. The 36 × 40 stud shell has a ten-stud portal at either end. The exit stays selected so the next click extends the corridor. Check the footprint first. Cells expose four placement markers. The sump uses a shallow glass surface and raised steps for layout testing.

Each room has a `W13LookZone` volume and two `W13Flicker` lights. Apply an outdoor look and install the runtime for client transitions to Ward or Flood. Add objectives, enemies, hazards and audio with the other pages. The geometry is an editable benchmark for evaluating art direction, visibility and traversal. Validate collisions, sight lines, performance and streaming in Studio before shipping.
