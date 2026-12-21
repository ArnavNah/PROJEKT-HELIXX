# PREJEKT HELIXX

HELIXX is a 3D mission-driven helicopter roguelike horde shooter. The Strike games inform the flight fantasy and operations. The survivor and roguelike references inform wave pressure, upgrades, and loadouts. See [GAME_DESIGN.md](GAME_DESIGN.md) for the creative brief and open decisions.

## Start here

- Read this file and the current-state section at the top of [DEVELOPMENT.md](DEVELOPMENT.md#current-milestone). Read its history only when a past decision or test matters to the task.
- Read the relevant sections of [GAME_DESIGN.md](GAME_DESIGN.md) before changing gameplay, run progression, or art direction. Use [ROADMAP.md](ROADMAP.md) when planning or changing milestones and [docs/MCP_WORKFLOW.md](docs/MCP_WORKFLOW.md) for Godot editor, scene, and runtime operations.
- Reuse context already read in the same task. Inspect only the affected files and systems. Use the handoff to determine whether work is pending, partial, implemented, technically verified, manually approved, or needs refinement. Verify against source when the distinction affects the work.

## Scope and continuity

- Complete only the requested task or checkpoint. Keep the phase boundary and wait for explicit direction before beginning the next phase.
- Extend the existing implementation. Diagnose observed problems before rewriting anything. Preserve working architecture and avoid unrelated refactors, duplicate systems, speculative features, and repeated setup.
- Obtain approval before changing the game vision or approved decisions, introducing a dependency, or materially expanding the requested scope.
- Each run needs a major mission objective. Variation in insertion points and enemy spawns must affect routes or tactics while keeping the objective reachable.
- Create original missions, maps, and assets. Use low-poly shapes, sharp PS1-inspired textures, and readable silhouettes. Use placeholders during prototyping and create final assets when requested.

## Godot conventions

- Use **Godot 4.8 stable** for this project’s editor, runtime checks, and exports. Verify the executable or connected editor version if multiple Godot installations are available. The project uses GDScript, GL Compatibility, and Jolt Physics. PC is primary and web is planned. Keep dynamic lighting minimal and avoid Forward+-exclusive features and expensive shaders.
- Prefer native nodes, physics bodies, collision shapes, signals, and `AnimationPlayer`. Author reusable objects and fixed layouts in `.tscn` scenes. Runtime systems can place or combine these scenes for variable starts, spawns, and missions.
- Keep gameplay in project-owned files outside `addons/`. Use `.tres` for shared configurable content and `@export` for Inspector tuning. Give movement, mission progress, run lifecycle, spawning, and loadouts clear owners as those systems are added. Avoid unnecessary managers, singletons, and hardcoded tuning.
- Use 1 Godot unit per metre, +Y up, −Z forward, and +X right. For an unrotated visual pivot, negative X rotation lowers the nose and negative Z rotation lowers the right side. Verify the signs against the actual model hierarchy. For exponential follow or tilt smoothing, use the frame-rate-independent weight `1.0 - exp(-rate * delta)`.
- Keep the helicopter `CharacterBody3D` upright and at unit scale. Keep the fuselage collider, `GroundDetection`, and `CameraTarget` directly under the body. Keep model correction, pitch, bank, rotor pivots, and weapon attachment markers under `VisualRoot`. Keep rotor animation and camera tracking independent of the visual tilt. See the development handoff for current defaults.
- Keep `.godot/` out of version control. Scope `addons/godot_ai/` edits to tooling tasks.

## Verification and handoff

- The owner handles playtesting and verification by default. Conserve credits by reviewing the affected code and diff briefly. Skip automated testing, runtime inspections, screenshots and recordings unless requested. If asked to launch the game, launch it for the owner without an extra test pass. Use the [Godot AI MCP workflow](docs/MCP_WORKFLOW.md) for requested editor and runtime work.
- After gameplay changes, provide a short boxed checklist of controls, actions and expected results for the owner. Mark playtest verification pending until the owner reports back. For run generation, include checking several starts for a viable route to the objective.
- Report a test as passed only after observing its result. Distinguish measurements, visual inspection, and owner playtest approval. Fix regressions introduced by the task. Record any blocked check and the shortest way to reproduce it manually.
- Update the current-state handoff in [DEVELOPMENT.md](DEVELOPMENT.md) when implementation or verification changes. Update [ROADMAP.md](ROADMAP.md) when milestone scope or status changes. Edit this file for standing conventions and [GAME_DESIGN.md](GAME_DESIGN.md) for approved design decisions. Keep one home for each detail.
- Report what changed, the relevant files and decisions, observed checks, any limitations, and the task status. Include a next checkpoint when it is directly relevant to the handoff.
