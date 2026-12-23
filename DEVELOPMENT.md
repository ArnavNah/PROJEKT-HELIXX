# PREJEKT HELIXX — Development State

## Current milestone

**Phase 2A Polish · Step 2 — Hybrid Arcade movement.** Release drag now ramps from 3× to 6× below 35% cruise at default F3 braking (new Inspector multiplier 2×). The existing 1.5× counter-thrust also damps sideways and opposing momentum, up to 0.88/s at full input under normal conditions. Forward carry, 40 m/s cruise, 32 m/s² acceleration setting and saved tuning are unchanged.

Source and diff review only. Owner playtest pending. Above ground effect, check the estimated 1.25 s to 36 m/s and target 0.5–0.7 s from cruise to near-hover. Compare release, 90° turns and full reversal, then check hover, low flight, climb, descent and jink.

**Phase 2A Polish · Step 1 — Helicopter flight animation.** Hybrid Arcade only. Experimental VisualRoot defaults use 19° acceleration pitch, 10° cruise, 8° reverse, 11° braking flare, 17° lateral bank, 16° turn bank and a 32° combined limit before jink. The existing spring responds at 16/s for pitch and 15/s for roll, with 75% response on recovery and 90% on reversals. Reverse braking levels the nose. Turn bank builds earlier with speed.

Source and diff reviewed only. Owner playtest pending. Saved F3 tuning overrides defaults. Reset **Forward lean** and **Banking** separately to preview without saving. Check acceleration, cruise, forward and reverse stops, sustained and opposite turns, climb, dive and jink.

**Phase 2A Maintenance & Safe Cleanup.** Implemented and inspected via source, diff, reference checks, and Godot 4.8 MCP scan/reload (zero new editor errors). Owner playtest pending.

- **Combat Bench lock cleanup & pacing guards:** [FlightControls](scenes/camera/flight_controls.gd) now discovers `WeaponHardpoint` nodes via GDScript `is WeaponHardpoint` instead of `find_children(..., "WeaponHardpoint")` (which only matches native engine classes), releases all hardpoint locks and feedback lock slots **before** detaching benchmark drones, and guards `_pacing_summary()` / duration divisions against empty or zero-duration samples. [GunFeedback](scenes/combat/gun_feedback.gd) adds `clear_locks()` and guards `get_global_transform_interpolated()` with `is_inside_tree()` and `is_targetable()`.
- **Geometry- and altitude-aware Combat Bench spawning:** [FlightControls](scenes/camera/flight_controls.gd) validates deterministic bounded candidate slots (including 6 patrol-orbit samples) against world geometry, terrain floor, arena bounds, helicopter clearance, weapon reach, and weapon pitch limits during setup before the warm-up/measurement window, with a roof-cleared fallback that always preserves the requested drone count (`36`/`50`/`100`/`200`).
- **Surface-raycast scorch placement:** [BattleAftermath](scenes/combat/battle_aftermath.gd) casts a downward world ray (within `max_scorch_drop_m = 9.0 m`) on destruction to place scorches on actual rooftops or terrain aligned to surface normals, avoids placing scorches inside buildings, and skips ground scorches for high-altitude mid-air kills while preserving airborne explosions, rings, debris, sparks, and smoke.
- **Inactive legacy `CameraRig` hygiene:** [CameraController](scenes/camera/camera_controller.gd) now stays idle in `_ready()` and only connects viewport `size_changed` and physics processing when `start_tracking()` is called for a legacy profile, preserving all flight profiles unchanged.
- **Safe Group 1 cleanup:** Migrated [nose_gun.tscn](scenes/combat/nose_gun.tscn) directly to [weapon_hardpoint.gd](scenes/combat/weapon_hardpoint.gd), deleted unused `machine_gun.gd` (+ `.uid`), `nose_gun.gd` (+ `.uid`), and 7 redundant `.gitkeep` files in populated tracked directories, and removed unused `shake_on_kill`/`play_kill_shake()` from [HybridCameraRig](scenes/camera/hybrid_camera_controller.gd) and legacy `track()`/`pop_damage()` wrappers from [GunFeedback](scenes/combat/gun_feedback.gd). All Group 2 items (`warning_telegraph.*`, legacy profiles/`CameraRig`, legacy input actions, `project.godot` bindings, `TempTiltDebug`, `PreviewCamera`, `CLAUDE.md`, active assets/licenses, `addons/godot_ai/`) were intentionally retained.
- **Remaining limitations:** Keyboard `InputMap` `"device": 16` entries in [project.godot](project.godot) were intentionally left unchanged per maintenance scope; dense urban pockets during 200-drone benchmarks may still cause occasional drone patrol overlap on fallback slots; runtime feel and benchmark behavior await owner F5 playtest.

**Phase 2A Polish 2 · Arcade gunfire and targeting accuracy.** Implemented and inspected via source, diff, resource-reference check, and Godot 4.8 MCP filesystem scan / scene reload (zero new editor errors). Owner playtest in F1 and F2 pending.

- **Automatic aiming & bracket accuracy:** [WeaponHardpoint](scenes/combat/weapon_hardpoint.gd) now tracks directly from the barrel bore axis (`_pivot.global_position`), preserves yaw safely near vertical poles, syncs barrel recoil and muzzle transforms before spawning flashes and tracers, and falls back to a direct target sightline ray within `aim_tolerance` so distant and fast-crossing drones fire without hesitation while world cover and aircraft-hull obstruction checks remain enforced. [TargetingSystem](scenes/combat/targeting_system.gd) tests aircraft self-occlusion from the projected muzzle offset (with `hit_from_inside = true`) so low-altitude upward shots no longer falsely self-occlude on the fuselage collider while hull-crossing shots remain blocked. [GunFeedback](scenes/combat/gun_feedback.gd) renders green brackets strictly for valid firing solutions (aligned with hysteresis + unobstructed) and amber brackets during acquisition, alignment, or obstruction. [wing_weapon.tscn](scenes/combat/wing_weapon.tscn) adds a low-poly articulated under-pod autocannon barrel (`Pivot/BarrelGroup`) that slews and recoils in line with the muzzle without modifying [helicopter_placeholder.tscn](assets/models/helicopter_placeholder.tscn) or mount coordinates.
- **Larger visible tracers:** [CombatVfx](scenes/combat/combat_vfx.gd) and [tracer_round.gdshader](assets/materials/tracer_round.gdshader) render 6-sided tapered projectiles with a distinct bright pointed nose, white-hot center, and saturated yellow-orange outer sheath/tail (`~2.25×` thickness and `1.5×` length on the chin gun; visibly heavier `~3.06×` thickness and `1.7×` length on wing autocannons; `0.065–0.095 s` cosmetic flight duration) while keeping hitscan damage instant and preventing tracers from overshooting the impact point.
- **Animated multi-stage muzzle flashes & ~1.5× impacts:** [MuzzleFlash](scenes/combat/muzzle_flash.gd), [nose_gun.tscn](scenes/combat/nose_gun.tscn), and [wing_weapon.tscn](scenes/combat/wing_weapon.tscn) drive a 4-stage low-poly flash (`0.060 s` chin / `0.074 s` wing, `2.15×` / `2.55×` scale): immediate white-yellow core bulb, rapidly expanding per-instance angular starburst ([ordnance_flash.gdshader](assets/materials/ordnance_flash.gdshader)), orange flame lance + 4 directional spikes, and sharp contraction across 4 randomized shape variations so sustained fire flickers cleanly without dynamic lights or camera shake. Pooled impacts scale `~1.5×` (`1.8×` on wing cannons) with deep-orange outer tip contrast and a short cosmetic arrival split (`impact_arrival_fraction = 0.72`) separating muzzle blast from hit sparks on non-lethal shots. Visual tuning is exposed in [WeaponData](resources/weapons/weapon_data.gd), [standard_machine_gun.tres](resources/weapons/standard_machine_gun.tres), [wing_autocannon.tres](resources/weapons/wing_autocannon.tres), [CombatVfx](scenes/combat/combat_vfx.gd), and [MuzzleFlash](scenes/combat/muzzle_flash.gd); weapon damage, fire rate, reach, firing arcs, helicopter physics, and camera settings are unchanged.

**Phase 2A Polish 3 · Damage numbers and kill feedback.** Implemented and reviewed in source and diff. Owner playtest pending.

- **Phase 2A Polish 3 · Damage numbers and kill feedback (animation refined).** [GunFeedback](scenes/combat/gun_feedback.gd) now replaces per-frame lane-snapping with smooth damped ballistic arcs and spawn-time-only anti-overlap fanning (zero mid-flight teleporting/jitter). Normal hits (`22 px`, `25 px` at `>= 32` total, `0.62 s`) pop in snappily (`0.42× → 1.28× → 1.0×`) with a brief white hit-flash, subtle relaxing tilt, drop-shadow + `4 px` outline, and `0.20 s` hit-merge window (`0.32 s` cap) with rhythmic micro-bumps. Kills (`32 px`, `0.85 s`, ordnance gold) pop higher (`1.44×` peak) and hold cleanly at their apex before fading and tapering out. Pooled recycling (`36` default), `life_id` separation, offscreen culling, and kill-on-top paint order are preserved. Owner playtest pending.

**Phase 2A Polish 1 · Movement smoothness and frame pacing.** Implemented with source and diff review only. Owner playtest and frame-time measurements pending.

- Flight, banking, moving drones and the priority-10 follow camera stay on physics ticks with native interpolation. Rotor animation now uses the physics clock too. Horizontal follow no longer adds a second vertical delay during climbs or dives. Physics frequency, VSync, frame cap, flight tuning, view angles and FOV are unchanged.
- Lock brackets, radar and the jink arc use render-frame transforms. Radar projection follows the displayed camera heading. The HUD caches the roster between target additions and removals, checks targetability on draw and reuses lock bookkeeping. Target selection and weapon effects remain outside this change.
- **F3 → Shake → Rotor vibration** defaults to 25% on a fresh profile or shake reset. Existing saves retain their value, including 100%. Adjust this slider alone to compare 0%, 25% and 100% without resetting other shake preferences.
- **F3 → Test FPS** and **Combat bench** report average FPS, 1% low FPS, mean frame time, P99 and worst frame time on screen and in the console. Both capture wall-clock intervals between render callbacks for 10 s. Combat excludes its 1.5 s warm-up. The 1% low is 1,000,000 divided by the mean microseconds of the slowest 1% of frames (rounded up). P99 uses nearest rank. Samples are sorted once after timing ends.
- These measurements cannot isolate GPU, display presentation or driver stalls. Combat scans, particle bursts and first-use rendering costs can still cause spikes. No before/after performance gain has been measured.

**Phase 2A Refinement · Combat Fixes and Stabilization — implemented, code/MCP inspection complete, owner playtest pending.** The arena and helicopter retain their clean graybox look while stabilizing targeting performance, turret arc mathematics, cosmetic dispersion clarity, perfect jink timer infrastructure, and development-only combat benchmarking without changing gameplay defaults, controls, camera presets, or flight tuning.

**Modular combat architecture:**
- **Data-driven `WeaponData` & `WeaponModifiers`:** [weapon_data.gd](resources/weapons/weapon_data.gd) defines ballistics, firing arcs, pitch clamps, `cosmetic_dispersion_deg` (visual-only impact offset, keeping backward-compatible `dispersion_deg` alias), tracer styling, and loadout trade-offs. Prototype defaults are unchanged: [standard_machine_gun.tres](resources/weapons/standard_machine_gun.tres) (20 mm Chin Gun: 8 dmg, 12 shots/s, 65 m, 180° arc, `cosmetic_dispersion_deg = 0.65`) and [wing_autocannon.tres](resources/weapons/wing_autocannon.tres) (Wing Autocannon Pod: 14 dmg, 4.5 shots/s, 72 m, 130° arc, `cosmetic_dispersion_deg = 0.9`, phosphor gold-white tracers). [WeaponModifiers](scenes/combat/weapon_modifiers.gd) applies run-level multipliers over immutable `WeaponData` base stats.
- **Shared targeting & raycast budgeting:** [TargetingSystem](scenes/combat/targeting_system.gd) (`process_physics_priority = 4`) collects all `gun_targets` once per 75 ms into reusable candidate/score pools and reusable raycast queries. Idle hardpoints honor the 75 ms scan interval instead of rescanning every physics tick, while destroyed or invalidated targets are released immediately. Each weapon's visibility checks use a configurable `visibility_raycast_budget` (default 6 candidate LOS checks per scan), prioritizing the current valid target, pre-filtering/scoring candidates by distance, arc, pitch and split-fire claim penalty (`+22%`), and rotating across obstructed candidates on subsequent scans with a short blocked cooldown (`0.25 s`) so permanently obstructed near targets cannot starve visible targets. Final firing obstruction checks remain independent of the visibility budget.
- **Independent hardpoints & turret arc math:** [WeaponHardpoint](scenes/combat/weapon_hardpoint.gd) drives `NoseGun` (`180°`), `WingGunLeft` (`130°`), and `WingGunRight` (`130°`) independently on [helicopter.tscn](scenes/player/helicopter.tscn) (`LeftMount`/`RightMount` at `±2.48, -0.77, 0.11`). Aiming supports `180°`, `270°` and `360°` configurations cleanly: unrestricted `360°` mounts take shortest-path yaw across `-180°/+180°`, restricted arcs stay inside mechanical stops without sweeping through rear blind zones, vertical flyovers preserve yaw cleanly, `ChinGun` stays pinned to `VisualRoot` through bank/pitch/jink, and final firing checks prevent shooting through world cover or the helicopter fuselage (layer 2).
- **Instant hitscan, cosmetic dispersion & pooled VFX (zero shooting camera shake):** Guaranteed instant hitscan damage fires on launch. Cosmetic impact offsets are clamped inside target bounds (`0.85 × lock_radius`) and rejected if world cover intervenes. [CombatVfx](scenes/combat/combat_vfx.tscn) pools moving tracers, hard-edged military ordnance impact starbursts ([ordnance_flash.gdshader](assets/materials/ordnance_flash.gdshader)), expanding shockwave rings ([shockwave_ring.gdshader](assets/materials/shockwave_ring.gdshader)), and angular shrapnel shards, plus pool usage/exhaustion telemetry. Shooting has zero camera shake (shake remains jink and hard wall impacts only).
- **Composable hurtbox, moving drones, aftermath & merged damage numbers:** [CombatTarget](scenes/combat/gun_target.gd) (`Area3D` hurtbox on layer 3) supports 5 static [TestDummy](scenes/combat/test_dummy.tscn) plates and 4 patrolling [TestDrone](scenes/combat/test_drone.tscn) targets (2 in OpenFlightZone, 2 in UrbanZone) with pure-white unlit hit-flash silhouettes (`#FFFFFF`, 75 ms), physical recoil, and pooled [BattleAftermath](scenes/combat/battle_aftermath.tscn) 6-spike detonation flashes, blast rings, chunky low-poly fireball-to-charcoal smoke spheres, debris, and scorch marks. [GunFeedback](scenes/combat/gun_feedback.gd) draws damage totals and secondary lock brackets for split wing targets. A reusable [WarningTelegraph](scenes/combat/warning_telegraph.tscn) scene is staged for Phase 3 enemy attacks.
- **Updated helicopter movement & partial perfect jink infrastructure:** [HelicopterController](scenes/player/helicopter_controller.gd) retains accepted Hybrid flight tuning with tail-whip heli drift, subtle combat nose bias, collective pitch kick, transient vertical camera lag in [HybridCameraRig](scenes/camera/hybrid_camera_controller.gd), low-altitude ground-effect boost below 8.5 m AGL (`LOW+`), and jink (`2.5 s` cooldown, `0.35 s` i-frames, pooled cyan ghost afterimages). Perfect jink (`trigger_perfect_jink()`, `+45%` fire rate for `2.0 s`) is **partially implemented**: invulnerability and boost timers decay reliably across all profiles, the multiplier returns to `1.0` on expiry, and activation is locked to at most once per active jink i-frame window without stacking; automatic close-call trigger detection remains deferred until Phase 3 enemy attacks exist.
- **Tactical HUD & dev-only Combat Bench:** [TacticalHud](scenes/ui/tactical_hud.tscn) (`layer = -1`) renders the bottom-left camera-aligned corner radar, right-side altitude ladder, and near-craft jink arc without overlapping F3/F4/H. **F3 → Combat bench (`36` / `50` / `100` / `200`)** runs a development-only 1.5 s warm-up + 10 s benchmark isolated from permanent practice targets (pausing permanent target respawn timers and maintaining a constant active drone population via immediate relocation on kill, preventing overlapping runs, and restoring permanent targets on completion).

**Phase 2A final hotfix · Combat Bench accuracy.** Implemented and reviewed in code and diff only. Owner playtest pending. The earlier MCP inspection predates this hotfix.

- A lethal hit increments the hurtbox's destruction count before callbacks can refill health. The firing weapon confirms the kill once, retains gold feedback and the destruction signal, and releases shared claims and locks. The old position is excluded until the next candidate scan.
- The six-check budget counts candidate evaluations. Each casts one visibility ray plus a hull ray if the candidate is hit. Firing validation is excluded. Both counters reset after warm-up and use measured elapsed seconds.
- The display and console report selected population, living benchmark hurtboxes and valid candidates in the latest 140 m scan separately. Final counts are snapshots before cleanup, not run averages. A relocated drone can briefly be absent from candidates. Timing, pool statistics and rendering at 1280 × 720 still need an owner run.

**Placeholder weapon model physical limitations:**
- `ChinGun` in [helicopter_placeholder.tscn](assets/models/helicopter_placeholder.tscn) is a single rigid mesh node without separate azimuth collar and elevation trunnion pivots; steep elevation tilts the collar with the barrel, and arcs above `180°` would visually intersect the lower fuselage.
- `LeftRocketPod` and `RightRocketPod` remain static forward-facing placeholder meshes on [helicopter_placeholder.tscn](assets/models/helicopter_placeholder.tscn); [wing_weapon.tscn](scenes/combat/wing_weapon.tscn) attaches a simple articulated under-pod placeholder autocannon barrel so off-axis wing fire aligns visually with barrel recoil, flashes, and tracers within the `130°` arc, while steep inward angles across the hull remain blocked by the aircraft self-occlusion raycast.

## Next task

Owner playtest in Godot 4.8 with F5. Compare matched routes and settings before proceeding.

- [ ] **Arcade gunfire & aiming (both F1 and F2 cameras, all 3 weapons):** Hover and fly past static plates and moving drones, banking, climbing, diving, orbiting the camera, and jinking (`Left Shift`). Verify `NoseGun`, `WingGunLeft`, and `WingGunRight` track smoothly with zero hesitation or lock flicker, articulated wing barrels aim/recoil cleanly in line with flashes and tracers, green brackets indicate valid firing solutions and amber indicates acquisition/obstruction, no shots pass through buildings or the helicopter hull, larger white-hot/yellow-orange tracers read clearly (wing rounds visibly heavier), animated multi-stage muzzle flashes pulse distinctly during sustained fire with zero camera shake, and ~1.5× impacts pop clearly against gray terrain and buildings.

- [ ] In F1 Nuclear Strike Original and F2 Hybrid Dynamic, hover near a plate and follow a moving drone. Check short cream totals and one larger gold total per visible kill. Orbit across the screen edges and check for clipping or false edge indicators.
- [ ] Use F3 → Combat bench at 36 and 200 drones. Watch nearby simultaneous kills for distinct gold totals. Check that each stays at its original impact through immediate respawn and the next life starts with fresh damage.

- [ ] Compare hover at 0%, 25% and 100% rotor vibration. Fly straight, make sharp turns, orbit with the mouse or right stick and skim low, then climb and descend. Check both views for steady terrain motion, bank, rotor motion and camera recovery.
- [ ] Compare 36 and 200 drones on the same route. Watch lock brackets and radar while orbiting. Compare average FPS, 1% low, mean, P99 and worst frame times, especially during bursts.

- [ ] **Targeting & cover:** Hover on spawn and fly into the Urban zone. Confirm the chin gun (`180°`) and wing pods (`130°`) acquire and split fire smoothly, never shoot through buildings or the helicopter fuselage, and reacquire cleanly when targets move behind/out of cover.
- [ ] **Turret alignment & cosmetic dispersion:** Bank, pitch, dive, fly directly over targets, and jink (`Left Shift`) while firing. Confirm the chin gun stays pinned cleanly and cosmetic impact jitter stays on the target without clipping through nearby walls.
- [ ] **Ordnance VFX & merged numbers:** Confirm pure-white target hit-flashes, hard-edged ordnance starbursts, blast rings on hot/wing hits, chunky detonation fireballs/smoke, merged climbing damage numbers turning gold on kill, and **zero shooting camera shake**.
- [ ] **Combat Bench presets.** Run F3 → Combat bench at 36, 50, 100 and 200. Check the 1.5 s warm-up and 10 s measurement, gold kills and clean retargeting. Fly beyond 140 m of the drones and check that candidates fall while active drones stay at the selected count. Compare screen and console, including checks/s ≤ rays/s ≤ twice checks/s. Confirm overlapping starts are blocked and permanent targets return afterward.
- [ ] **F3 → Flight → Movement → Jink cooldown.** Adjust 0.5–10 s between starts in 0.1 s steps. Changes count elapsed recharge time. Save stores the setting locally. Movement Reset and Apply balanced flight restore 2.5 s. Code review only, owner playtest pending. Check Left Shift or A/Cross against the HUD arc, adjust mid-recharge, then save and restart.
- [ ] **Existing controls & flight defaults:** Confirm `WASD`/arrows/gamepad, `Space`, `C`/`Ctrl`, `Left Shift`, mouse/`Q`/`E` orbit, `F1`/`F2`/`V`/`L`, `F3`, `F4`, `H`, and flight feel remain unchanged.

## Phase 1D-4 handoff

Keep F3 enabled during testing. Camera preferences, visual effects and debug UI checks remain available for follow-up.

**Debug display.** The lower-right strip starts with FPS and mean frame time sampled every quarter second. F4 cycles through detailed, hidden and compact views. Details show horizontal speed, altitude above arena zero, draw calls and Godot static memory. **F3 → Test FPS (10 s)** closes the menu and measures average FPS, slowest frame and peak horizontal speed during manual flight. F4 clears the result after the run. The compact UI and measurements have had code review only. Owner verification is pending.

**Hybrid test controls.** H toggles the keyboard and controller guide independently of F3. The connection indicator reports gamepad detection only. The left stick and D-pad use the same Hybrid flight and reverse code as the keyboard. Right stick left/right orbits the camera. Both sticks have a 20% deadzone. New bindings use RB/R1 to climb, LB/L1 to descend, A/Cross to dodge and Y/Triangle to cycle views. The F3 menu uses the mouse. Sensitivity and return controls are under Orbit.

**F3 → Flight → Apply balanced flight** restores the Hybrid movement, banking and pitch defaults together. Cruise stays at 40 m/s with 32 m/s² base acceleration, 3× braking and 10° sustained lean. **F3 → Shake** toggles both cameras' jink and impact feedback and adjusts its intensity from 0–200%. Reset shake restores enabled at 100%. Save persists the settings on this PC.

Godot 4.8 at 60 Hz measured 40 m/s cruise, 10° lean and 12.92 m stopping travel. The 0.10 m jink impulse fades in about 0.17 s. Impacts above 10 m/s into a surface trigger a separate pulse capped at 0.075 m at default intensity. A wall test produced a single impulse. Isolated settings checks covered disable, save, reload and reset. Godot AI MCP confirmed the active movement and shake settings in the running main scene.

Hybrid banking now eases through reversals and uses 70% of the bank response when leveling out. In a 60 Hz right turn release test, visual roll went from -18.05 degrees to -0.84 degrees in 0.6 s and -0.05 degrees in 1 s. The body and CameraTarget stayed upright. Both presets now have continuous rotor vibration that softens at speed. At 1280x720 the projected target moved about 1.04 px peak to peak vertically at hover in both presets and 0 px with **F3 / Shake / Rotor vibration** at 0%. Godot AI MCP confirmed the live slider at 100%.

Hybrid control VFX prototype. The existing half-second jink now eases into and out of the roll. Two tapered wingtip trails follow the roll and appear more faintly in fast banks. Godot 4.8 at 60 Hz showed zero strips in straight flight and at a 3.7 degree bank, two at 9.8 degrees in the same turn, and zero after recovery. A rendered jink capture showed both arcs. The body and CameraTarget stayed upright in the sampled roll.

Rotor wash and contact sparks use world-space CPU particles in FlightEffects. The textured prototype uses smoke, light and flare sprites from [Kenney Particle Pack](https://github.com/Calinou/kenney-particle-pack/tree/ab7086639ee73be31abd87feb21bf1402d4e8144) under CC0 in assets/textures/kenney_particles. A project shader aligns glowing streaks to velocity. Desktop GL captures showed textured dust and a single burst on impact. Web appearance is untested. Dust fades out by 12 m above the surface detected by GroundDetection, including flat roofs. Godot 4.8 GL Compatibility rendered dust at 4 m and stopped emission at 14.9 m. A 30.4 m/s test wall hit produced one visible spark burst directed away from the contact, with no repeat while pushing.

Camera feedback now uses 30% of the previous hover vibration and half the previous pulse amplitudes. **F3 / Shake / Smooth sway** adds slow drift without changing movement yaw or tilting the horizon. Default and reset are 0%. At 50% with vibration isolated out, the target traveled 8.67 px horizontally peak to peak at 720p with zero camera roll. The master toggle stopped drift and an isolated save and reload restored 50%.

Hybrid reverse flight now keeps the nose facing forward while backing up, braking and switching back to forward thrust. At 60 Hz, simulated keyboard and controller reverse actions moved the helicopter 32-33 m backward in 80 ticks with no heading flip. Both stopped on release and transitioned to forward flight with Stay behind on and off.

Hybrid idle hover moves only VisualRoot. Inspector controls under Hybrid Tilt and Bob / Idle Hover set the defaults of ±0.28 m lift, ±0.14 m sideways sway, ±2.2° corrective bank and ±1.4° pitch. A Godot 4.8 test at 60 Hz measured those ranges through a full cycle with no movement of the body, collider, GroundDetection or CameraTarget and no wing trails. Hover weight fell below 1% after half a second of forward, reverse, climb, descent or jink input and returned above 99% after settling. A seven-second gameplay capture confirmed the visible motion.

### Optional Phase 1 follow-up

Playtest Hybrid Arcade in Godot 4.8 with a fresh **F5** launch. Check the active values in **F3** before comparing runs. A saved `user://flight_test.cfg` can override the project defaults. F1 selects Nuclear Strike Original, F2 selects Hybrid Dynamic, and V cycles between them.

- [ ] **Flight effects.** Use C to descend for dust and Space to climb. Check a hard wall hit for sparks and try Smooth sway at 30%. Compare Left Shift rolls and fast banks in F1 and F2. Check trail visibility against rooftops and the ground.
- [ ] **Flight feel.** Watch the idle hover in F1 and F2, then try a short forward tap, sustained forward flight, release, reversal, and quick lateral corrections. Judge the initial nose dip, cruising lean, braking flare, and transition back into hover.
- [ ] **Shake.** Compare Left Shift jinks and hard wall contact with shake on and off. Compare hover and cruise in both presets at 0% and 100% rotor vibration. Check gentle wall contact for unwanted pulses.
- [ ] **Camera feel.** Compare both presets on the same route between ApartmentsWest and TowerEast. Orbit during movement and compare **Stay behind helicopter** on and off. Try the F1 position lock, return delay, and return speed. Watch the helicopter silhouette during camera recovery and a jink near a wall.
- [ ] **Debug UI.** Check all five F3 tabs, toggle H, cycle F4 and run Test FPS while flying. Check the countdown and the three final measurements.
- [x] **Physical controller.** The owner playtested and accepted controller handling.
- [ ] **Controls guide.** Check the connection indicator on plug and unplug. Compare the H guide with the actual bindings.
- [ ] **Save and restart.** Save one preferred tuning set with F3, stop and relaunch, then confirm the values, camera preset, and switches return. The save belongs to this PC. Record the preferred values so they can be reviewed for project defaults.

Record approval or the specific refinement needed, with the input device, preset, location, input sequence, and relevant F3 values. Update project defaults after the owner approves the values. See the [roadmap](ROADMAP.md).

### Phase 1D-3 implementation and checks

**Hybrid banking refinement.** VisualRoot now uses critically damped roll with Hybrid Roll Response at 12/s. Releasing movement returns the bank to level without treating braking as opposite steering. In a matched Godot 4.8 desktop replay at 60 Hz, peak roll rate on a mid-turn stop fell from 116°/s to 67°/s. A seven-tick right tap no longer produced a 2.4° left rebound. Body transforms, velocity, camera transforms and pitch produced the same trace hash across 727 ticks. [Banking preview](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/banking.mp4>) shows turns, a tap and orbit steering. Owner playtest pending.

**F3 → Save.** Debug builds restore movement, banking, forward lean, camera selection, both presets, position lock and rear follow from `user://flight_test.cfg` before flight. Changes and resets stay temporary until saved. Project resources remain unchanged. Two Godot 4.8 desktop processes using an isolated file confirmed all four movement values, both cameras, switches and banking survived restart. An unsaved speed edit did not.

**F3 → Forward lean.** Acceleration pitch adds nose-down tilt, Cruising angle sets sustained forward lean and Braking pitch raises the nose on deceleration. The three sliders span 0–30° and share the existing tilt cap with roll. Smoothing (0.13–1 s) sets time to reach 90% of a steady target from rest. Godot 4.8 desktop tests confirmed live edits, tab switching and restart with 21°, 6°, 14° and 0.42 s. Reset lean restored the original pitch values while retaining speed, banking and FOV edits.

**F3 → Camera → Both cameras.** Save includes mouse and right-stick sensitivity (0.1–3×), return speed (0.1–4×) and return delay (0–3 s in 0.05 s steps). Reset controls restores 1× and 0.75 s. With Stay behind helicopter enabled, delay sets the wait after manual orbit and speed sets how quickly the camera recenters. Godot 4.8 restored a saved 1.25 s across launches. At 60 Hz in rendered flight, delays of 0, 0.75, 1.25 and 3 s began returning after 1, 45, 75 and 180 ticks. One accelerated test logged a Jolt job limit warning that did not recur with rendering enabled. Physical controller testing remains pending.

**F3 → Movement & banking.** Top speed sets normal cruise and the camera's speed reference. Acceleration sets base thrust before the existing multiplier and limits. Braking scales drag on release. Turn smoothing is the yaw rate response time in milliseconds. Higher values soften turns. Reset movement restores just these four defaults. Desktop tests confirmed both tabs fit at 1280 × 720, each slider affected flight, and resetting movement preserved camera and banking edits. At 56 and 200 ms smoothing, the same 16-tick right input turned the body 25.9° and 12.7° respectively.

**F3 → Banking.** Lateral bank and Turn bank set the angle contributions from sideways acceleration and turning at speed. The combined tilt cap still applies. Smoothing is the time in seconds to reach 90% of a steady bank from rest. Higher values feel softer. Reset banking restores the helicopter's project defaults independently of Reset camera. Godot 4.8 desktop checks covered slider clicks in flight, zero and nonzero roll, preset switching, reopening F3 and independent resets.

**Hybrid forward lean.** VisualRoot pitch now uses a damped spring, a stronger initial dip, a shallower cruise angle and a braking flare that fades near hover. In Godot 4.8 at project defaults, nose-down pitch peaked near 18° and settled to 8° after 3 s, previously 15.5° and 13.8°. Braking raised the nose about 11° before leveling. Across 767 ticks of starts, stops, a tap, reversal and turn, body transforms, velocity and camera traces matched the previous controller. Roll matched to 0.00001 rad. [Gameplay and side-view preview](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/pitch.mp4>). Owner feel check pending.

### Phase 1D-3 measurements

Godot 4.8 stable, 60 physics ticks/s, scripted input in the configured main scene. Compared with 44ef3be using the same local helicopter model. The screen footprint is the projected ModelRoot mesh bounds at 1280 × 720, excluding rotating blades. Heading times end within 5° of the requested direction. Reversal measures the first change of velocity sign.

| Measurement | Before | After |
| --- | ---: | ---: |
| Vertical FOV | 48° | 56° |
| Rest elevation / range / horizontal | 40° / 40 m / 30.64 m | 40° / 40 m / 30.64 m |
| Marker across / down | 50% / 58% | 50% / 58% |
| Model bounds | 122 × 161 px | 103 × 135 px |
| View width at marker depth | 63.16 m | 75.35 m |
| Speed at 0.10 / 0.25 / 0.50 / 1 s (m/s) | 2.69 / 8.82 / 17.52 / 28.38 | 4.18 / 12.32 / 22.36 / 32.85 |
| Time to 20 / 36 m/s | 0.60 / 1.82 s | 0.43 / 1.33 s |
| Speed at 6 s | 39.98 m/s | 40.00 m/s |
| Stop time / travel | 1.30 s / 16.27 m | 1.32 s / 13.32 m |
| Reversal / 180° heading | 0.75 / 2.07 s | 0.60 / 1.60 s |
| 45° / 90° heading | 1.85 / 2.17 s | 1.35 / 1.60 s |
| Peak yaw rate | 154.70°/s | 200.53°/s |
| Nose down at 0.10 s / cruise | 4.53° / 13.75° | 7.33° / 13.75° |
| Peak braking nose up / 90° bank | 10.66° / 17.30° | 10.30° / 20.25° |
| Maximum jink | 64 m/s | 64 m/s |

- From rest, forward, right and diagonal taps of 0.10 and 0.25 s traveled 1.56 and 4.53 m through settling. A 0.50 s tap traveled 11.58 m forward or sideways and 11.14 m diagonally in the street. Eight alternating corrections settled level at zero speed. Simulated 30% and 60% stick produced 4.99 and 19.99 m/s.
- A 730-tick replay matched flight transforms, velocity, acceleration, yaw, shake and jink state with and without 15 switches. Mouse, Q/E, Escape, click, F1/F2/V, 4–75 m altitude, roof contact, wall sliding, blocked yaw, angle wrap, both jinks and legacy profiles were exercised. Across 996 scripted ApartmentsWest, TowerEast and ObstacleCourse samples the camera and marker ray stayed clear and bounds stayed in frame. Walls sometimes obscured individual mesh centers.
- Fixed 30, 60 and 120 FPS runs matched acceleration and stopping results. At 1280 × 720 GL Compatibility on Intel Iris Xe, 2.5 s desktop samples averaged 59.67 FPS Original, 58.00 Dynamic and 59.22 switching. Direct launch exited cleanly. Godot AI MCP inspected the existing 48° editor session and returned no new errors. Separate native runs verified the saved 56° build. Physical controller, browser and subjective feel await testing.
- [Matched hover and street views](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-refinement/FOV.jpg>) show the extra side clearance and smaller silhouette. [Side-by-side flight](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-refinement/flight-comparison.mp4>) uses an urban start with Original left and Dynamic right. [All captures](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-refinement>) include acceleration, banking, full speed and the obstacle course.
- Playtest quick lateral taps in the street, hold W then D and S, release near a building and compare stopping precision. Switch with V mid-turn and jink. Judge silhouette size, banking and idle nose recovery.

### Camera presets

**Camera test menu (debug builds).** F3 opens or closes live controls during Hybrid Arcade flight. Mouse X, right stick X and Q/E orbit both presets and steer held movement relative to the view. **Stay behind helicopter** defaults to on. Automatic rotation keeps held movement in its existing direction to avoid looping turns. Turn the switch off to keep the chosen angle.

F1 Nuclear Strike defaults to locking onto CameraTarget without lag or prediction. L independently toggles position lock for F1. F2 selects Hybrid Dynamic and V cycles views. Reset camera restores the selected preset sliders. Escape leaves the pointer free.

Godot 4.8 desktop checks confirmed mouse steering while holding W, menu pointer isolation, simulated right-stick rotation in both directions, deadzone, automatic realignment during lateral flight and free Q orbit. A scripted orbit and approach replay kept the camera and marker sightline clear across 996 samples. Walls can still hide parts of the model. Physical controller and browser checks remain pending.

Godot 4.8 desktop checks measured the locked marker at (50%, 58%) during forward flight and climb. Switching views retained separate FOV settings. Reset restored 56°. Across 996 scripted samples near ApartmentsWest, TowerEast and the course wall, the eye and marker sightline stayed clear. Some helicopter parts still passed behind walls. Owner follow preference pending.

Select HybridCameraRig → Camera Presets to set the startup preset, edit either resource, adjust the 0.35 s blend (zero switches next physics tick), or disable the 1.5 s indicator. Both resources in resources/camera use 12/s follow, 9 m maximum lead, 6/s distance response and 3/s FOV response. The controller blends a private copy using smoothstep from the current mix. Speed filtering runs independently. Both presets share yaw, obstruction, shake and Camera3D.

| Preset | Horizontal orbit | Height ratio | Vertical FOV | Lead | Aim offset |
| --- | --- | --- | --- | --- | --- |
| Original | 30.6418 m | 0.8391 | 56° | 0.08 s | 4.14625 m |
| Dynamic | 30–39 m | 0.42 | 62–75° | 0.22 s | 2 m |

### Phase 1D-2 desktop checks

Godot 4.8 stable, GL Compatibility, Intel Iris Xe, 1280 × 720. The configured project launched directly and exited cleanly. The existing editor play session was left running. Godot AI MCP read the editor, live camera and logs and captured its view. A fresh editor F5 launch awaits the owner. Separate native runs loaded the saved main scene and sent key and mouse events. No new errors in the final native runs or sampled editor logs. Browser verification pending.

Original produced byte-identical baseline and final PNGs at spawn, full speed and ApartmentsWest. At rest the eye was (−240, 35.162, −214.808), elevation 40°, pitch −35.93° and target (50%, 58%). At speed the target was (50%, 57.14%) and on approach (49.97%, 57.86%). Dynamic shows a smaller silhouette and more horizon, particularly near the arena edge.

Distances below use the physical marker. Error is the smoothed target’s distance from the marker plus intended lead. Full speed was 39.994 m/s, braking sampled at 28.6 m/s and the jink at 16.5 m/s. The Dynamic orbit reached 39 m around the predicted point.

| Condition | Horizontal m | Range m | Height m | FOV ° | Error m |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original hover | 30.64 | 40.00 | 25.71 | 48 | 0 |
| Dynamic hover | 30.00 | 32.54 | 12.60 | 62 | 0 |
| Original full | 30.45 | 39.86 | 25.71 | 48 | 3.01 |
| Dynamic full | 33.21 | 37.03 | 16.38 | 75 | 3.01 |
| Original braking | 30.49 | 39.88 | 25.71 | 48 | 2.14 |
| Dynamic braking | 33.13 | 36.74 | 15.88 | 73.97 | 1.61 |
| Original jink | 30.69 | 39.97 | 25.62 | 48 | 1.30 |
| Dynamic jink | 33.64 | 36.42 | 13.97 | 65.50 | 1.03 |

- Matched 730-tick flights with zero and 15 switches had identical position, velocity, acceleration, orientation, visual transforms, jink timing, shake amplitude, capture state and movement yaw. Inputs included climb, descent, reversal, lateral movement, rotation and rapid interruptions. Hover transition finished in 21 ticks at 60 Hz. Zero duration changed framing in one tick. Each run triggered one jink. Shake decayed through switches with zero camera roll. Legacy profiles retained their camera and heading behavior, ignored preset input and reached 22 m/s at simulated 60% stick.
- Nine scripted paths per mode included both urban approaches, ApartmentsWest strafing, TowerEast orbit, 4 m street, 75 m approach, altitude blocks, course walls and recovery. Across 3,459 samples, zero camera intersections, blocked marker rays or cropped mesh bounds. Individual mesh centers were sometimes hidden by walls. Minimum ranges for Original, Dynamic and switching were 25.71, 24.00 and 24.00 m. Largest steps were 2.66, 4.05 and 3.84 m per tick. Recovery exits measured 40.00, 35.98 and 36.77 m while moving.
- In 2.5 s samples Original, Dynamic and repeated switching averaged 60.09, 60.00 and 59.67 FPS. Respective 95th-percentile frame times were 18.55, 18.51 and 18.42 ms.
- [Recording](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/camera-presets/switch.mp4>) and [matched screenshots](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/camera-presets>) include scripted starts for the location comparisons. Original is on the left in both comparison sheets.
- Playtest with a fresh F5 run. Hold W, switch with F2 and F1, then tap V while banking and jinking. Orbit with mouse and Q/E beside TowerEast. Compare silhouette size, wall recovery and visible terrain at low and high altitude. Confirm your preference before proceeding.

## Hybrid Arcade

Main spawns the helicopter at 9 m, unlocks Y for profile 2, disables legacy tracking, and starts HybridCameraRig with the body, CameraTarget, 40 m/s normal limit and launch yaw. The rig updates movement_yaw before flight physics and tracks accepted motion at priority 10. The controller follows travel above 3 m/s and returns to view yaw when idle. Each successful jink signals the existing camera shake once.

- WASD, arrows, left stick or D-pad fly relative to the view. Space climbs and C or Left Ctrl descends. Escape releases mouse capture and left click recaptures it.
- Hybrid Flight uses acceleration 30 × thrust multiplier 2.2, counter-thrust up to 1.5×, release drag 2.7×, response 21/s and a 72 m/s² limit. Heading follows at 7.5/s with yaw response 18/s and a 3.5 rad/s cap. Pitch and roll respond at 10/s and 11/s. The 4–75 m limits reference arena Y = 0. Vertical speed approaches ±16 m/s at 7/s and settles at 11/s. Walls and roofs use 3D sliding collision.
- Pitch and bank follow horizontal acceleration projected onto the helicopter’s axes. Travel speed adds forward pitch and accepted turns add bank. VisualRoot alone receives the 0.52 rad combined tilt limit, 0.07 m bob and separate barrel roll. Left Shift adds 26 m/s toward input or local right, capped at 64 m/s with a 0.8 s cooldown. Show Temp Tilt Debug is off by default.
- At the 4 m floor, rotor spar and tip bounds crossed the ground during a jink roll. The fuselage collider stays upright. Check this visually before approving minimum altitude.

### Earlier Hybrid handling refinement

Godot 4.8 at 60 Hz measured 40.00 m/s cruise, 13.75° nose down and a 16.28 m stop in 1.30 s. Previous values were 39.60 m/s, 29.60° and 10.57 m in 1.85 s. In matched input runs, peak release deceleration fell from 139 to 58 m/s², right-turn bank from 34° to 17° and reversal yaw rate from 258 to 155°/s. The 48° view, altitude limits, roof stop, wall slide, simulated stick, jink and legacy profiles were exercised again. [Flight recording](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/hybrid/smooth-flight.mp4>). Playtest the extra stopping distance and turn response near buildings.

### Integrated verification before the framing change · 2026-12-18

Godot AI MCP launched the saved main project in Godot 4.8 stable, confirmed profile 2, current /root/Main/HybridCameraRig/Camera3D at 62°, inactive legacy camera, unlocked Y and spawn (−240, 9, −245), then stopped playback. No new editor or game errors appeared. Native 60 Hz scripted input runs loaded the configured main scene. Collision cases repositioned the body. Legacy checks selected each earlier profile on separate instances.

| Test | Observed |
| --- | --- |
| Forward and release | 39.60 m/s, 74.87° FOV, −29.60° sustained pitch. Stopped in 111 ticks (1.85 s) over 10.57 m. |
| Steering | Reverse, counter-thrust, both lateral directions and diagonal flight changed travel and heading. W+D banked −20.21°. Q then E changed yaw by +0.96 and −0.72 rad. Mouse added 1.20 rad while moving. |
| Vertical | Reached 75 and 4 m. Left Ctrl reached −15.99 m/s. Descending onto ApartmentsWest stopped at Y = 25.05 m. A wall jink stopped normal motion, then sliding and climbing reached 10.99 and 15.03 m/s. |
| Jink | 26 m/s from hover, 64 m/s at speed. A repeat during cooldown emitted no second signal. Shake fell from 0.66 m after the first tick to zero by roll end. Measured 360° over 30 ticks with 0° camera roll and 16 m/s climb. |
| Simulated controller | 60% stick reached 19.67 m/s. D-pad Up reached 33.15 m/s after 90 ticks. Physical gamepad and browser testing pending. |
| Legacy | Both held 9 m with Y locked and reached 44 m/s. Dynamic followed the turn and Modern held its launch yaw. |

[Gameplay recording](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/hybrid/flight.mp4>) and [eight stills](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/hybrid>) include the integrated camera and real controller. The urban still uses a repositioned start.

## Phase 1D camera handoff

- **Controls when activated.** Mouse X or Q/E rotates the view. Escape releases capture and a left click recaptures it. Focus loss releases capture. Browser capture is click-initiated.
- **Clearance and shake.** A shared 0.65 m sphere sweep excludes the helicopter and uses its collision mask. Hybrid predicts 0.2 s of motion, retracts and lifts toward a preferred 24 m range, then recovers at 6 s⁻¹. The live sweep can shorten that range. The positional shake is capped at 0.7 m and decays at 2.5 m/s. The shake offset is swept and leaves the tracked point, yaw, and orientation alone.

### Earlier isolated component checks

Godot 4.8 stable ran the saved main scene and an external camera harness. The harness activated the rig explicitly, moved the helicopter along measured paths, and invoked the shake hook directly. In a rendered run, relative mouse motion turned the camera 1 rad and Q/E each turned it 0.9 rad in 0.5 s. Escape, click recapture, and a simulated focus-loss event kept the released or recaptured yaw stable. The shake returned to zero within 17 ticks at 60 Hz and disabled at amplitude zero. Both legacy profiles passed movement and yaw checks. Native startup and runtime logs contained no errors.

Godot AI MCP read the live editor before and after the changes. The editor logged three load errors when it reloaded Main before its new camera script was saved. With the script in place, MCP reopened Main, found both rigs, and returned no further editor errors.

Horizontal distance and height here are measured from the physical marker. Follow error is the distance from the smoothed point to the marker plus intentional lead.

| Condition | Horizontal | Range | Height | FOV | Follow error |
| --- | ---: | ---: | ---: | ---: | ---: |
| Hover | 30.00 m | 32.54 m | 12.60 m | 62.00° | 0.00 m |
| Slow, 10 m/s | 30.59 m | 33.42 m | 13.46 m | 64.81° | 0.75 m |
| Maximum test speed, 44 m/s | 33.31 m | 37.12 m | 16.38 m | 74.99° | 3.31 m |
| First hard-stop tick | 42.80 m | 45.70 m | 16.02 m | 74.37° | 4.66 m |
| Synthetic shake | 29.80 m | 32.58 m | 13.16 m | 62.00° | 0.00 m |
| ApartmentsWest approach | 0.03 m | 24.00 m | 24.00 m | 68.31° | 1.65 m |

The first forced full-speed reversal measured 12.63 m of follow error. After stopping, the camera returned to the hover pose and drifted by less than 1 mm over the next 70 ticks. Vertical-only movement left speed FOV at 62°. Fixed 30, 60, and 120 FPS test runs produced the same measurements to the precision shown.

| Obstruction pass | Closest range | Largest tick | Ticks with a covered mesh center |
| --- | ---: | ---: | ---: |
| ApartmentsWest north approach | 24.00 m | 1.51 m | 0 / 71 |
| ApartmentsWest face and corners | 24.00 m | 4.04 m | 15 / 180 |
| TowerEast north approach | 24.00 m | 3.03 m | 5 / 72 |
| TowerEast 360° orbit | 24.00 m | 3.90 m | 0 / 240 |
| Urban street, low | 23.95 m | 3.33 m | 3 / 180 |
| Urban approach, 47 m | 33.04 m | 0.70 m | 6 / 70 |
| ObstacleCourse west wall | 24.00 m | 1.39 m | 87 / 115 |
| AltitudeTestZone structure | 33.38 m | 1.16 m | 9 / 65 |

All 993 scripted obstruction samples had clear camera spheres and marker rays. Mesh bounds stayed in frame. Partial geometry occlusion remains near walls, most often on the ObstacleCourse pass. The camera returned to an open view after clearing the urban street.

At 1280 × 720 on Intel Iris Xe with GL Compatibility and default VSync, 2.5 s desktop samples averaged 60.00 FPS on legacy hover, 60.04 FPS on the camera component at hover, and 60.02 FPS orbiting TowerEast. The two component samples had 16.67 ms 95th-percentile frame times.

The [motion recording](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1d/camera-component-motion.mp4>) includes the preceding camera and explicitly activated component, with a synthetic shake. Its folder contains the matching 1280 × 720 stills. Real window focus switching and owner camera-feel approval remain pending.

### Phase 1D manual checkpoint after integration

1. Start the saved main scene. Confirm it opens on Hybrid with immediate framing and run Dynamic Strike and Modern Arcade once to confirm their controls.
2. Hover and hold W, rotate continuously with mouse or Q/E, add A or D, reverse, then release. Check screen-relative steering, level view, and settling. Try Escape, click recapture, and Alt+Tab.
3. Fly low and high past ApartmentsWest and TowerEast, through a street and the ObstacleCourse. Try a jink beside a corner and during open flight. Check clearance, comfort of contraction and recovery, and silhouette visibility. Repeat pointer capture in a web export.

## Current implementation

| Owner | Responsibility |
| --- | --- |
| [`scenes/main.tscn`](scenes/main.tscn) and [`main.gd`](scenes/main.gd) | Select the paired **Flight Profile**, place the helicopter above `PlayerSpawn`, wire gameplay camera + `TacticalHud`, and host shared `CombatVfx` and `BattleAftermath` pools. |
| [`test_arena.tscn`](scenes/levels/test_arena.tscn) | A 1 km × 1 km test arena with four zones, static colliders, four ground-level spawn markers, five static `TestDummy` plates, and four patrolling `TestDrone` targets. |
| [`helicopter.tscn`](scenes/player/helicopter.tscn) and [`helicopter_controller.gd`](scenes/player/helicopter_controller.gd) | Own horizontal/vertical flight, heli drift, subtle combat nose bias, collective pitch kick, low-altitude boost, jink (`2.5 s` cooldown, `0.35 s` i-frames, partial perfect-jink hook), sliding collision, collision-safe yaw, visual tilt, rotors, strobes, `FlightEffects`, `WingTrails`, `TargetingSystem`, and independent weapon mounts (`NoseGun`, `WingGunLeft`, `WingGunRight`). |
| [`targeting_system.gd`](scenes/combat/targeting_system.gd), [`weapon_hardpoint.gd`](scenes/combat/weapon_hardpoint.gd), [`weapon_data.gd`](resources/weapons/weapon_data.gd), [`weapon_modifiers.gd`](scenes/combat/weapon_modifiers.gd) | Shared 75 ms target collection with configurable visibility raycast budget (6/scan) and split-fire claims, data-driven `WeaponData` resources, run-level `WeaponModifiers`, instant hitscan firing, and arc-safe turret tracking (`180°`/`270°`/`360°`). |
| [`combat_vfx.gd`](scenes/combat/combat_vfx.gd), [`battle_aftermath.gd`](scenes/combat/battle_aftermath.gd), [`gun_feedback.gd`](scenes/combat/gun_feedback.gd), [`gun_target.gd`](scenes/combat/gun_target.gd) | Pooled cosmetic tracers, hard-edged military ordnance impact starbursts and shockwave rings, chunky low-poly detonations/scorch marks, merged damage numbers, multi-hardpoint lock brackets, composable `CombatTarget` (`Area3D`) hurtboxes, and reusable `WarningTelegraph`. |
| [`camera_rig.tscn`](scenes/camera/camera_rig.tscn) and [`camera_controller.gd`](scenes/camera/camera_controller.gd) | Legacy camera tracking `CameraTarget` independently of visual tilt for `Dynamic Strike` and `Modern Arcade`. |
| [`hybrid_camera_rig.tscn`](scenes/camera/hybrid_camera_rig.tscn), [`camera_test_menu.tscn`](scenes/camera/camera_test_menu.tscn), [`flight_controls.tscn`](scenes/camera/flight_controls.tscn) | Default Hybrid Arcade camera (preset blending, orbit, obstruction sweep, transient vertical lag, jink/impact shake), F3 live tuning + local saves, F4/H stats & guide, and dev-only 10 s Flight/Combat Benchmarks (`36`/`50`/`100`/`200` drones). |
| [`tactical_hud.tscn`](scenes/ui/tactical_hud.tscn) and [`tactical_hud.gd`](scenes/ui/tactical_hud.gd) | Non-blocking `CanvasLayer` (`layer = -1`) avionics HUD with camera-aligned corner radar, building footprints, altitude ladder, and near-craft jink arc. |

## Approved decisions

- Project constraints are Godot 4.8 stable, GDScript, GL Compatibility, Jolt Physics, PC first, and browser planned. The project retains its resizable 1280 × 720 base viewport.
- The [game design brief](GAME_DESIGN.md) records the established mission-driven run structure and low-poly, PS1-inspired art direction. Profile defaults and tuning below are prototype choices awaiting playtest sign-off.

## Current prototype configuration

These values come from the current project settings and scene or script defaults. Earlier experiments are recorded in the history below.

| Setting | Implemented default |
| --- | --- |
| Dynamic Strike | Left stick or D-pad flies forward, reverses and strafes relative to the helicopter. Right stick left/right turns at up to 100°/s. On keyboard, W/S or Up/Down fly forward and reverse, A/D or Left/Right turn, and Q/E strafe. |
| Modern Arcade | Left stick, D-pad, WASD or arrows move relative to the screen. Heading turns automatically toward movement at up to 240°/s. The camera holds its launch yaw. |
| Gamepad tuning | The six `pad_*` actions in Project Settings → Input Map use a 20% deadzone. Left-stick travel controls speed and right-stick travel controls Dynamic Strike yaw rate. The D-pad gives full directional input. |
| Legacy translation and altitude | 44 m/s maximum speed, 30 m/s² acceleration, and 45 m/s² release braking. Main’s **Helicopter Spawn Height M** defaults to 9 m above `PlayerSpawn` for testing. The body holds its spawn Y throughout flight. |
| Rotor animation | `RotorLoop` runs continuously. Each 0.18 s cycle turns the main rotor once about local +Y and the tail rotor five times about local −X. The [sweep shader](assets/materials/rotor_sweep.gdshader) rotates with each hub to simulate motion blur. |
| Legacy visual pitch and bank | Enabled under **Flight Animation**. Pitch caps are 22° forward, 16° sustained forward, 12° reverse, and 12° braking. Bank caps are 30° moving turn, 12° stationary turn, and 35° strafe. Combined tilt cap is 35°. Pitch, bank, and recovery responses are 7, 8, and 5 s⁻¹. Thresholds are 0.5 m/s and 3°/s. **Show Temp Tilt Debug** defaults to off. |
| Legacy gameplay camera | Both profiles use a 40 m perspective view at 40° elevation, 48° vertical FOV, 0° launch yaw offset, and rest framing at 50% across and 58% down. Position follow is 10 s⁻¹. Dynamic Strike follows heading at 8 s⁻¹. Modern Arcade holds launch yaw. Both sweep a 0.65 m sphere, anticipate obstructions by 0.2 s and recover at 6 s⁻¹. In tight spaces the camera lifts to retain a 26 m view where clearance allows. |

The arena’s provisional 5–80 m flight envelope is a level-sizing reference.

## Feature status

Use **Pending**, **In Progress**, **Implemented**, **Verified**, **Approved**, or **Needs Refinement**. **Verified** means a technical or visual check was observed. **Approved** requires an explicit owner decision.

| Feature | Status | Evidence or gap |
| --- | --- | --- |
| Desktop project and graybox arena | Verified | Desktop startup, camera framing, spawn markers, and arena collision checks are recorded below. |
| Helicopter scene, rotors, strobes, and weapon mounts | Verified | Runtime checks cover placement, collider ownership, rotor attachment, and aligned nose/wing hardpoints. Placeholder model limitations noted above. |
| Hybrid Arcade flight, controller & air-physics feel | Partially Approved / Implemented | Physical controller and earlier Hybrid flight baseline were owner-accepted; heli drift, combat nose bias, collective kick, and low-altitude boost await owner playtest. |
| Gameplay camera and visual flight tilt | Verified | Runtime framing, building approaches, tilt transforms, and physics isolation were sampled; camera preset choice and transient vertical lag await owner playtest. |
| F3 flight/camera tuning & Combat Bench (`36`/`50`/`100`/`200`) | Implemented | F3 sliders/saves verified earlier; selectable 36/50/100/200 drone Combat Bench with warm-up, target isolation, and full telemetry implemented (code/MCP inspection only; owner playtest pending). |
| Phase 2A modular combat (WeaponData, TargetingSystem, hardpoints, VFX, moving drones) | Implemented | Earlier multi-hardpoint MCP smoke launch ran at 59–64 FPS with 0 errors; Phase 2A stabilization fixes (raycast budget, arc rotation math, cosmetic dispersion clamping, pool telemetry) have code/MCP inspection only; owner playtest pending. |
| Perfect jink infrastructure | Partially Implemented | Non-stacking fire-rate boost hook and cross-profile timer expiry stabilized; close-call enemy-attack trigger detection deferred to Phase 3. |
| Tactical avionics HUD (radar, altitude ladder, jink arc) | Implemented | Visually confirmed in earlier MCP game captures; owner playtest pending. |
| Enemy AI, player health, XP/upgrades, missions, run generation | Pending | Deferred to Phases 3–8 (`WarningTelegraph` and `DamageSmoke`/`DamageSparks` hooks are staged). |
| Browser export and playtest | Pending | A smoke test after Phase 3 is proposed. Timing remains open. |

## Known issues

- The model nose, tail and rotor tips can overlap a wall at fuselage contact. The authored fuselage box determines physical collision.
- The previous reports include machine-local capture links. Use the recorded measurements when those files are unavailable.

## Verification

**2026-12-20 · Godot AI MCP connection.** Reloaded the Godot AI add-on after its startup timed out. Godot AI flagged a mismatch in the Codex launcher. Running the add-on’s client configuration restored its expected Windows launcher and changed Codex’s status to Configured. A fresh Codex app-server discovered 47 Godot AI tools and reached the live PREJEKT HELIXX editor in Godot 4.8 stable. The already-running Codex desktop process still needs to reload its MCP configuration.

**2026-12-16 · Local smoke check after pulling `d966193`.** The main scene launched without errors in Godot 4.8 stable with GL Compatibility. Both flight profiles held a 9 m altitude, reached 22 m/s at 60% simulated stick travel and 44 m/s at full travel, turned, and stopped after release. Both rotor pivots advanced, and both profiles had clear camera sightlines at the sampled ApartmentsWest and TowerEast positions. Godot AI connected to the editor. Physical controller input and owner playtest approval remain pending.

**2026-12-13 · Speed tuning.** Both profiles reached 44 m/s, braked to rest and reversed away from ApartmentsWest on the first tick. All 88 simulated input checks passed, including 22 m/s at 60% stick travel. Godot AI MCP confirmed the new cap in the running main scene. A Jolt job limit warning during parallel checks did not recur in the standalone flight test.

**2026-12-13 · Higher hover and rotor animation.** In Godot 4.8 both profiles held 9 m through acceleration, turning and release. They reached 15 m/s after 0.5 s, topped out at 40 m/s, braked to a stop and crossed the 6 m test block without contact. At ApartmentsWest the fuselage stopped without overlap and moved away on the first reverse tick. The collision shape, ground ray and camera target retained their local transforms. The two urban approaches below were repeated at 9 m with clear center sightlines and the physical model’s mesh bounds in frame across 1,580 samples.

Godot AI MCP confirmed both pivots turning during forward flight at 9 m and the editor responded after stopping. The main and tail tracks measured about 333 and 1,667 RPM at 120 FPS. Angular steps matched the loop at 30, 60 and 144 FPS within 0.001°. Desktop captures showed the swept blades in GL Compatibility. Visual feel awaits playtesting.

**2026-12-13 · Gamepad flight.** Godot AI MCP sent simulated stick events to the running main scene and confirmed forward motion, yaw, strafe banking and recovery. The game log showed no errors during the run. Across both profiles, 42 simulated gamepad checks and 46 keyboard and mixed-input checks passed in Godot 4.8. At 60% deflection the helicopter reached 20 m/s and Dynamic Strike turned at 50°/s. Full diagonal movement stayed at 40 m/s. Godot detected no connected controller, so physical controller feel and device mapping await playtesting.

**2026-12-13 · Phase 1C-3 camera regression check.** At (192, 6, −263), Dynamic Strike retracted to 6.26 m and cropped the helicopter. Modern Arcade had a blocked sightline there and at (289, 6, −274). After the fix, Godot 4.8 rendered both positions at 26 m in both profiles, with the marker at (50%, 58%). The tail can still intersect the wall near ApartmentsWest.

Two 60 Hz approaches per profile started at X = 192 and 289, Y = 6, Z = −282. Reverse, diagonal slide, departure, turning and release produced 1,580 physics samples with clear eye-to-marker rays and all helicopter mesh bounding-box corners inside the viewport. Modern Arcade held launch yaw. All four spawn markers gave clear 40 m views at 6 m hover height. Both profiles reached 40 m/s forward and stopped after release. Godot AI MCP launched the main scene, confirmed the camera settings and forward movement, and reported no game errors in the sampled run. The editor responded after stopping. See [earlier tilt measurements](#runtime-measurements) for the flight baseline.

## Legacy flight playtest

Select Dynamic Strike for these earlier checks.

- [ ] **Height and rotors:** Fly over the 6 m block in the altitude test zone. Check the 9 m hover, rotor visibility and perceived spin during banking at your normal frame rate.
- [ ] **Gamepad:** With a controller connected, press F5. Check for drift at rest, ease into slow flight, then strafe and turn together. Release both sticks and check the return to hover. Try the D-pad and verify screen-relative movement in Modern Arcade.
- [ ] **Forward flight and braking:** Hold W to full speed, then release. The nose stays down during flight, rises briefly while slowing, and settles level in hover. Acceleration and stopping feel controllable.
- [ ] **Bank into a turn:** Hold W, add D, then release D while still holding W. The right skid dips into the turn, then levels while the nose stays down. Repeat with A and check the left skid.
- [ ] **Reverse, strafe, and hover:** S moves backward with the nose up. Q/E move sideways with the corresponding skid down. Heading stays steady. A/D turns in place with a gentler bank.
- [ ] **Camera flow:** Fly a full circle, straighten out, then stop. The camera follows smoothly, keeps the horizon level, and settles without a swing or jitter. Banking is readable at normal zoom.
- [ ] **Near buildings:** In each profile, reverse toward ApartmentsWest and turn near TowerEast. Check whether the change to a steeper view and the return to normal framing feel comfortable, and whether wall overlap makes you lose track of the helicopter.
- [ ] **Modern Arcade:** Select Modern Arcade on Main and rerun. W moves screen-up, D moves screen-right, and the helicopter banks into the turn while camera yaw stays fixed. Restore Hybrid Arcade afterward.

Also fly diagonally into a wall and check that the body slides without sticking and moves away on reverse.

### Decision

- [ ] Approve Phase 1C-3
- [ ] Needs refinement

If refinement is needed, record the profile, location, exact key sequence, and what felt wrong.

## Development history

### Phase 1A-1 · Project setup complete

- Created `assets/models/`, `assets/textures/`, `assets/materials/`, `scenes/levels/`, `scenes/player/`, `scenes/camera/`, and `resources/`. Each was new and contains a `.gitkeep`.
- Set the default client area to 1280 × 720. The window uses Godot's default resizable behavior. Flight input actions are deferred to the flight controller phase.
- Kept GL Compatibility, Jolt Physics, `canvas_items` stretch with `expand`, and `res://scenes/main.tscn`. The Godot AI editor plugin and `_mcp_game_helper` autoload remain enabled.
- Updated the development guidance in `AGENTS.md`. Git already ignored `.godot/`. The ignore rules and tracked `.uid` and `.import` files needed no changes.

### Verification

- Godot 4.7.2 stable official (`ed1daf0bf`) had the project and `res://scenes/main.tscn` open. Godot AI MCP reported `PREJEKT HELIXX` and the single `/Main` node before testing and again after both final runs stopped.
- The configured main scene ran through Godot AI MCP before and after the changes. The baseline client area was 1152 × 648 and the final run reported 1280 × 720. The standalone Windows run also resized on both axes. Its outer bounds changed from 1282 × 752 to 1022 × 602 when dragging the right and bottom edges.
- No editor, startup, or runtime errors were observed in the baseline, the final MCP run, or the standalone Windows log. No known Phase 1A-1 issues.
- The baseline Git status showed `AGENTS.md` and `GAME_DESIGN.md` as pre-existing untracked files. The Phase 1A-1 diff covers the window dimensions, folder markers, and development documentation.
- Browser testing is pending a web export and browser run.

### Phase 1A-2 · Graybox test environment complete

The reusable `scenes/levels/test_arena.tscn` uses 1 Godot unit per metre and a 1,000 × 1,000 m ground plane. A painted perimeter encloses four 150 × 150 m zones with 330 m of open terrain between neighboring outlines. The layouts were sized for a future 10 m helicopter and a provisional 5–80 m flight envelope. `Main` instances the arena beside a temporary orthographic `PreviewCamera` with a 1,500 m far clip.

| Zone | Center (X, Z) in metres | Layout |
| --- | --- | --- |
| OpenFlightZone | −240, −245 | Painted H, approach markings, and no solid obstacles |
| UrbanZone | 240, −245 | Four through-streets, three 6 m houses, 12 and 14 m shops, 24 and 28 m apartments, and 42 and 52 m towers |
| AltitudeTestZone | −240, 235 | Labeled 3, 6, 12, 20, 30, 45, and 60 m blocks in one row with an open approach |
| ObstacleCourse | 240, 235 | Side walls, paired gates, alternating offset walls, and three exit bollards |

The arena uses native scenes, box collisions, a tiled StandardMaterial3D ground, and one DirectionalLight3D with a 1,050 m shadow distance and ambient light from WorldEnvironment. The houses and exit bollards are reusable scenes.

#### Adjust the ground

1. In `test_arena.tscn`, set `GroundMesh.size` to the new width and depth and match `GroundShape.size` on X and Z. Keep `Terrain/Ground/Surface` at Y = 0 and center `Terrain/Ground/Collider` at minus half the collider thickness.
2. In `assets/materials/arena_ground.tres`, set UV1 Scale X and Y to width ÷ 100 and depth ÷ 100. `arena_grid.svg` covers 100 m per repeat and marks ten 10 m intervals per axis.
3. Resize and reposition the four 3 m strips under `Terrain/Perimeter`. The north and south strips span the full width. The east and west strips span the depth minus 6 m. Each strip center sits 1.5 m inside its edge. Recheck zone placement and `PreviewCamera` framing.

#### Collider inspection and measured clearances

Godot AI MCP inspected the loaded native scene. The ground mesh and 1,000 × 2 × 1,000 m box met at Y = 0. All 25 structure meshes matched their enabled box colliders in size, center, and orientation, with their bases at Y = 0. The perimeter, streets, and starting mark were free of colliders.

| Spawn marker | Position (X, Y, Z) in metres | Nearest structure | XZ clearance |
| --- | --- | --- | ---: |
| PlayerSpawn | −240, 0, −245 | ApartmentsWest | 419.00 m |
| AlternateSpawn01 | 0, 0, −350 | RowHouseNW | 187.52 m |
| AlternateSpawn02 | −330, 0, 15 | Height3m | 214.46 m |
| AlternateSpawn03 | 325, 0, 15 | EastWall | 147.50 m |

- **Urban minimum 20 m.** ApartmentsWest to CornerShop, CornerShop to TowerEast, and CornerShop to ApartmentsSouth. The other through-street measured 22 m at its narrowest.
- **Obstacle course minimum 20 m.** WestWall to ExitBollardWest and ExitBollardEast to EastWall. The entry gap measured 32 m, the turns 46 m, the two inner exit lanes 24 m, and the staggered transitions 21.5–34.5 m.

#### Physics queries

Ran 25 vertical structure rays and hit every expected body at its collider top. Four spawn rays and one perimeter ray hit Ground at Y = 0. Fourteen sampled passage cross-sections were clear. Phase 1B adds the stationary helicopter overlap check below.

#### Desktop checks and screenshots

- Godot 4.7.2 ran the saved `res://scenes/main.tscn` at 1280 × 720. `PreviewCamera` was active, all four corners projected inside the viewport, and all four were visible in the runtime screenshot.
- Empty-arena baseline on Intel Iris Xe Graphics with GL Compatibility. Five settled samples read 60, 60, 59, 59, and 60 FPS. The display reported 60 Hz, VSync was enabled, and `Engine.max_fps` was 0.
- The pre-edit editor and baseline run reported no errors. One transient texture-load error occurred during the first import. The reimport succeeded, the saved scenes loaded, and the final editor and runtime checks showed no new errors. After stopping, Godot AI MCP still read `PREJEKT HELIXX` and the `Main` tree.
- [Runtime overview through PreviewCamera](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1a-2/runtime-overview.png>)
- [UrbanZone close-up in the Godot editor viewport](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1a-2/urban-editor-close-up.png>)

### Phase 1B · Helicopter scene foundation complete

The asset folders contained an arena grid and its material. The original low-poly placeholder is in `assets/models/helicopter_placeholder.tscn`. It uses faceted native meshes and solid StandardMaterial3D colors for its hull, cockpit, tail boom, and landing skids. Replace the model under `VisualRoot/ModelRoot` and align compatible rotor components to the hubs. The convention is +Y up, −Z forward, +X right.

| Measured feature | Metres |
| --- | ---: |
| Nose to tail | 10.60 |
| Widest fuselage | 2.60 |
| Lowest skid to main hub | 3.51 |
| Main rotor swept diameter | 10.41 |

The nose-to-tail length slightly exceeds one 10 m grid interval and is close to the arena's smallest building footprints. The model and its proportions were inspected in the running scene.

```text
Helicopter (CharacterBody3D, floating, unit scale)
├── CollisionShape3D
├── VisualRoot
│   ├── ModelRoot/HelicopterModel
│   ├── MainRotorPivot/MainRotor
│   ├── TailRotorPivot/TailRotor
│   └── WeaponMounts/NoseMount, LeftMount, RightMount
├── GroundDetection (RayCast3D)
├── CameraTarget (Marker3D)
└── AnimationPlayer
```

#### Collision, spawn, and attachments

- The arena uses layer 1. The helicopter occupies layer 2 and has collision mask 1. Its single 2.30 × 2.05 × 5.70 m box sits at local (0, −0.025, −0.68). Front and right-side wireframe views showed it centered over the main fuselage. The visual rotors, tail, and skids extend beyond the box.
- `scenes/main.gd` reads the live `PlayerSpawn` and applies the exported 6 m offset once. The runtime root was **(−240, 6, −245)**, 6.00 m above ground. The collider bottom was **4.95 m** above ground and a shape query returned zero starting overlaps. A temporary marker shift exercised the placement hook and was restored.
- The parent-excluding `GroundDetection` ray uses layer 1 and has a 100 m downward reach. After a physics update it hit `TestArena/Terrain/Ground` at **(−240, 0, −245.65)**, **5.45 m** from its world origin **(−240, 5.45, −245.65)**. The first eligible surface can be a roof.

| Marker | Local position (X, Y, Z) in metres | Forward |
| --- | --- | --- |
| NoseMount | 0, −0.57, −3.52 | −Z |
| LeftMount | −1.36, −0.18, −0.25 | −Z |
| RightMount | 1.36, −0.18, −0.25 | −Z |
| CameraTarget | 0, 0.45, −0.45 | −Z |

#### Rotor and desktop verification

- `RotorLoop` autoplays in a 0.8 s loop. Independent tracks turn the main rotor about local +Y at 75 RPM and the tail rotor about local −X at 150 RPM. Hub positions are (0, 1.93, −0.42) and (0.38, 0.94, 5.75).
- Six runtime samples changed both rotor orientations across the loop. Both hubs stayed fixed relative to the fuselage and the shaft axes stayed aligned. A temporary visual bank left the collider, ray, and camera target transforms unchanged.
- Godot 4.7.2 ran the saved entry scene at 1280 × 720 with GL Compatibility and Jolt. A fresh run opened with `PreviewCamera` as the sole camera. The editor log already held the Phase 1A-2 texture import error. The baseline and Phase 1B runs produced no new editor, parsing, startup, or runtime errors. Godot AI MCP still read the project name and main scene tree after stopping.
- [Runtime helicopter close-up](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1b/runtime-helicopter-close-up.png>)
- [Runtime overview on normal startup](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1b/runtime-arena-overview.png>)

### Checkpoint 1C-1 · Horizontal flight and Classic Strike camera

`scenes/player/helicopter_controller.gd` drives the floating helicopter through `move_and_slide()`. Translation follows the active camera's normalized horizontal forward and right vectors. The Y-axis lock keeps the body at its live spawn height. Yaw takes the shortest path toward input. A native move test checks the offset box before accepting a yaw step near a wall, and collision normals remove blocked velocity while preserving the slide along the wall.

| Action | Keys | Screen direction |
| --- | --- | --- |
| `move_forward` | W / Up | Up |
| `move_backward` | S / Down | Down |
| `move_left` | A / Left | Left |
| `move_right` | D / Right | Right |

Inspector defaults are 40 m/s maximum speed, 30 m/s² acceleration, 45 m/s² release braking, and 240°/s heading turn rate.

The independent `CameraRig` tracks `CameraTarget` after the helicopter's physics tick. `Main` places the helicopter before setting the rig's initial pose and activating the camera. Classic Strike uses perspective, 55° down, 65 m distance, 45° FOV, 45° fixed world yaw, and 9 s⁻¹ follow response. Zoom is fixed. Godot physics interpolation smooths the helicopter and rig between ticks. `PreviewCamera` remains available in the scene.

#### Runtime verification

- **Startup.** The native probe captured the first rendered frame containing `Main` at 1280 × 720. The active gameplay camera was already 65 m from its target, which projected to (640, 360). `PreviewCamera` was inactive. The MCP screenshot taken later showed the same framing.
- **Controls and braking.** Injected key events exercised eight WASD directions and all four arrows. W moved up the screen and D moved right. Forward, sideways, and diagonal flight each reached 40.00 m/s and stopped after **0.90 s and 17.45 m** from full speed. Half-strength input reached 20.00 m/s.
- **Heading and hover.** The root turned from 359° to 3° in its first 4° step and translated in the requested direction during the turn. After release and settling, position and heading showed zero drift during a 45-tick observation. Root height stayed at 6.00 m.
- **Building contact.** At the west wall of `ApartmentsWest`, head-on travel stopped with zero overlaps. Reverse input moved the helicopter away on the first physics tick. A diagonal approach slid 7.91 m along the wall with zero overlaps. At contact, the native test blocked a yaw step that would swing the box into the wall. Yaw resumed as the helicopter moved away. All sampled wall checks kept the root at 6.00 m.
- **Camera and rotors.** The camera basis stayed fixed across flight and turns. Render samples showed maximum consecutive-frame tracking-marker shifts of 0.61 px in slow flight, 0.06 px at full speed, 1.10 px during a turn, and 0.002 px while hovering. Both rotors advanced during flight. `ApartmentsWest` can fully hide the helicopter at its west wall. The south-side approach shown below had a clear camera sightline.
- **Logs and connection.** The baseline retained a Phase 1A-2 grid import error. An interim temporary MCP measurement was aborted by its timeout and caused a debugger break in the probe. The corrected controller passed the native rerun and a fresh MCP run with no new startup, editor, or runtime errors. Godot AI MCP read the project and the four children of `Main` after stopping.
- [Classic Strike first rendered frame](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1c-1/classic-strike-first-frame.png>)
- [Classic Strike near ApartmentsWest](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/phase-1c-1/classic-strike-near-building.png>)

#### Playtest handoff

1. Run the project and check whether the opening framing gives enough space around the helicopter.
2. Alternate W, D, and diagonals, then release at full speed. Try the same inputs with the arrows and judge acceleration, heading changes, and stopping distance.
3. Approach `ApartmentsWest` head-on and diagonally, then steer away. Flag any loss of visibility or camera discomfort during the turn.

Checkpoint 1C-2 awaits explicit approval after the playtest. Browser testing is pending a web export.

### Phase 1C · Nuclear Strike camera refinement

The PS1 footage frames the helicopter from the rear and below screen center. It shows building walls and terrain ahead while the scene turns with the helicopter's heading. HELIXX uses the rear framing at launch and holds its world yaw during play to keep camera-relative inputs predictable. [GamePlayStation footage](https://www.youtube.com/watch?v=xyNn1PG9h-4) · [DuckStation footage](https://www.youtube.com/watch?v=PvN-gcVd7j0) · [MobyGames gameplay still](https://www.mobygames.com/game/542/nuclear-strike/screenshots/playstation/489410/)

The earlier Classic Strike view combined a 55° downward pitch, 65 m range, 45° vertical FOV, 45° world yaw, and centered tracking. The steep pitch and diagonal heading made the grid read like an isometric view, and the long range made the helicopter smaller. Godot AI MCP captured the baseline and compared four configurations at the same spawn position, heading, and rotor phase. All four used 48° vertical FOV and 58% target screen height.

| Configuration | Elevation to camera | Range | Projected silhouette height at 720p |
| --- | ---: | ---: | ---: |
| [Before](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/before-classic-strike.png>) | 55° | 65 m | 126 px (17.5%) |
| [A](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/comparison-a-35deg-45m.png>) | 35° | 45 m | 141 px (19.6%) |
| [B](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/comparison-b-40deg-45m.png>) | 40° | 45 m | 153 px (21.3%) |
| [C](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/comparison-c-45deg-50m.png>) | 45° | 50 m | 147 px (20.4%) |
| [D · selected](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/comparison-d-40deg-40m.png>) | 40° | 40 m | 174 px (24.2%) |

`camera_controller.gd` exposes elevation, actual range, vertical FOV, initial yaw offset, vertical framing fraction, and follow response under **Nuclear Strike View**. The selected 40° elevation places the camera 25.71 m above and 30.64 m behind `CameraTarget`. A separate framing adjustment gives a −35.93° optical pitch and keeps the target at (640, 417.6) in the 1280 × 720 viewport. Roll is 0°. Follow response is 10 s⁻¹. `main.gd` passes the initial helicopter heading after spawn placement. Movement look-ahead remains part of the later camera options checkpoint.

#### Runtime verification

- Godot AI MCP inspected the scene hierarchy, script, input map, and active camera. It applied the camera script, ran `main.tscn`, captured the runtime views, and exercised movement and diagnostic poses. The final editor and game logs showed no new project errors. Temporary probe syntax errors were corrected. The run stopped and the live editor still reported the project and main scene tree.
- The saved scene started with the Nuclear Strike perspective active and `PreviewCamera` inactive. The development camera could still be selected. A test starting at 30° kept camera yaw at 30° when the helicopter turned to −50°. A temporary 10° pitch and 20° bank of `VisualRoot` left the camera framing unchanged.
- W drove the helicopter forward to 40 m/s. D moved it right while the helicopter turned from 0° to −90° and the camera basis stayed fixed. Samples of rendered target movement showed maximum frame-to-frame shifts of 0.75 px in slow flight, 0.13 px at full forward speed, 1.51 px during the turn, and less than 0.001 px in settled hover. Both rotors remained animated. A synthetic 4 m target-height step moved the rig about 0.61 m on the first observed update and left 0.01 m of lag after 36 ticks.
- The helicopter remained visible in the open area, urban approach, 20 m street, tall-structure approach, and obstacle course samples. Terrain clipping was absent in those samples. The north side of `ApartmentsWest` can fully hide the helicopter. The camera can enter `TowerEast` when following from its north approach, causing building clipping.
- [After · default view](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/after-nuclear-strike.png>) · [Urban approach](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/urban-depth.png>) · [Narrow street](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/narrow-street.png>) · [Tall structures](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/tall-structures.png>) · [Obstacle course](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/nuclear-strike-camera/obstacle-course.png>)

#### Playtest handoff

Compare the before and after views, then fly toward the town and turn through the 20 m street. Judge helicopter readability, how much terrain is visible ahead, and camera comfort when turning and reversing. Check the two recorded building approaches for visibility loss. The camera refinement is ready for visual review before further development.

### Phase 1C · Dynamic Strike control and camera profiles

Select **Flight Profile** on the `Main` node in the Inspector and launch the scene. **Dynamic Strike** is the saved default. **Modern Arcade** pairs screen-relative WASD and arrows with automatic heading and the fixed-yaw camera.

| Dynamic Strike input | Behavior |
| --- | --- |
| W / Up | Forward along the helicopter's −Z axis |
| S / Down | Reverse along that axis while holding heading |
| A / Left, D / Right | Manual yaw left or right at up to 100°/s |
| Q, E | Strafe left or right while holding heading |

The shared controller retains the 40 m/s speed cap, 30 m/s² acceleration, 45 m/s² release braking, collision sliding, wall-safe yaw test, and fixed 6 m spawn height. Modern Arcade keeps its 240°/s turn-toward-movement rate. Dynamic Strike reads the physical helicopter's horizontal basis for translation, and its camera follows the accepted yaw on a shorter angular path. `Main` initializes the position and heading after spawning the helicopter. `PreviewCamera` stays inactive during normal play.

The gameplay camera uses 40 m nominal range, 40° elevation, 48° vertical FOV, and a (50%, 58%) resting target position. Inspector follow responses are 10 s⁻¹ for position and 8 s⁻¹ for heading. In Dynamic Strike, a native sphere sweep with 0.65 m clearance uses the arena mask and excludes the helicopter. The boom retracts at the obstruction and extends at a 6 s⁻¹ recovery response. The camera roll stays level. Look-ahead is zero.

#### Runtime verification

- **Startup and translation.** The first rendered 1280 × 720 frame opened in Dynamic Strike with a 40 m range and target pixel (640, 417.6). Body and camera had zero drift in the hover sample. Forward and diagonal flight each reached 40 m/s. Reverse and both strafes preserved body and camera yaw through release.
- **Turning.** A 90° hover turn left the body stationary. After release, the body held 90° while the camera went from 78.32° to within 1° of the body in 0.32 s, with zero measured overshoot. W+D produced a full 360° right turn at 6 m altitude. With W still held after releasing D, the helicopter returned to straight 40 m/s flight. Reversing yaw across 0° in both directions produced no long-way step. The largest sampled camera yaw step in that reversal was 1.13°.
- **Wall-limited yaw.** At the west wall of `ApartmentsWest`, the collider rejected the full 40° input attempt. Camera heading stayed on the accepted body heading. The fuselage recorded zero overlaps and moved away on the first reverse tick.
- **TowerEast clipping.** At (289, 6, −274), the nominal camera eye was inside the tower. The sweep held the actual camera outside at 20.62 m. During the left turn and recovery, none of 128 physics or corresponding rendered-eye samples entered a building. The boom extended to 40 m without changing back to contraction in the sampled recovery.
- **ApartmentsWest visibility.** At (192, 6, −263), the nominal eye was outside the building and its sightline to the helicopter was fully blocked. Retraction to 6.26 m cleared the central sightline, but the tail and parts of the silhouette were cropped. Strafing left restored the 40 m framing and a clear view. Tight wall approaches can still restrict peripheral visibility.
- **Modern Arcade regression.** A separate launch selected Modern Arcade before scene startup. W projected straight up and D straight right. The helicopter heading turned to −90° under D while the camera basis stayed fixed. A fresh saved-scene launch then confirmed Dynamic Strike as the default. A temporary bank and pitch left the camera transform unchanged. The final editor and game logs showed no new errors, and Godot AI MCP read the project and scene after stopping.

#### Captures

- [Dynamic Strike motion recording, 14 s](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/dynamic-strike-motion.mp4>). Reverse starts at 0.58 s, strafing at 2.53 s, hover turn at 5.70 s, yaw release at 6.60 s, moving turn at 7.52 s, and straightening at 11.12 s.
- [Yaw released, body 90° / camera 78.32°](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/turn-released.png>) · [Settled, body 90° / camera 89.99°](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/turn-settled.png>)
- [TowerEast north approach](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/tower-north-approach.png>) · [During the turn](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/tower-during-turn.png>) · [Recovered framing](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/tower-after-turn.png>)
- [ApartmentsWest north approach](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/apartments-north-approach.png>) · [Recovered after strafe](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/dynamic-strike/apartments-after-strafe.png>)

For the playtest, reverse and strafe from hover, turn 90° and release, then hold W+D and release D while keeping W held. Try both urban approaches and compare the camera movement with Modern Arcade. Phase 1C remains open for approval of movement and camera feel.

### Phase 1C-3 · Visual flight tilt and banking

The baseline ran forward at 40 m/s, turned, and braked with `VisualRoot` at its authored identity transform. The flight controller updated physical movement and yaw. `RotorLoop` animated only the two rotor pivots.

Both profiles now apply a single rest-relative pitch and roll to `VisualRoot` after movement and the collision-safe yaw step. The controller measures actual displacement in the accepted physical yaw frame and uses the shortest signed yaw change for turn rate. Forward speed sustains pitch, forward acceleration adds a dip, and deceleration with forward thrust released or reversed produces a nose-up braking phase. Accepted yaw drives the bank during turns. Deliberate strafe drives bank during lateral flight. The pitch and bank limits apply to the combined visual pose.

#### Inspector tuning

The helicopter's **Flight Animation** group enables tilt by default. It contains 22° maximum forward pitch, 16° sustained forward pitch, 12° maximum reverse pitch, and 12° braking pitch. Bank settings are 30° moving turn, 12° stationary turn, and 35° strafe, with a 35° combined limit. Pitch, bank, and recovery responses are 7, 8, and 5 s⁻¹. Movement and accepted-yaw thresholds are 0.5 m/s and 3°/s. **Show Temp Tilt Debug** toggles the hidden-by-default `TempTiltDebug` readout. **Flight Animation Enabled** restores the authored visual basis when disabled.

#### Runtime measurements

Native Godot 4.8 stable ran the saved scene at 1280 × 720 and 60 physics ticks per second. Positive pitch is nose-up, positive roll lowers the left skid, positive lateral speed is right, and positive yaw is a left turn. Angles are relative to the visual rest pose.

| Case and sample | Pitch ° | Roll ° | Forward m/s | Lateral m/s | Accepted yaw °/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1. Hover, no input | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 |
| 2. W at full speed | −16.01 | 0.00 | +40.00 | 0.00 | 0.00 |
| 3. W release, peak at 0.55 s | +11.34 | 0.00 | +15.25 | 0.00 | 0.00 |
| 4. S sustained reverse | +12.00 | 0.00 | −40.00 | 0.00 | 0.00 |
| 5. A hover turn, 0.92 s | 0.00 | +11.99 | 0.00 | 0.00 | +100.00 |
| 6. D hover turn, 0.92 s | 0.00 | −11.99 | 0.00 | 0.00 | −100.00 |
| 7. Q sustained left strafe | 0.00 | +35.00 | 0.00 | −40.00 | 0.00 |
| 8. E sustained right strafe | 0.00 | −35.00 | 0.00 | +40.00 | 0.00 |
| 9. W+A, 0.52 s into the turn | −15.71 | +29.10 | +33.39 | +19.31 | +100.00 |
| 10. W+D, 0.52 s into the turn | −15.71 | −29.10 | +33.39 | −19.31 | −100.00 |
| 11. W+Q sustained | −11.32 | +24.75 | +28.28 | −28.28 | 0.00 |
| 12. W+E sustained | −11.32 | −24.75 | +28.28 | +28.28 | 0.00 |
| 13. W→S, 0.65 s into reversal | +11.70 | 0.00 | +20.50 | 0.00 | 0.00 |
| 14. W+E released, both axes stay within 1° after 1.13 s | +0.94 | −0.09 | 0.00 | 0.00 | 0.00 |
| 15. W+A at ApartmentsWest wall, 0.40 s into blocked turn | −0.05 | 0.00 | 0.00 | 0.00 | 0.00 |
| 16. Modern Arcade, W sustained / W→D at 0.30 s / D sustained / released | −16.02 / −11.43 / −16.89 / +0.01 | 0.00 / −25.56 / −0.01 / 0.00 | +40.00 / +16.45 / +40.00 / 0.00 | 0.00 / −30.02 / 0.00 / 0.00 | 0.00 / −240.00 / 0.00 / 0.00 |

- **Continuous sequence.** W settled at about −16° pitch. Adding D moved the right skid down by about 29° despite local leftward drift. Holding W after releasing D brought roll to within 0.02° of level while pitch stayed near −16°. The final W release showed the measured braking phase before hover.
- **Isolation.** The physical root stayed yaw-only at 6 m. Collider, ground ray, and camera target local transforms matched their authored values. At the same physical pose and camera state, toggling tilt preserved body pose, velocity, camera pose, and target framing. Camera pitch remained about −35.93°. Both rotors advanced under combined tilt and their local hub positions stayed fixed. A left turn crossing the yaw wrap held about 100°/s.
- **Clipping.** Conservative mesh bounds across the sampled cases, including the 35° bank, gave minimum ground clearances of 3.19 m at the skids, 4.39 m at the tail, and 4.57 m at the rotor tips. At the west wall of ApartmentsWest, the visual nose and some main rotor blades extended into the wall while the body was at contact. Collision geometry remains the authored fuselage box.
- **Regression and logs.** Modern Arcade reached forward flight, turned right to −90°, and settled with its fixed camera. A fresh saved launch through Godot AI MCP confirmed Dynamic Strike, gameplay camera, and hidden debug label. Baseline, final, and native logs showed no project errors. The runtime stopped and MCP still read the project and scene tree.

#### Captures and playtest

- [Continuous gameplay recording, 6.9 s](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/flight-tilt-sequence.mp4>) · [Normal gameplay W+D frame](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/gameplay-forward-right.png>)
- [Side · forward pitch](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/side-forward.png>) · [Side · braking](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/side-braking.png>) · [Side · reverse](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/side-reverse.png>)
- [Rear · left bank](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/rear-left-bank.png>) · [Rear · right bank](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/rear-right-bank.png>) · [Combined left turn](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/combined-forward-left.png>) · [Combined right turn](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/combined-forward-right.png>)
- [ApartmentsWest visual overlap](<C:/Users/Prime 3/.codex/visualizations/2026/12/10/01a260a4-7043-7810-8140-d2690d333f3e/flight-tilt/wall-visual-clearance.png>)

Hold W to full speed, add D, release D while continuing to hold W, then release W. Compare banking during Q/E strafe and judge how long the nose-up braking pose stays visible at normal gameplay distance. Phase 1C-3 is ready for playtest approval.
