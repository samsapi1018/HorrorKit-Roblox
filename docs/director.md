# Adaptive horror framework — experimental preview

Install Director, NoiseBus, EnemyBrain and Atmosphere as ModuleScripts in ServerScriptService/HorrorKit. Put DirectorDemo.server.lua in ServerScriptService as a Script. Use Studio's Tags property to tag humanoid NPC models HK_Enemy, patrol marker parts HK_Patrol, light containers HK_Flicker, and optional scare marker parts HK_Scare (with a developer-provided Sound). Set Blind=true on a hearing-only NPC. Use unanchored, correctly rigged NPCs and a navigable map.

The server samples player movement, health, proximity and enemy chase states. Director cycles Build, Peak and Recovery, schedules weighted events with cooldowns and pressure gates, and exposes tension/phase attributes for debugging. NoiseBus stores bounded recent sound events. EnemyBrain uses line of sight, field of view, sound memory, patrols and periodically recalculated Roblox paths. The sample does not spawn enemies automatically. Developers supply rigs, map, sounds and markers.

## Extension points
Register events with Id, Run(snapshot), optional Phase, Cooldown, Weight, MaxPressure and CanRun(snapshot). Call NoiseBus:Emit(position,radius,source) from trusted server gameplay code for doors, gunshots or objectives. Configure enemy speeds, damage, hearing, vision, memory, patrol points and agent parameters per rig.

## Known limitations
Experimental, not runtime-tested. No visual plugin, inventory, objective generator, networked flashlight, region-specific navigation or production profiling yet. The sample estimates pressure rather than measuring fear; it is a rules-based director, not machine learning. Patrol markers are shared in this example; use per-enemy lists for restricted floors. Test path failures, blocked corridors, blind enemies, event overlap, multiplayer and mobile performance before shipping.
