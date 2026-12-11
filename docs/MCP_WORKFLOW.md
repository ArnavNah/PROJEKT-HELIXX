# Godot AI MCP workflow

## Choose the smallest check

Godot AI is configured for the project. For editor or runtime work, use the relevant available tools and check their current schema if needed. Read the [current handoff](../DEVELOPMENT.md#current-milestone), identify the owning scene or script, and verify the existing implementation before adding to it. Target the HELIXX project if multiple editors are available. If the issue involves existing errors, read the relevant editor or runtime diagnostics before editing so you can distinguish pre-existing errors from regressions.

For scene and Inspector changes, use editor operations when they provide useful scene context. Edit scripts and configuration directly when that is simpler. Use one editing path for each change. Work in the existing scene hierarchy and save affected scenes before testing their normal entry point.

## Verify the affected behavior

1. Run the affected scene or the main project. Reuse a verified baseline if the change could not invalidate it.
2. Inspect the smallest set of nodes and properties that proves the result. Prefer a short input sequence or a grouped query when available. Capture an image when appearance matters.
3. Check for new editor, script parse, and runtime errors relevant to the change. Stop temporary test runs that you started. If you used MCP for the test, verify the editor still responds with a targeted read after stopping. Leave any pre-existing play session under its owner's control.
4. Record the meaningful operations, results, and manual checks still needed in [DEVELOPMENT.md](../DEVELOPMENT.md). Report evidence at the level actually observed.

| Change | Focused verification |
| --- | --- |
| Flight | Check movement direction, velocity, heading, release, and any affected collision case. |
| Camera | Check startup, framing, follow, and orientation. Test a relevant obstruction or resize if affected. Use a capture when judging appearance. |
| Animation | Sample the animated node's runtime transform. Check the physical root and camera target when a visual child tilts. |
| Combat | Check the affected weapon, targeting, or damage behavior and any relevant regression. |
| Documentation | Read the document changes and inspect the Git diff. |

## Recover from a failed call

Use the specific error to check the editor session, runtime readiness, or advertised tool capability. Retry once a relevant condition changes. Use the existing configuration and avoid a reinstall unless a problem is traced to the installation. If MCP remains unavailable, use local Godot and direct file inspection for the checks they can prove. State which checks were blocked and how to reproduce them manually.
