# PREJEKT HELIXX roadmap

See [DEVELOPMENT.md](DEVELOPMENT.md#current-milestone) for the latest evidence and [GAME_DESIGN.md](GAME_DESIGN.md) for scope and open decisions. The active checkpoint is the [Phase 2A combat stabilization playtest](DEVELOPMENT.md#next-task). Future milestones are planning context. Start one only when it is requested.

| Milestone | Status | Scope |
| --- | --- | --- |
| Phase 0 · Project setup and documentation | Verified | Repository, Godot project, and shared agent workflow. |
| Phase 1A · Project foundation and test environment | Verified | 1A-1 project baseline and 1A-2 graybox arena. Desktop checks are recorded. |
| Phase 1B · Helicopter scene foundation | Verified | Reusable helicopter, placeholder model, colliders, sensors, mounts, and rotor animation. |
| Phase 1C · Arcade flight controller | Hybrid handling and physical controller accepted for now | Legacy profiles and tilt, plus 1C-4 Hybrid Arcade with camera-relative flight, altitude control, travel heading and jink. |
| Phase 1D · Smooth follow camera | Integrated and verified · owner playtest pending | Hybrid camera starts by default, supplies movement yaw and responds to successful jinks. Desktop checks and limitations are in the handoff. |
| Phase 1D-2 · Camera preset comparison | Desktop verified · owner selection pending | F1 Original (default), F2 Hybrid Dynamic, V cycle. |
| Phase 1D-3 · Hybrid flight and camera tuning | Desktop verified · owner playtest pending | Wider Nuclear Strike view, faster Hybrid response, damped pitch and bank, and F3 controls for flight, tilt, orbit, and camera presets with per-PC debug saves. Playtest both camera presets, then record approved defaults or needed refinements. |
| Phase 1D-4 · Balanced flight and camera feedback | Flight and controller accepted for now · UI and camera follow-up | Review the H guide, performance display and camera feedback. Keep F3 available for tuning. |
| Phase 2 · Weapon systems and combat | In progress | Modular `WeaponData` resources, shared `TargetingSystem`, independent nose/wing hardpoints, instant hitscan, pooled ordnance VFX, moving test drones, tactical HUD, and dev-only combat benchmarking. |
| Phase 2A · Modular combat & stabilization | Implemented · owner playtest pending | Stabilized targeting raycast budget, `180°`/`270°`/`360°` turret arc math, cosmetic dispersion clamping, partial perfect-jink hook, and `36`/`50`/`100`/`200`-drone Combat Bench. Verify before Phase 3. |
| Phase 3 · Enemy AI and horde spawning | Pending | Add enemy behavior and escalating spawn pressure. |
| Phase 4 · XP and in-run progression | Pending | Add experience and in-run upgrade choices. |
| Phase 5 · Weapon customization | Pending | Let players choose and equip [wing weapons](GAME_DESIGN.md#weapons-and-loadouts) during a run and compare their trade-offs. |
| Phase 6 · Mission framework | Pending | Add major objectives and mission-specific completion conditions. |
| Phase 7 · Procedural run generation | Pending | Vary insertion and enemy spawns, and verify viable routes to objectives. |
| Phase 8 · First complete playable operation | Pending | Connect flight, combat, progression, and one objective with clear success and failure states. |
| Future phases | Pending | Procedural environments, content expansion, presentation, meta progression, optimization, and PC and browser releases. |
