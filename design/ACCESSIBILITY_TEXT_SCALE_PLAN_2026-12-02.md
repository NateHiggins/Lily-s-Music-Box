# Text scale (gap G11): plan

Evidence class: **INERT**. This is a plan, dated 2026-12-02. It changes no code, and building waits on the coordinator's go-ahead and on Lily's answer to **Q1** in section 6.

- **Source:** gap **G11** in `design/STEAM_ACCESSIBILITY_DECLARATION_AUDIT_2026-12-01.md` §2.3. There is no text scale setting and no stretch mode, and the menu labels are 10 to 12 px.
- **Base:** this plan was checked against `origin/main` at **1dfb10022**.

## 1. Where the game stands

- **No stretch mode.** `game/project.godot` sets a 1280×720 viewport and nothing under `window/stretch`, and there is no project theme.
  - So 2D UI is drawn at its literal pixel size whatever the window is.
  - At 1080p an 11 px label stays 11 px on a screen 1.5 times taller, and at 4K it is a third of its 720p size.
  - Valve's Adjustable Text Size asks for 38 px at 1080p, or a setting that reaches it.
- **Text sizes are set per control, in code.** There are 95 `add_theme_font_size_override` calls across 35 scripts, plus 16 local `_label(text, size, colour)` helpers.
  - The heaviest are `building_debug.gd` (25, developer only), `call_interface.gd` (6), the darts and point-ball panels, the songbook, `fourth_wall.gd` and `case_dialogue_panel.gd`.
- **Sizes today:**
  - Dialogue: 21, 17 and 15 px.
  - Pause sheet: 11 px labels.
  - Title sheet: 10 to 12 px.
  - Call subtitle: 13 px.
  - Bookshelf and dead letters: 15 px.
  - Sound captions and luncheonette overheard lines: the engine default of 16 px.
- **What already scales:** the newspaper panel scales itself 0.8 to 2.0 with the window (`newspaper_panel.gd:109-120`).
- **What is not 2D text at all:** world text is Label3D, 126 `font_size` assignments. That covers slips on the teletype, evidence-wall cards and the carried case. It is read by bringing it close; it does not scale with a UI setting.
- **Code that reads raw viewport pixels:** 74 call sites in 37 scripts use `get_visible_rect()`, `get_viewport().size` or `get_window().size`. These include:
  - cursor placement in a close look;
  - the pad cursor;
  - centred dialogs;
  - the newspaper fit;
  - the capture tools.
- **Layout constants:** 83 `custom_minimum_size` values fix layouts in pixels.
- **Tests that set a window size:** 12, for example the title tests at 1280×720 and 800×600.
- **Off-screen viewports:** 12 scripts render through SubViewports at fixed sizes, including the phone screen (480×384), the companion screen frame and the arcade machines. They are textures in the world and are not touched by a UI scale.

## 2. Two separate jobs

1. **Resolution independence.** The UI should keep its proportion of the screen at any resolution. Godot does this with the `canvas_items` stretch mode and the `expand` aspect on the 720p base: a 1080p window then draws all 2D at 1.5×.
2. **A player text size.** A setting should make text larger than the designed size, scaling text only, not whole panels. Valve wants subtitles scaled separately from other text, which is gap **G8**.

The first is one project setting with wide side effects. The second touches every text site, but each change is local.

## 3. Options

| Option | What it does | Reaches 38 px at 1080p? | Risk |
|---|---|---|---|
| **A** | `canvas_items` stretch, `expand`, base 1280×720 | Dialogue: 21→31 px. Menus: 11→16 px. **No.** | It changes what every default 1080p or 4K player sees (all UI 1.5× or 3×). The 74 pixel reads and 12 sized tests need auditing. Capture evidence shows the HUD and must be renewed. |
| **B** | A player TEXT SIZE setting (100–200%) applied through one helper to every font-size override, with a floor for the smallest text | Only with a large multiplier on small menus. Fixed-size panels overflow. | It touches 35 files and 16 helpers. Each panel needs a layout pass at 200%. The layout is untouched at 100%. |
| **C** (recommended) | **A** plus **B**: resolution independence first, then the text setting on top | Yes: dialogue 31 px at 100% and 39 px at 125%; menus 22 px at 150% and reach 38 px at 175% after a floor raise to 14 px | It has both sets of risks, staged so each lands on its own. |
| **D** | `content_scale_factor` as a whole-UI zoom slider, without a separate text setting | Yes at 2.5×, but panels then overflow 720p logical space | This is the cheapest. It enlarges whole panels, so a sheet already at full height scrolls or clips. Valve's text-size guidance is met, but not its subtitle separation. |

## 4. Recommended plan (option C), staged

**Stage 0: baseline, about half a day, no code.**
- Capture every 2D surface at 1280×720, 1920×1080, 2560×1440 and 3840×2160: title and its sheet, pause sheet, controls, dialogue, call, captions, Vantry subtitle, the panels (bookshelf, dead letters, newspaper, cookbook, songbook, darts, point ball, Otis, arcade), save notice, and loading slip.
- This extends `TitleServicesCapture` into a `UiSurfacesCapture`.
- It produces the measured before set and the list of panels that need a layout pass.

**Stage 1: resolution independence, about 2 to 3 days.**
- Set `window/stretch/mode="canvas_items"` and `aspect="expand"`.
- Audit the 74 pixel reads: most should read the logical size (`get_visible_rect()` already does). Window-size reads used for cursor maths move to `get_viewport().get_visible_rect()` or the camera's projection.
- Fix the 12 sized tests, and remove the newspaper's own scaling, which the stretch replaces.
- Renew the capture evidence, the surface packet and the first slice.
- **This visibly enlarges the UI for every player above 720p.** That is the right default, but it is Lily's decision (**Q1**).

**Stage 2: the TEXT SIZE setting, about 1 to 1.5 weeks.**
- One authority: `TextScale.px(size)`, which reads `settings.text_scale` (1.0 to 2.0) and applies a floor.
- A `TextScale.apply(control)` covers controls that use the default size, such as the captions and the overheard lines.
- Replace the 95 overrides and the 16 `_label` helpers with it, panel by panel. In the same pass, raise the smallest menu sizes from 10–11 to 13–14 px. That raise changes the default look, so it is part of **Q2**.
- Give each panel a layout pass at 200%: wrapping, scroll containers, and minimum sizes in logical units.
- A `subtitle_scale` setting, kept separate from the text setting, covers dialogue, the call subtitle, captions and Vantry, as Valve asks. It overlaps gap **G8** and could ship with it.
- The setting goes on both the title and pause sheets through `AccessibilityCopy`, as the other comfort settings do.

**Stage 3: world text, a decision rather than work.**
- Label3D slips, cards and case labels are read by bringing them close in the reading view, which zooms.
- The plan is to leave them, state that boundary in the store copy, and treat the reading zoom as their size control (**Q3**).

## 5. Risks

- **Every default player sees a change (stage 1).** UI above 720p grows: 1.5× at 1080p, 2× at 1440p and 3× at 4K. Panels already near full height at 720p (the title sheet, pause sheet and controls) keep their logical size, so they still fit. But anything positioned by raw window pixels will drift until the stage 1 audit is done.
- **Evidence churn.** Captures that include HUD or 2D (surface frames with the companion screen are 3D, but some reviews include 2D) change at stage 1. The capture evidence, surface and first slice need one renewal.
- **Input maths.** The close-look cursor, pad cursor and grab use screen positions. Under `canvas_items` the logical and window sizes differ, and any mix of the two misplaces the cursor. Each of the 74 sites gets a test or a reading.
- **Pinned scripts.** Most UI scripts are pinned by the bass fixture and construction records, so each stage needs a reseal after merge.
- **Text inside SubViewports does not change.** The phone screen (480×384, pixel-art fonts by design) and the arcade machines are world textures. That is correct, and should be stated in the store copy.
- **Layout overflow at 200%.** Fixed `custom_minimum_size` panels (83 values) will clip or wrap. Each needs a scroll or wrap decision.
- **Performance:** negligible. Stretch and font size do not change draw-call counts.

## 6. Questions for Lily

- **Q1:** Stage 1 makes the UI keep its share of the screen at any resolution, so it is 1.5× larger than today on a 1080p screen. **(a, recommended)** Yes. **(b)** Keep today's literal pixel sizes and offer only the text setting.
- **Q2:** The smallest menu labels (10–11 px) are raised to 13–14 px at the default text size. **(a, recommended)** Yes. **(b)** Keep them and rely on the setting.
- **Q3:** World text (slips, cards, case labels) stays read-by-bringing-close, with the reading zoom as its size control. **(a, recommended)** Yes. **(b)** Add a world-text size multiplier too.
- **Q4:** Subtitle size separate from text size, shipped with G8. **(a, recommended)** Yes. **(b)** One size setting for everything.

## 7. Order and cost

| Stage | Cost | Unlocks |
|---|---|---|
| 0 Baseline captures | about half a day | the measured before set |
| 1 Stretch mode | 2–3 days | resolution independence |
| 2 Text size, plus subtitle size with G8 | 1–1.5 weeks | **Adjustable Text Size**; with G8, **Subtitle Options** |
| 3 World text | a decision | — |

Each stage is its own PR, verified with `verify_candidate`, with the evidence renewed and the pins resealed by the coordinator.
