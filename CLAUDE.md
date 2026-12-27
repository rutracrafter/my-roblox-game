# Swing obby (Roblox)

Design and scope: `docs/DESIGN.md`.

## Working here
- Script Sync mirrors `ReplicatedStorage/` and `ServerScriptService/` with the open Studio place. Edit scripts on disk, not through Studio tools.
- Only edit scripts while the place is open. If disk and Studio differ when the place opens, Script Sync silently stays off: `git stash`, reopen the place, then `git stash pop`.
- Parts, UI and settings are NOT in Git. Level geometry comes from `tools/build_level1.luau`, run in the Edit datamodel. Re-running it deletes hand edits to `Workspace.Level1`.
- File names set the script type: `.server.luau`, `.client.luau`, plain `.luau` for modules.
- Before using a Roblox API, check `get_best_practices` and the matching Roblox skill. Memory of Roblox APIs is often out of date.

## Architecture
- One entry script per side: `ReplicatedStorage/Main.client.luau`, `ServerScriptService/Main.server.luau`. Everything else is a module with `start()`.
- `MovementController` owns all character movement. On the ground the Humanoid moves the character; in every other mode it is in the Physics state and the controller sets velocity.
- The client owns its character's movement. The server owns progress (`CheckpointService`). Never let a client report a checkpoint.
- Every tuning number goes in `Shared/Config.luau`.
- Levels are tagged parts: `Swingable` (aim assist only; any solid surface can be swung from), `Checkpoint` (attributes `Order`, `Stage`), `Barrier` (no wall-running; the rope takes anything else first). `Order` restarts at 1 in each stage. A fall respawns you `KillDrop` studs below your last checkpoint.

## Before saying it works
- Playtest it. `tools/playtest_level1.luau` plays the whole level through the real input actions; run it on the client after any change to movement or the level. It must end with `FINISHED`.
- Check the Studio console for errors.
