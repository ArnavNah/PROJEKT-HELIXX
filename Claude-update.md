# Claude update · Polish and feel suggestions

**Status:** Suggestions only. Nothing here is approved or implemented. Approved decisions belong in [GAME_DESIGN.md](GAME_DESIGN.md), milestone changes in [ROADMAP.md](ROADMAP.md), and implementation state in [DEVELOPMENT.md](DEVELOPMENT.md).

**Written:** 2026-12-22, during Phase 2A (owner playtest pending).

**Sources:**
- Read: AGENTS.md, GAME_DESIGN.md, the ROADMAP.md table, and the start of DEVELOPMENT.md.
- Skimmed: the tuning variables in `helicopter_controller.gd`, `hybrid_camera_controller.gd` and `weapon_hardpoint.gd`, not the code itself.
- Searched: short web-search summaries of the reference games, not playthroughs.

---

## 1. Diagnosis: why it can feel "AI-generated"

A lot of polish already exists: rotor vibration, sway, bob, wingtip trails, jink easing, tracers, brackets and shake sliders. The problem is **uniformity**:

- Every motion uses the same exponential smoothing (`1 - exp(-rate * delta)`), so nothing overshoots, anticipates or snaps.
- Many effects run all the time, so the image is busy at rest and has no contrast when something happens.
- Two camera presets plus many F3 sliders mean no single tuning has been designed and locked in.

**Rule of thumb:** fewer effects, more contrast, more player decisions. Calm baseline, strong events.

---

## 2. What the reference games teach

| Reference | Key lesson | Application to HELIXX |
| --- | --- | --- |
| **Soviet Strike** | The helicopter drifts slightly when changing direction. The side-slide (jink) moves you sideways while the nose stays on target. Main complaint: being shot from off-screen. | Fast side-slide, heavier turning, slight drift. The nose holding its aim suits the auto-aiming nose gun. |
| **Nuclear Strike** | Tighter and more responsive than Soviet Strike, with height mostly handled for you. Hovering to winch up armour, fuel, ammo and hostages creates tension. The camera still has blind spots. | Aim for "tight with a little drift", not floaty. Camera look-ahead is essential. The winch suits the rescue objective. |
| **Deep Rock Galactic: Survivor** | Auto-fire works because firing arcs and facing direction matter. Terrain creates choke points. A frantic extraction run ends each mission. | A limited forward arc for the nose gun means flying is aiming. An extraction finale fits "deliver the crew to safety". |
| **Megabonk** | Auto-fire, so the skill is **momentum movement** (slides, chained jumps). High skill ceiling, but late-game effects become unreadable "neon soup". | A skill move that builds momentum (a jink chain or a dive). Keep effects readable when the horde is large. |
| **Vampire Survivors / Brotato** | Builds develop over a run, weapons combine, items trade one stat for another, and hit feedback is clear and punchy. | Wing weapons with visible trade-offs, already in the design. |

---

## 3. Fit with the approved design

**Keep (already approved):**
- The nose gun aims and fires automatically. The player's skill is movement and build choices.

**Withdrawn:**
- Manual firing for the main gun (conflicts with the approved design).
- Fuel or ammo limits. This would change the vision and needs owner approval; it is optional at most.

**Open in GAME_DESIGN.md, so fair to prototype now:**
- Camera angle, flight controls and targeting details.
- The nose gun firing arc and target-switching rules.

**Would add new scope (needs approval):**
- Winch pickups for rescues and upgrade crates.
- A momentum skill move (jink chain or dive).
- An extraction finale under pressure.

---

## 4. Polish suggestions for the current stage (Phase 2A)

These target the flight, camera and shooting loop that stays for the rest of the game. Enemy behaviour (Phase 3), upgrade screens (Phase 4) and mission UI (Phase 6) are not worth polishing yet.

### 4.1 Lock the foundation (cheap, biggest effect)
- **Choose one camera preset and one flight tune, and lock them as the defaults.** Keep F3 for development only.
- **Remove before adding.** Start with smooth sway, hover bob (`bob_height`) and constant rotor vibration all at 0, then bring back only what is missed.

### 4.2 Flight: procedural motion
- **Spring-based motion** for visual pitch and bank. The method comes from t3ssel8r's video *"Giving Personality to Procedural Animations using Math"*. Three settings (frequency, damping, response) give overshoot and anticipation, which reads as mass.
- **Anticipation:** the nose dips slightly before acceleration builds.
- **Uneven handling:** sideways movement is instant and tight, while turning is heavier. Revisit `heading_follow_rate 7.5` against `max_turn_speed 3.5`.
- **Different speed-up and slow-down:** fast initial acceleration that levels off, and a short drift when stopping. A `Curve` resource can shape this, building on `thrust_multiplier`, `counter_thrust` and `stop_drag_multiplier`.
- **Jink input buffer:** an early press (about 0.15 s) still triggers the jink.
- **Jink as a commitment:** a brief invulnerability window, a visible cooldown, a sound and a small camera kick. This builds on the existing perfect-jink hook.

### 4.3 Camera: framing
- **Look-ahead:** offset the frame toward where the helicopter is flying (velocity × about 0.3–0.6 s). This fixes the main complaint about both Strike games.
- **Dead zone:** small movements don't move the camera.
- **Separate smoothing for position, height and yaw.** Height should be the slowest so the horizon stays calm.
- **Threat-aware framing:** shift gently toward the current target or the nearest enemy cluster.
- **Zoom out with speed and with the number of enemies around.** Set it up now so it's ready for hordes.
- **Trauma-based shake**, from Squirrel Eiserloh's GDC talk *"Juicing Your Cameras With Math"*:
  - Each event adds trauma, which decays over time.
  - Shake strength is trauma squared.
  - Use smooth noise and short rotation kicks.
  - Use it only for events (hits, kills, explosions), make it directional, and keep it to 0.1–0.2 s.
- **FOV kicks:** about +5° on boost and on large explosions.
- **Off-screen threat arrows** at the edge of the screen.

### 4.4 Shooting: juice on the gun and the target
- **Gun spin-up and spin-down:** the barrels spin before firing and wind down after, with sound.
- **Shell casings** falling from the nose gun (simple pooled particles).
- **Barrel heat glow** during long bursts.
- **Target reactions:**
  - A one-frame white flash on hit, plus small knockback.
  - A smoke trail when damaged.
  - On death, the drone spirals down and crashes instead of popping. This builds on the existing BattleAftermath scorches and debris.
- **Hit-stop:** 30–60 ms, only on big kills or multi-kills.
- **Target-switching rules** (open decision):
  - A short "stickiness" delay before switching.
  - Prefer threats in front of the nose.
  - A visible bracket snap with a small scale pop when the target changes.
- **Lock-on tones** for wing weapons: a rising beep that becomes a steady tone when locked.
- Reference: Jan Willem Nijman's talk *"The Art of Screenshake"* (Vlambeer).

### 4.5 Audio (current state not checked; likely the biggest gap)
- **Rotor sound driven by flight:** pitch and volume follow speed and altitude changes, with Doppler on fly-bys.
- **Layered gunfire:** punch + mechanical + echo tail, with ±5% pitch variation.
- **A distinct kill-confirm "tick".**
- **Audio buses:**
  - A low-pass filter when the helicopter is damaged.
  - Lower other sounds briefly during explosions.

### 4.6 Visual identity (PS1 direction, GL Compatibility friendly)
- Vertex snapping and wobbly (affine) textures, as on the PS1.
- Dithering and a limited colour palette.
- A low internal resolution, scaled up with nearest-neighbour filtering.
- Strong distance fog, which also hides pop-in during hordes.
- Keep silhouettes readable and avoid the late-game "neon soup".

### 4.7 HUD
- A minimal Apache-style screen with green monospace text.
- Hit-direction indicators.
- Target brackets that snap onto targets with a small scale pop.

---

## 5. Proposed polish checkpoint (needs owner approval)

| # | Item | Effort | Main files (expected) |
| --- | --- | --- | --- |
| 1 | Lock camera and flight defaults, cut constant noise | Small | Camera presets, `helicopter_controller.gd` |
| 2 | Spring-based pitch and bank + jink input buffer | Small–medium | `helicopter_controller.gd` |
| 3 | Camera look-ahead + trauma shake | Medium | `hybrid_camera_controller.gd`, camera preset `.tres` |
| 4 | Gun spin-up, casings, drone hit flash and death spiral | Medium | `weapon_hardpoint.gd`, `test_drone.gd`, `battle_aftermath.gd` |
| 5 | Rotor and gun audio pass | Medium (needs sound files) | Helicopter and weapon scenes |
| 6 | PS1 look (vertex snapping, dither, fog, low resolution) | Medium | New shader, environment, project settings |

**Suggested order:** finish the Phase 2A owner playtest, then do items 1 → 2 → 3, which together answer the first-playable question "does flying feel good?". Then do 4, 6 and 5.

**Later phases (not now):** nose gun firing arc and target switching, then one wing weapon with a flight trade-off (for example, a heavy rocket pod with slower turning), then upgrades that change behaviour (the jink drops flares, missiles split) rather than only adding stats.
