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

## Next step

The test arena is the next planned phase.
