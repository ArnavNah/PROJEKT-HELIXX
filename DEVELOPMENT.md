# Development

## Phase 1A-1 · Project setup complete

- Created `assets/models/`, `assets/textures/`, `assets/materials/`, `scenes/levels/`, `scenes/player/`, `scenes/camera/`, and `resources/`. Each was new and contains a `.gitkeep`.
- Set the default client area to 1280 × 720. The window uses Godot's default resizable behavior. Flight input actions are deferred to the flight controller phase.
- Kept GL Compatibility, Jolt Physics, `canvas_items` stretch with `expand`, and `res://scenes/main.tscn`. The Godot AI editor plugin and `_mcp_game_helper` autoload remain enabled.
- Updated the development guidance in `AGENTS.md`. Git already ignored `.godot/`. The ignore rules and tracked `.uid` and `.import` files needed no changes.

## Verification

- Godot 4.7.2 stable official (`ed1daf0bf`) had the project and `res://scenes/main.tscn` open. Godot AI MCP reported `PREJEKT HELIXX` and the single `/Main` node before testing and again after both final runs stopped.
- The configured main scene ran through Godot AI MCP before and after the changes. The baseline client area was 1152 × 648 and the final run reported 1280 × 720. The standalone Windows run also resized on both axes. Its outer bounds changed from 1282 × 752 to 1022 × 602 when dragging the right and bottom edges.
- No editor, startup, or runtime errors were observed in the baseline, the final MCP run, or the standalone Windows log. No known Phase 1A-1 issues.
- The baseline Git status showed `AGENTS.md` and `GAME_DESIGN.md` as pre-existing untracked files. The Phase 1A-1 diff covers the window dimensions, folder markers, and development documentation.
- Browser testing is pending a web export and browser run.

## Phase 1A-2 · Graybox test environment complete

The reusable `scenes/levels/test_arena.tscn` uses 1 Godot unit per metre and a 1,000 × 1,000 m ground plane. A painted perimeter encloses four 150 × 150 m zones with 330 m of open terrain between neighboring outlines. The layouts were sized for a future 10 m helicopter and a provisional 5–80 m flight envelope. `Main` instances the arena beside a temporary orthographic `PreviewCamera` with a 1,500 m far clip.

| Zone | Center (X, Z) in metres | Layout |
| --- | --- | --- |
| OpenFlightZone | −240, −245 | Painted H, approach markings, and no solid obstacles |
| UrbanZone | 240, −245 | Four through-streets, three 6 m houses, 12 and 14 m shops, 24 and 28 m apartments, and 42 and 52 m towers |
| AltitudeTestZone | −240, 235 | Labeled 3, 6, 12, 20, 30, 45, and 60 m blocks in one row with an open approach |
| ObstacleCourse | 240, 235 | Side walls, paired gates, alternating offset walls, and three exit bollards |

The arena uses native scenes, box collisions, a tiled StandardMaterial3D ground, and one DirectionalLight3D with a 1,050 m shadow distance and ambient light from WorldEnvironment. The houses and exit bollards are reusable scenes.

### Adjust the ground

1. In `test_arena.tscn`, set `GroundMesh.size` to the new width and depth and match `GroundShape.size` on X and Z. Keep `Terrain/Ground/Surface` at Y = 0 and center `Terrain/Ground/Collider` at minus half the collider thickness.
2. In `assets/materials/arena_ground.tres`, set UV1 Scale X and Y to width ÷ 100 and depth ÷ 100. `arena_grid.svg` covers 100 m per repeat and marks ten 10 m intervals per axis.
3. Resize and reposition the four 3 m strips under `Terrain/Perimeter`. The north and south strips span the full width. The east and west strips span the depth minus 6 m. Each strip center sits 1.5 m inside its edge. Recheck zone placement and `PreviewCamera` framing.

### Collider inspection and measured clearances

Godot AI MCP inspected the loaded native scene. The ground mesh and 1,000 × 2 × 1,000 m box met at Y = 0. All 25 structure meshes matched their enabled box colliders in size, center, and orientation, with their bases at Y = 0. The perimeter, streets, and starting mark were free of colliders.

| Spawn marker | Position (X, Y, Z) in metres | Nearest structure | XZ clearance |
| --- | --- | --- | ---: |
| PlayerSpawn | −240, 0, −245 | ApartmentsWest | 419.00 m |
| AlternateSpawn01 | 0, 0, −350 | RowHouseNW | 187.52 m |
| AlternateSpawn02 | −330, 0, 15 | Height3m | 214.46 m |
| AlternateSpawn03 | 325, 0, 15 | EastWall | 147.50 m |

- **Urban minimum 20 m.** ApartmentsWest to CornerShop, CornerShop to TowerEast, and CornerShop to ApartmentsSouth. The other through-street measured 22 m at its narrowest.
- **Obstacle course minimum 20 m.** WestWall to ExitBollardWest and ExitBollardEast to EastWall. The entry gap measured 32 m, the turns 46 m, the two inner exit lanes 24 m, and the staggered transitions 21.5–34.5 m.

### Physics queries

Ran 25 vertical structure rays and hit every expected body at its collider top. Four spawn rays and one perimeter ray hit Ground at Y = 0. Fourteen sampled passage cross-sections were clear. Helicopter collision behavior awaits a helicopter.

### Desktop checks and screenshots

- Godot 4.7.2 ran the saved `res://scenes/main.tscn` at 1280 × 720. `PreviewCamera` was active, all four corners projected inside the viewport, and all four were visible in the runtime screenshot.
- Empty-arena baseline on Intel Iris Xe Graphics with GL Compatibility. Five settled samples read 60, 60, 59, 59, and 60 FPS. The display reported 60 Hz, VSync was enabled, and `Engine.max_fps` was 0.
- The pre-edit editor and baseline run reported no errors. One transient texture-load error occurred during the first import. The reimport succeeded, the saved scenes loaded, and the final editor and runtime checks showed no new errors. After stopping, Godot AI MCP still read `PREJEKT HELIXX` and the `Main` tree.
- [Runtime overview through PreviewCamera](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1a-2/runtime-overview.png>)
- [UrbanZone close-up in the Godot editor viewport](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1a-2/urban-editor-close-up.png>)

### Next step

Pending approval, begin Phase 1B with a helicopter flight controller and use this arena for the first handling and collision tests. Browser testing remains pending a web export.
