# PREJEKT HELIXX

A 3D mission-driven helicopter roguelike horde shooter built in Godot.

## Open the project on another PC

Clone the repository so you can pull new work and follow the commit history. If you only want a snapshot, use **Code → Download ZIP** on [GitHub](https://github.com/ArnavNah/PROJEKT-HELIXX) and extract it.

```sh
git clone https://github.com/ArnavNah/PROJEKT-HELIXX.git
cd PROJEKT-HELIXX
```

If you already have a clone, run `git pull --ff-only` from the project folder to sync it before starting work. Commit and push work you want available on the other PC, then pull there.

1. In **Godot 4.8 stable**, import the checkout’s [project.godot](project.godot). Press **F5** to run the main scene. [Godot 4.8 download](https://godotengine.org/download/archive/4.8-stable/)
2. Open the same folder in Codex. Use the folder that contains `project.godot` and `AGENTS.md` as the workspace root.

Godot regenerates its `.godot/` cache on each PC. The Godot AI add-on ships with the project, and the home PC may need its own MCP connection. For historical captures stored on the work PC, use the written verification results in the development log.

## Resume development with Codex

Start with [AGENTS.md](AGENTS.md) for the project rules and the [current development state](DEVELOPMENT.md#current-milestone) for what’s implemented, verified, and awaiting approval. The [next task](DEVELOPMENT.md#next-task) is the active handoff. Use the [roadmap](ROADMAP.md) for upcoming phases, the [game design brief](GAME_DESIGN.md) for design decisions, and the [MCP workflow](docs/MCP_WORKFLOW.md) for editor and runtime checks.

Paste this into a new Codex chat on the home PC.

> Continue PREJEKT HELIXX from this checkout. Read `AGENTS.md` and the current-state sections of `DEVELOPMENT.md`. Summarize the current checkpoint, what has already been verified, and what still needs my approval. Use the **Next task** section to orient me. Wait for my requested change before editing gameplay or starting another phase.
