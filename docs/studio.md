# HorrorKit for Studio

**Want to test the enemies first?** Download [HorrorKitShowcase.rbxlx](../examples/HorrorKitShowcase.rbxlx), open the file in Studio and press **Play**. The [arena guide](../examples/README.md) explains the controls. No plugin is required for the example.

## Set up the local plugin once

1. Open [HorrorKitStudio.rbxmx](../studio/HorrorKitStudio.rbxmx) on GitHub and choose **Download raw file**. Keep the `.rbxmx` extension.
2. In Roblox Studio open **Plugins → Plugins Folder**. Put the downloaded file in this folder. Save any open work and restart Studio.
3. Open a Baseplate or a copy of your place. Under **Plugins**, choose **Enemy setup**.

This is a local plugin. The [entry point](../studio/HorrorKitStudio.server.lua) and [edit actions](../studio/StudioActions.lua) are available for review. The plugin clones bundled scripts into the place only when you choose to install them. It does not download code or publish your place.

## Install in a place

With Play stopped, click **Install runtime** once. In ServerScriptService you should see a `HorrorKit` folder with eight ModuleScripts and one sibling Script named `HorrorKitServer`. The runtime watches for rigs tagged `HKEnemy`. Repeating the install leaves an existing installation alone.

For the sample, use a fresh Baseplate and click **Add arena to blank Baseplate**. That adds a separate showcase script with a HUD template. Press **Play** to start. The guard checks top-level objects only. Use a fresh place even if an existing map passes that check.

## Configure an enemy

1. Select one NPC **Model** in Workspace. It needs a living Humanoid and an unanchored HumanoidRootPart. Ensure the rest of the assembly can move.
2. Pick **Hunter** for vision and search or **Listener** for sound only. Choosing a preset resets the form. Selecting another rig loads its saved settings and discards unsaved edits.
3. Adjust the numbers. For a first test, set damage to 5. A hunter with a search radius of 0 waits at the last clue. A listener needs enough sound memory to finish its windup.
4. Click **Apply to rig** to save the model attributes and add the tag. Press **Play**. Watch `HorrorKitState` on the model in Explorer.

The editor groups each installation or rig edit into a Studio undo action. Reselect the rig to reload values after undo. Stop Play before applying more changes. See [enemy behavior](enemies.md) for the simulation rules and [tagged integration](director.md#tagged-integration) for patrol groups and attribute names.

## Existing projects and upgrades

The installer stops if it detects another HorrorKit setup. It cannot identify every renamed controller. Check for duplicate enemy scripts before installing. For a manual or Rojo installation, follow the [server guide](director.md) and update the matching modules and tagged Script together. Replacing the local plugin file does not upgrade code already copied to a place.

To remove the local tool, move its file out of the Plugins folder and restart Studio. This keeps any installed game scripts and rig settings intact.

## Rebuild from source

Run the following commands from the repository root using Python 3.9 or newer. The builder uses only the standard library. It reads the server module list from [HorrorKit.project.json](../HorrorKit.project.json) and embeds the same sources in both XML files.

```sh
python3 tools/build_studio.py
python3 tools/build_studio.py --check
```

The check verifies exact file contents, XML source round trips and which scripts start enabled. See [testing](../tests/README.md) for engine checks.
