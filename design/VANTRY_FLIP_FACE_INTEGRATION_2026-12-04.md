# Vantry's flip face: what the flip-vane brief adds (2026-12-04)

Evidence class: **INERT**. A design note, not a checkpoint or receipt.

Work order **w44c45ecce000**. Lily sent an independent design brief for a
flip-vane robot face (32 x 12 tiles on vertical spindles). She wrote that where
it expands and improves the current system, we should integrate it. The game-loop
session weighed the brief against the code and split it into what we take and
what we leave. This note records that split, the reasons, and how the taken parts
were built. The brief itself stays outside the repo
(C:/ov/reports/vantry_flipvane_20261204).

## Taken

1. **Held in-between angles.** A tile's target is now a level from 0 to 4
   instead of a bit. Level 0 is dark (the tile turned half a revolution), level
   4 is light (angle 0), and levels 1 to 3 are held detents in between.
   - Clip rows keep "." for 0 and "#" for 4, and add "-", "+" and "*" for
     levels 1 to 3.
   - `set_pixels` still takes bits, so every two-level image lands on the same
     two stops as before.
   - The grey comes from geometry alone: a tile turned partway shows less of its
     light face under the existing lights. There is no shader or material change.
   - The brief gives the in-between detents as 45, 90 and 135 degrees. Our tile
     is a pair of back-to-back faces, so at those angles levels 0, 1 and 2 would
     all show the dark face or an edge, and they would read alike. Instead, the
     detents sit where the light face's visible width is roughly a quarter, a
     half and three quarters: 75, 60 and 45 degrees from the light face, all on
     the brief's 15-degree detent grid. The review sheet shows both ramps side
     by side.
2. **Springy motion.** The linear `move_toward` is replaced by a closed-form,
   underdamped spring (rate 40 rad/s, damping 0.5).
   - A flip overshoots its detent (by about 29 degrees on a full flip), swings
     back once, and the detent magnet takes it once its swing envelope falls
     under 0.05 rad. A full flip settles in about 0.21 s.
   - The spring is evaluated in closed form from each tile's start, so its
     timing does not depend on frame rate.
   - A tile given a new target mid-swing keeps its angle and speed.
   - The work budget is unchanged: at most 16 starts a frame, 32 moving tiles
     and 240 starts a second. `settled()` still means no tile is waiting or
     moving, so clips hold only after their tiles settle. A tile at rest is
     never touched.
3. **Wave ordering.** Changed tiles queue in sweep order instead of index order.
   - The default sweep runs left to right; a clip can set `"sweep": "centre"` to
     sweep outward from the centre.
   - Each column is released 4 ms after the one before it, counted from the
     change's own first column, so a small mouth change starts at once.
4. **Clicks that scale with the change.** The click uses the existing `tick`
   stream on the existing `State` bus, played through a pool of three voices.
   - A single tile gives one quiet tick at the old level and pitch.
   - A change of eight tiles or more fires most frames, with seeded pitch
     (0.88 to 1.2) and small start-offset variation. Detent catches add quieter
     ticks, so a full-face change sounds like a cascading zipper. It is up to
     5 dB louder as more tiles start.
   - No new audio files, buses or reverb.
5. **The brief's expressions as reaction strips.** Each is added to
   `companion_face_reactions.json` through `art/tools/build_companion_face_reactions.py`:
   - `happy_arch`, `heart_eyes` and `radial_shock` sweep from the centre.
   - `suspicious_squint`, `spiral_dizzy`, `drowsy_drift` and `polite_sweat`
     (the sweat-drop subtext leak) sweep from the left.

   Lily accepted the look (ruling **vantry_flipface_look_20261204**) and asked
   for two strips to be cleaned up, because at 4 mm pitch they read muddy.
   `spiral_dizzy` is now a pinwheel: a full-light ring per eye with a quarter
   gap, turning a quarter per frame and counter-rotating. `drowsy_drift` is one
   lid line per eye over a single grey row that closes on the out-breath, with
   one rising dot. The seven older strips regenerate byte for byte. The loader's limits (16
   strips, 16 frames, 250 to 2000 ms holds) are unchanged; there are now 14
   strips, and the longest has 14 frames. The drowsy strip uses a rising dot
   instead of the brief's "Z" glyphs, so no letters are added to the face.

None of the new strips is wired to a trigger. When Vantry shows which one is
Vantry's behaviour, and that is Lily's call. The review sheet presents them so
it can be filed with her.

## Left

- **Signal yellow and carbon black.** The approved ivory and dark native tiles
  stay.
- **The 12 mm tile and 12.8 mm pitch.** Our pitch is 4.18 mm, measured from the
  native model, and the 32 x 12 grid already matches.
- **BoxMesh tiles and the custom tile shader.** The tiles stay native glTF
  surfaces under the catalogue and surface requirements (RUL-006, RUL-008,
  RUL-012). Angle-based ambient occlusion comes from the real lights instead.
- **The brief's new lights and its camera framing rules.** The companion keeps
  its existing lighting and the player's own camera.
- **The WYRM-STACK minigame.** Ruling **vantry_wyrm_stack_20261204** decides it
  separately. Nothing for it is built here.

## Files

- `game/scripts/device/companion_tile_display.gd`: levels, detents, spring,
  sweep and clicks.
- `game/scripts/device/companion_face_player.gd`: the loader reads detent
  glyphs and an optional `sweep`.
- `art/tools/build_companion_face_reactions.py` and
  `game/data/device/companion_face_reactions.json`: the seven grey strips.
- `game/tests/companion_flip_face_test.gd` (`CompanionFlipFaceTest`): the
  levels, spring, sweep, clicks, the budget at rest, and hold-after-settle.
- `game/tests/companion_face_bench.gd`: 14 strips, with detent-aware poses.
