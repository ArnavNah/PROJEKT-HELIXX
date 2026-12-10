# PREJEKT HELIXX

Read [GAME_DESIGN.md](GAME_DESIGN.md) before changing gameplay, run progression, or art direction. It records the current game brief and the design decisions that are still open.

## Current architecture

| Path | Role |
| --- | --- |
| `project.godot` | Godot 4.7 project configuration. It selects GL Compatibility, Jolt Physics, and `res://scenes/main.tscn` as the entry point. |
| `scenes/main.tscn` and `scenes/main.gd` | `Main` owns the Inspector's Flight Profile setting. It places the helicopter from the live `PlayerSpawn` plus an exported height and starts the paired camera. `PreviewCamera` is available for development. |
| `scenes/levels/test_arena.tscn` | Reusable 1 km × 1 km graybox arena with four test zones, static colliders, four ground-level spawn markers, and its own lighting. |
| `scenes/levels/graybox_house.tscn` and `scenes/levels/graybox_bollard.tscn` | Reusable box-based structures instanced in the town and obstacle course. |
| `scenes/player/helicopter.tscn` | Reusable floating `CharacterBody3D` with a fuselage collider, downward ground sensor, camera target, and rotor animation. |
| `scenes/player/helicopter_controller.gd` | Shared horizontal flight, release braking, and collision-safe yaw. Dynamic Strike uses body-relative translation and manual yaw. Modern Arcade uses screen-relative translation and turns toward movement. |
| `scenes/camera/camera_rig.tscn` and `scenes/camera/camera_controller.gd` | Independent perspective rig with an interpolated position follow of `CameraTarget`. Dynamic Strike follows accepted body yaw and retracts the camera around buildings. Modern Arcade keeps its launch yaw. |
| `assets/models/helicopter_placeholder.tscn` | Original low-poly visual model instanced under the helicopter's `VisualRoot/ModelRoot`. |
| `addons/godot_ai/` | Godot AI and MCP editor tooling. The enabled plugin and the `_mcp_game_helper` autoload in `project.godot` belong to this add-on. |
| `.godot/` | Generated local editor and import cache. Keep it out of version control. |

Dynamic Strike is the default. W/S or Up/Down fly forward and back, A/D or Left/Right turn, and Q/E strafe. Modern Arcade uses WASD or arrows for screen-relative movement. Vertical flight, combat, missions, run generation, upgrades, and gameplay UI are still to be built.

## Development guidance

- Implement only the requested phase. Keep unrelated features and refactoring out of scope.
- Build gameplay in project-owned scenes, GDScript, and resources outside `addons/`. Keep edits to the Godot AI add-on scoped to tooling work.
- Prefer native Godot nodes. Author reusable objects and fixed layouts as `.tscn` scenes. Runtime systems may instantiate and arrange those scenes to vary insertion points, enemy spawns, and mission placement.
- As gameplay grows, use reusable scenes for the helicopter, enemies, and mission objects. Give run lifecycle, mission progress, horde spawning, and loadout state clear owners. Use Godot resources for tunable content once there is content to share or balance. These are starting points for the architecture.
- Prefer `.tres` files for reusable resources and expose gameplay tuning values with `@export` so they can be adjusted in the Inspector.
- For the helicopter, use metres, +Y up, −Z forward, and +X right. Keep the physical root at unit scale. Keep collider, ground sensor, and camera target directly under the physical root. Make model corrections, visual banking, rotor motion, and model-relative attachment placement under `VisualRoot`.
- Preserve the two defining parts of a run when changing the loop. Every run has a major mission objective, and changing insertion points and enemy spawns should affect the route or tactics.
- Treat the reference games as guides for feel and mechanics. Create original missions, maps, and assets for HELIXX.
- Obtain approval before changing the game vision.
- Design for PC and web using GL Compatibility. Avoid Forward+ requirements and expensive shaders. Keep dynamic lighting minimal.
- Use low-poly models and sharp, PS1-style textures. Use simple placeholders in gameplay phases until project assets are available.
- Use Godot AI MCP to inspect and verify the project. Report a test as passed only after running it and observing its result.
- After a gameplay change, run the relevant scene or main project in Godot and verify the affected behavior. For changes to run generation, try multiple runs and check that each starting position gives the player a viable path to the objective.
