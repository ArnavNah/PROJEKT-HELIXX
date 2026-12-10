# PREJEKT HELIXX

PREJEKT HELIXX is a 3D helicopter roguelike horde shooter. Each run drops the player into an operation with a major mission objective. They fly through escalating enemy pressure, customize their helicopter's weapons, and build up its capabilities while working toward the objective. Changing insertion points and enemy spawns make players rethink their route from run to run.

## Design references

| Reference | Influence on HELIXX |
| --- | --- |
| *Nuclear Strike* and *Soviet Strike* | The attack helicopter fantasy and operations built around specific tasks such as rescue, escort, and target destruction. |
| *Deep Rock Galactic: Survivor* | Completing objectives while swarms keep the player moving. |
| *Megabonk* and *Vampire Survivors* | Escalating horde pressure, in-run upgrades, and builds that develop over the course of a run. |
| *Brotato* | Customizing a weapon loadout and finding combinations that complement one another. |

## Run loop

1. Start at a variable insertion point with a helicopter loadout and a major mission objective.
2. Fly toward the objective, fight or evade enemy waves, and adjust the route as threats develop.
3. Choose upgrades and customize the weapon loadout as the run progresses.
4. Complete the major objective and any mission-specific finish condition. For example, a rescue operation could end when the helicopter delivers the crew to safety.

## Missions and replayability

- **Major objectives.** Each run has a clear objective that drives movement and determines mission success. Candidate objectives include rescuing a stranded crew, escorting a convoy, or destroying an installation.
- **Extra missions.** Optional objectives can give the player a reason to take a detour while the horde builds. Specific tasks and rewards can be designed once the core loop is playable.
- **Meaningful variation.** Vary the helicopter's starting location and where enemies appear. The changes should affect opening routes, combat pressure, or the way the player approaches the objective. Keep the mission achievable from the available insertion points.
- **Different builds.** Weapon selections and upgrades should support distinct ways to handle waves and reach the objective. Weapon slots, swap rules, upgrade timing, and the split between manual and automatic fire are open design decisions.

## Art direction

Use low-poly 3D geometry and sharp, PS1-inspired textures. Keep the helicopter, enemies, mission targets, and hazards easy to distinguish amid a large wave. Use placeholder assets during prototyping and incorporate the project's additional textures and assets as they become available.

## Suggested first playable

Build one compact test area with several valid insertion points, changing enemy spawns, and one major mission with clear success and failure states. Include a small set of weapons and at least one meaningful in-run upgrade choice. The playtest should show whether flying the helicopter feels good, whether horde pressure influences the route to the objective, and whether a second run plays differently.

Camera angle, flight controls, aiming, map generation, and progression between runs remain open for prototyping.
