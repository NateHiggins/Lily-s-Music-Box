# Steam accessibility declaration audit: V2, 2026-12-01 (refreshed 2026-12-05)

Evidence class: **INERT**. This is an audit report for release gate 0 (order **w8b592a0f8625**). It changes no
code and no requirement status, and it ticks no store box. It replaces the V1-era
`design/STEAM_ACCESSIBILITY_DECLARATION_AUDIT_2026-08-26.md`, which described a building, a controller scheme and a
caption catalogue that no longer ship.

- **Base:** `origin/main` at **af5cf516d** (refresh, 2026-12-05). The first pass was at **abc0e6f1a** (2026-12-01).
- **What the refresh covers:** the accessibility work merged in between: PRs 711, 713, 714, 717, 727, 728, 753,
  773, 791 (mouse look under the stretch, from 787), 795 (text size and subtitle size, from 789) and 798, and Lily's
  answers to all seven questions of §4. §6 lists what changed against the first pass, row by row.
- **Method:** source reading and the PRs' own lane receipts; no new Godot run was made for this refresh. Line
  numbers carried over from the first pass are at abc0e6f1a and may have drifted by a few lines; new citations name a
  file, a PR or a receipt at af5cf516d. Where a claim needs a human with a controller, a screen or ears, it says
  **MANUAL**.
- **Valve's labels:** read from <https://partner.steamgames.com/doc/accessibility_features> on 2026-12-01, not
  re-read for this refresh. Valve states no verification process, and that is a reason to be strict, not a licence.
  It has a **Captions** label, no controller label, no remapping label, and no photosensitivity guidance.

## 1. Verdict

| Steam label | 12-01 | Today | Why, in one line |
|---|---|---|---|
| **Custom Volume Controls** | Declare | **Not yet: one gap** | Six persistent sliders, including VOICE / TELEPHONE for speech, on the title screen and in game, but zero floors a category at -60 dB rather than muting it, and no true mute and re-enable is verified (G15, §2.7). |
| **Adjustable Text Size** | No | **Declare** | TEXT SIZE 100–200% on both sheets over a screen-relative interface, and since G16 the game boards' own text too, reads cleanly at 200% on all nine panels (§2.3). Lily confirmed it (**text_200_read_20261205**). |
| **Stereo Sound** | Declare after MANUAL | **Declare after one MANUAL listen** | Positional 3D audio through the bus tree; Valve asks for left/right placement, which needs one headphone check. |
| **Playable without Quick Time Events** | Declare after MANUAL | **Declare after MANUAL** | No QTE found (§2.9); the maintenance hold steps need a human to confirm none is a reaction test. |
| **Color Alternatives** | MANUAL first | **MANUAL first** | No mechanic carries meaning by colour alone (§2.4); the comic look over signage and keys needs a visual pass. |
| **Camera Comfort** | Not yet | **Declare** | No head bob, shake or blur; REDUCE CAMERA MOTION, settable from the title before the prologue, removes roll and holds the prologue's two forced camera moves still, and the other two can be skipped (§2.5; Lily's **access_camera_comfort_20261205**). |
| **Subtitle Options** | Not yet | **Declare** | Every spoken line is a subtitle with its speaker, Vantry's included, with SUBTITLE SIZE, SUBTITLE BACKGROUND (0-100%) and SUBTITLE POSITION (bottom or top), as Lily ruled (**access_subtitle_options_20261205**; §2.2). |
| **Captions** | Not yet | **Not yet** | 63 sound cues and the title song's full lyrics are captioned, but captions are off by default and thunder, ambience and other music are not captioned (§2.2). |
| **Save Anytime** | No | **No, by ruling** | Two diegetic manual saves in 4B plus autosave (§2.9). Lily chose that over save-anywhere (**access_manual_save_20261201**), so this label is not the target. |
| **Playable at Your Own Pace** | No | **No: one blocker** | Calls can now wait for ever (STOP THE CALL TIMER). The dream's pursuer is still real-time, slowed but not stopped by DREAM ASSIST (§2.9). |
| **Adjustable Difficulty** | No | **No: partial** | DREAM ASSIST is one assist switch; there is no difficulty setting, and the built maintenance assists are still not offered (G12). |
| **Keyboard Only Option** | No | **No** | Look still has no keyboard action to bind (G7). |
| **Mouse Only Option** | No | **No** | Walking needs keys or a stick (§2.1). |
| **Contrast Controls** · **Narrated Game Menus** · **Playable without Vision** | No | **No** | Absent (§2.3, §2.4). |
| **Chat Text-to-speech** · **Chat Speech-to-text** | n/a | **Not applicable** | The game has no chat. |

**The honest declarations today are Adjustable Text Size, which Lily confirmed at 200% on 2026-12-05
(**text_200_read_20261205**: "Yes, it reads well: declare Adjustable Text Size"), Camera Comfort (the G9 slice,
**access_camera_comfort_20261205**) and Subtitle Options (the G8 slice, **access_subtitle_options_20261205**). Two more labels are each one
short check away: Stereo Sound (a headphone listen) and Playable without Quick Time Events (the maintenance
steps).** Custom Volume Controls, declared on 12-01,
is held until each category can be truly muted and re-enabled
(G15, raised in Codex's review of this refresh).

**The store copy that is defensible today, outside the labels:**
- "Every control can be remapped, on keyboard and mouse and on a controller."
- "Text size and subtitle size, separately, from 100% to 200%, and a subtitle background and position you choose."
- "Every spoken line appears on screen, with the speaker named."
- "Captions for 63 gameplay sounds, with their direction, and for the lyrics of the title song."
- "Reduce flashing, reduce camera motion, tap-to-run, inverted look and a dream assist, all settable before the game
  begins."
- "Six independent audio categories."
- "Phone calls can wait as long as you need."

**The copy that is not defensible today:** "closed captions" (captions are off by default and thunder and
ambience are uncaptioned, G14), "colourblind mode", "photosensitivity safe", and "full controller support" until a real pad
has played the prologue (MANUAL; the code gap G2 is closed).

## 2. Findings by declaration

### 2.1 Input: remapping, keyboard and controller parity

**Remapping: SUPPORTED** (unchanged since 12-01).
- Every player action is in one registry with a keyboard-and-mouse column and a controller column
  (`game/scripts/input/input_actions.gd`). The bindings are saved to `user://input_bindings.json`, two slots per device,
  and applied at boot.
- The controls screen opens from the title screen and the pause sheet, is usable by focus alone, and refuses a save
  that would create a conflict (`game/scripts/ui/controls_remap_panel.gd`). At 200% text it opens with no control
  off the canvas (`C:/ov/logs/text_scale/stage2g/panels.log`).
- **Tests:** `game/tests/input_bindings_test.gd` (every player action has a row, no developer key does, no row is
  fixed, SAVE writes, applies and reloads).
- **Developer keys** stay out of the controls screen and behind a debug launch or an environment variable:
  - **F8** inspection runs only in a DEBUG launch, with developer overlays, or where a review tool enables it
    (`game/scripts/ui/shot_capture.gd:48`).
  - **F9** belongs to the mystery playtest, which exists only under `ORISON_MYSTERY_PLAYTEST=1`
    (`game/scripts/game/mystery_playtest.gd:3`).
  - Both were open questions on 12-01. They are gated in source; a check of the release export stays on the MANUAL
    list.

**Controller: the code gap is closed (PR 714, G2).**
- The controller's A now triggers `ui_accept` (`ENGINE_UI_EXTRAS`), as B already triggered `ui_cancel`.
  `AccessQuickWinsTest` sends real joypad events and shows a pad operating the title screen and both prologue skips.
- The pause sheet's and the controls screen's own pad shortcuts were removed with it (a focused checkbox had toggled
  twice), and the dialogue panel's own pad confirm runs only when Confirm is rebound away from A.
- Movement, look, direct manipulation, dialogue focus and the radio all had pad paths on 12-01 and still do.
- **Look under the stretch (PR 791):** since the text-scale stretch (PR 773), mouse look and captured drags had
  turned ⅔ as far at 1080p and ½ at 1440p. They now read the mouse's own travel, so the same hand movement turns the
  same angle at any window size, and LOOK SENSITIVITY means the same thing on every screen. The right stick turns at
  the same rate at 720p and 1440p. `LookStretchTest`, 13 checks, windowed.
- **MANUAL:** a real pad through the title screen, the prologue and the evidence wall. No test drives the wall with a
  pad.

**Keyboard-only and mouse-only (unchanged).**
- The look actions still have an empty keyboard column (`input_actions.gd:64-71`), so there is nothing to rebind
  look to (G7). On keyboard and mouse the radio knobs are turned with the mouse only.
- Walking needs keys or a stick.

**Hold or toggle.**
- **TAP TO RUN (TOGGLE)** (PR 714, G4): a tap latches running; a second tap or 0.35 s standing still releases it.
  Hold remains the default. Crouch is a toggle.
- Grab is click on, click off; turning a part is hold-only (`game/scripts/player/constrained_grab.gd`).

**Sensitivity and inversion.**
- **INVERT MOUSE LOOK Y** (PR 714, G5), beside controller invert Y. Mouse and controller sensitivity, dead zone and
  response curve are present, and all of them are on the title screen as well as the pause sheet
  (`game/scripts/ui/title_screen.gd:443-464`).

### 2.2 Subtitles and captions: Vantry, the residents and the songs

**Residents: SUPPORTED as always-on text.** Every resident tree, knock and loop scene draws through
`CaseDialoguePanel` with the speaker named, and a voice clip plays only when its speaker and text hash match the line
on screen (`game/scripts/audio/resident_heard_speech.gd`, `game/scripts/audio/loop_voice_playback.gd`).

**Vantry: SUPPORTED (PR 717, Lily's access_vantry_subtitles_20261201).**
- His spoken words now appear as an always-on subtitle line (`VantrySubtitle`) in the dialogue panel's speaker and
  line style. The text is each cue's authored caption, so what he says and when are unchanged.
- PR 727 stacks that line above any caption rows, so a sound caption, a sung line and his words never overprint one
  another (`CaptionSubtitleStackTest`, 720p and 1440p).
- His wordless babble is not subtitled. When captions are on, four babble cues still name him "Companion:" rather
  than "Vantry:" (`game/data/audio_cues.json`), which is the small remainder of G3.

**Other speech on screen.** The luncheonette's overheard opinions and the switchboard's `[who] text` call lines both
name the speaker. The call line was 13 px; it now follows SUBTITLE SIZE (§2.3).

**Songs: the title song is captioned (PR 713, Lily's access_song_captions_20261201, "Full lyric captions").**
- "Pull Up a Chair" is the only recording with sung words. It plays on the title screen, at the Harukiya show, in
  the finale and on the house radio, and its 24 lines are captioned, timed from the show score's breaths
  (`game/data/song_captions/pull_up_a_chair.json`, `SongCaptionsTest` 16/16). Lily heard the two uncertain spots and
  ruled both fine (**song_caption_breaths_20261201**).
- Adela's other set-list songs have no audio, so there is nothing to caption. Instrumental music is not captioned.

**Sound captions.**
- One switch, CAPTION GAMEPLAY AND DREAM SOUND CUES, **off by default**, on both sheets.
- `game/data/audio_cues.json` holds **63 captioned cues** (62 on 12-01), with a direction but no distance, by design.
- **Not captioned:** thunder, ambience, footsteps and instrumental music. A caption player gets "rain on metal" but no
  thunder.
- **Display:** outlined text with no background, at a fixed position (`game/scripts/ui/audio_caption_layer.gd:87-88`),
  sized by SUBTITLE SIZE.

**Caption controls: SUPPORTED.** SUBTITLE SIZE (100–200%, separate from TEXT SIZE) scales the dialogue panel, the call
line, Vantry's line, sound and dream captions, the overheard lines and the Harukiya notice, and each grows upward to
stay on screen (PR 795, `TextScaleTest`).

**Background and position: SUPPORTED (the G8 slice; Lily's access_subtitle_options_20261205).**
- **SUBTITLE BACKGROUND,** 0-100% in 5% steps, default 0% (today's look), puts a near-black band behind dialogue
  (speaker and line), the call line, Vantry's name and line, and every sound and dream caption row. A caption row's
  band is as wide as its words.
- **SUBTITLE POSITION,** BOTTOM (default) or TOP, moves captions, the call line and Vantry's line. At the top they
  stack without overprinting: caption rows, then the call line, then Vantry. The dialogue panel stays put.
- **The open call desk:** at the bottom, caption rows now rise above it instead of printing over its controls. That
  overlap predates G8 and showed at default settings.
- One reader, `game/scripts/ui/subtitle_style.gd`; both settings are on the title and pause sheets with shared copy.
- `SubtitleOptionsTest` sets both through each sheet's own controls and APPLY and reads the real surfaces: the band
  on each, the top and bottom stacks, nothing over the open desk, the dialogue panel unmoved, dream captions alone,
  and the bands gone again at 0%. Its windowed photos were read by eye.

### 2.3 Text size

**SUPPORTED, after one MANUAL look (PRs 773 and 795; Lily's text_scale_* rulings of 2026-12-02).**
- **The interface scales with the screen** (PR 773, **text_scale_stretch_20261202**): the `canvas_items` stretch on
  the 1280×720 base, so 2D text is 1.5× at 1080p, 2× at 1440p and 3× at 4K instead of shrinking. Wider windows get
  more room, not letterboxing. `StretchStage1Test`.
- **Small labels raised** (**text_scale_small_labels_20261202**): 10–12 px became 13–14 px, and `TextScale` keeps a
  13 px floor at any setting.
- **TEXT SIZE** (PR 795), 100–200% in 10% steps, on the title screen and the pause sheet, re-sizes everything on
  screen when saved. Controls that set no size (buttons, checkboxes, list rows) follow through the engine's default
  theme. The newspaper, pocket paper and cookbook readers enlarge and reflow the whole page.
- **The number Valve asks about.** The first pass read Valve as asking for about 38 px text at 1080p, or a setting
  that reaches it. At 1080p and 200%, a 13 px label draws at 39 px, the 15 px dialogue speaker at 45 px and the 21 px
  dialogue line at 63 px.
- **On screen at 200%.** `TextScaleTest` photographs the title settings, the pause sheet, dialogue, captions and the
  call desk (`C:/ov/logs/text_scale/stage2d/TextScaleTest/`). A second harness opens the songbook, darts, point-ball,
  dead letters, bookshelf, controls, fourth wall, Otis and arcade panels at 200% and finds no visible control off the
  canvas in any of the nine (`C:/ov/logs/text_scale/stage2g/panels.log`). PR 798 outlined the title's unchecked
  boxes and probed them at 200%.
- **Left as they are, on purpose:** the arcade cabinets' attract screens (in-world textures), two title cards sized
  to the viewport, the controller cursor glyph and the developer panels. World text (slips, evidence cards, signs) is
  read by bringing it close with the reading zoom, as Lily ruled (**text_scale_world_text_20261202**).
- **The 200% read (2026-12-05).** The nine panels were captured at TEXT SIZE and SUBTITLE SIZE 200%, windowed, at
  1920×1080 and 2560×1421 (the hidden desktop's tallest window), and every capture was read by eye
  (`C:/ov/reports/text200_20261205/`, private). Every Label and Button reads cleanly at both sizes, with nothing
  clipped or overlapping. Two findings:
  - **G16: board text ignores TEXT SIZE.** Labels drawn into the game boards with `draw_string` keep fixed sizes:
    the bookshelf's spine titles at 11 px (`game/scripts/ui/bookshelf_panel.gd:195`); the dead-letter wall's unit
    numbers at 15 px, "you" at 12 px, surname plates at 11 px and drawer label at 15 px
    (`game/scripts/ui/dead_letters_panel.gd:199-218`); and the Otis panel's landing letters at 17 px, floor names
    at 12 px and riders' destinations at 11 px (`game/scripts/ui/otis_panel.gd:155-175`). Four are under the 13 px
    floor Lily ruled (**text_scale_small_labels_20261202**). They stay legible at 1080p (16–25 px) but do not grow.
    Fixing it means scaling each board's geometry with the factor so the text still fits its box.
  - **Controls screen:** at 200% the controller column's second slot runs past the panel's right edge. It can be
    reached by horizontal scrolling, so nothing is lost, but it is clipped until the player scrolls.
  - **Controls screen headings** (Codex's review of the captures): at 200% the two column headings, fixed 260 px
    cells side by side (`game/scripts/ui/controls_remap_panel.gd:226-227`), run together as "KEYBOARD &
    MOUSECONTROLLER". The bounds check cannot see it. It belongs with G16's fix.
- **G16 closed (the G16 slice, branch `claude/text-scale-boards-g16-20261205`).** The three boards' text now sizes
  from `TextScale.px` with the 13 px floor, and each board's geometry grows with the factor: the shelf taller, the
  letter wall wider (with "you" on its name plate in dark ink), the Otis shaft wider with each landing laid out from
  its label sizes. The controls headings scroll with the rows, spaced and wrapping, and the sheet widens with the
  factor so the second controller slot is on it. Re-captured at 200% (1920×1080, 2560×1421) and 100% (1920×1080)
  and read by eye: everything reads cleanly, nothing is clipped or overlapping, and the 100% layout is unchanged
  but for the floor (`C:/ov/reports/text200_20261205/after/`, `after2/`, private). Codex's intake then found the
  Otis car hiding its own landing's letter and name, as it always had; the labels are now drawn over the car.
  Lily confirmed the 200% sheet (**text_200_read_20261205**).
- **MANUAL, still owed:** a person reads the main sheets (title, pause, dialogue, captions) at 200% on a real 1080p
  screen; the TextScaleTest photos cover their layout, not a reading.

### 2.4 Colour, contrast and the comic look

Unchanged since 12-01 apart from PR 798, which gives the title sheet's unchecked boxes a visible outline on the dark
ground.
- The red string is one colour, so colour carries no distinction on the wall; the season bands carry month letters
  as well as tints.
- No mechanic was found that carries meaning by colour alone.
- The comic look reduces the world to ink-on-manila tones, keeps lettering and the companion in colour, and can be
  switched off.
- **MANUAL:** signage, keys and lamp states in the comic look before declaring Color Alternatives.
- No colourblind mode, contrast mode, screen reader or text-to-speech.

### 2.5 Camera motion

- **No head bob, screen shake or motion blur** in play (unchanged).
- **REDUCE CAMERA MOTION** (renamed from REDUCE CAMERA ROLL by Lily's **access_camera_comfort_20261205**; the
  setting key is still `reduce_camera_roll`) removes the traffic stagger and altered-gravity roll, and cuts the companion's flight and the
  mirror crossing. Since PR 714 (G1) it is on the **title screen** as well as the pause sheet, so it can be set before
  the prologue. `AccessQuickWinsTest` checks that the title sheet shows, loads and saves it; no test yet asserts
  the roll removal itself.
- **Field of view** is fixed at 72°, with authored close looks of 40° to 100°.
- **Forced camera moves in the prologue (G9, closed by the G9 slice):** the death-skyline push-in from 64° to 46°,
  the temporal sky, the stinger and the waking. The sky and the stinger can be skipped, and since G2 a pad can skip
  them too. Under REDUCE CAMERA MOTION, as Lily ruled, the death shot keeps one lens and position (the framing the
  push-in arrives at), and the waking cuts from sitting to standing behind a 0.35 s black dip either side; with it
  off, both play exactly as authored (`game/scripts/game/prologue_death_skyline.gd`,
  `game/scripts/game/prologue_waking.gd`). `CameraMotionTest` sets the box through the pause sheet and plays the
  real opening: one lens and position across the skyline, only sitting or standing in the waking with the dip at
  the cut, the authored motion with the setting off, and the hand-back to the player (22 checks).

### 2.6 Flashing and photosensitivity

Valve has no photosensitivity label; this is a duty of care.

**REDUCE FLASHING (renamed from SUPPRESS LIGHTNING FLASHES), now on the title screen too (PR 714, G1).** A new
player can set it before the prologue's flashes.

**Gated, as on 12-01:** lightning, sky phenomena flagged as flashes, gas-lamp breathing, vehicle light tremor, tram
arcs, and the prologue's white veils.

**Newly gated (PR 714, G6, Lily's access_flicker_beats_20261201, "They become slow dips"):** the six flickers that
sat inside the 3–30 Hz band.

| Source | Before (and still with the switch off) | Under REDUCE FLASHING |
|---|---|---|
| Intrusion stutter | 5 near-black dips, about 7.7 Hz | slow dips |
| Broken gas mantle | up to about 6.5 Hz at ±40% | slow dips |
| Carried-lamp contact chatter | 9 Hz at ±25% | slow dips |
| Faulty exterior fixture | on-off chatter | slow dips |
| Neon dropouts under infection | letters or name out for 0.06–0.34 s | slow dips |
| Phone glitch and mains flicker | about 9.5 Hz | slow dips |

The switch is **off by default**, so a player who never opens the settings still meets these. That is Lily's design
(the horror beats stay), and it is why "photosensitivity safe" is not defensible copy. The store page should carry
a flashing-lights notice that names the REDUCE FLASHING switch.

### 2.7 Audio sliders

Unchanged: six persistent sliders (MASTER, GAMEPLAY / CLUES, VOICE / TELEPHONE, WORLD / WEATHER, MUSIC, INTERFACE)
over 18 buses, on both sheets. Still missing: a dialogue slider separate from the telephone, and a mono downmix
(G10).

**Held: Custom Volume Controls (G15).** The first pass declared it; Codex's review of this refresh found the gap.
`GameBoot.apply_audio_settings()` writes only each bus's volume in dB, and `audio_bus_db()` floors a slider at zero
to `linear_to_db(0.001)`, which is -60 dB, not a mute (`game/scripts/game_boot.gd:270-299`). Nothing in the settings
path calls `AudioServer.set_bus_mute`. A category at zero is very quiet, not silent, and no test shows it muted and
then restored. Declare the label once zero mutes the bus, raising the slider unmutes it, and a test covers both.

### 2.8 Difficulty and assists

- **No difficulty setting.**
- **DREAM ASSIST** (PR 711, Lily's access_dream_assist_20261201): one switch, off by default, on both sheets. In
  dreams the pursuer moves at 0.7× speed, floor grace doubles from 0.5 s to 1.0 s, and hazards warn from 1.35× as far
  and 1.6× as long. Lily kept these numbers (**dream_assist_tuning_20261201**). `DreamAssistTest` 12/12.
- **ALWAYS USE GRADUAL SLEEP WARNING** (PR 717, Lily's access_dream_warning_20261201): with it on, every dream begins
  gradually, even one whose profile allows only a sudden start; the first pass's Q5 is closed.
- **Temporal-loop companion hints** and **dream guide bells**: unchanged.
- **Built but not offered (G12):** the maintenance steps' `hold_assist` and `precision_scale` multipliers of 1–4×
  (`game/scripts/game/maintenance_activity_run.gd:23-41`). No caller passes them and no setting exposes them.
- **Cannot be softened:** the hidden sanity pressure.

### 2.9 Saving, pause and time pressure

- **Saving (PR 728, Lily's access_manual_save_20261201 and its three part rulings).** Two manual saves, each an act
  in 4B by direct manipulation: wind the bedside alarm clock one full turn, or press the dater onto the desk's
  day-book. Each keeps the day through `RealityState.save_game()` and prints the ruled slip. Autosave and the bedside
  reload continue. Title Continue returns the clock, the day stamp and the bedside position (PR 753). This is not
  Save Anytime, and Lily chose it over saving anywhere.
- **Pause** is unchanged: Escape or Start, refused during a call, while seated or under another pause. Whether it
  opens during prologue cutscenes is **MANUAL**.
- **Calls (PR 717, Lily's access_call_timer_20261201):** STOP THE CALL TIMER, off by default, on both sheets. With
  it on, a call's reply window never runs out and an explicit SAY NOTHING reply gives silence's outcome. The first
  pass's Q1 is closed.
- **The dream's pursuer** is still real-time. DREAM ASSIST slows it; nothing stops it. This is the one remaining
  blocker for Playable at Your Own Pace, and it is the dream's design, not an oversight.
- **No QTE** found.

## 3. Gaps that remain, ranked

Closed since 12-01: **G1, G2, G4, G5, G6** (PR 714), **G11** (PRs 773, 795), **G16** (the G16 slice), **G9** (the G9 slice), **G8** (the G8 slice), and most of **G3** (PR 717) and **G13**
(PR 728, to Lily's ruled scope). The costs are estimates for one developer, including the test each change needs.

| Rank | Gap | Cost | Unlocks |
|---|---|---|---|
| 1 | **G15** A slider at zero mutes its bus (`set_bus_mute`) and raising it unmutes; a test covers mute and re-enable for all six categories | hours | **Custom Volume Controls** |
| 2 | **MANUAL pass** (below): a headphone listen, the maintenance steps, the comic look, a real pad, pause in cutscenes, F8/F9 in an export | about a day of play | Stereo Sound, no-QTE; the controller claim; Color Alternatives |
| 3 | **G3 (rest)** Name the four babble cues "Vantry:" | an hour | none (consistency) |
| 4 | **G14 (new)** Captions for thunder and key ambience, and captions on by default or offered on first launch | 1–2 days | **Captions** |
| 5 | **G10** Mono downmix on Master; split Dialogue from Telephone | about a day | none |
| 6 | **G12** Expose `hold_assist` and `precision_scale` as an assist setting | 1–2 days | Adjustable Difficulty, in part |
| 7 | **G7** Keyboard look actions, plus a keyboard path for the radio knobs | 2–3 days | Keyboard Only Option |
| 8 | — Narrated menus or a screen reader | weeks; Godot 4.7's accessibility server needs evaluating first | Narrated Game Menus |

**Not targets, by ruling or by design:** Save Anytime (Lily ruled two diegetic saves) and Playable at Your Own Pace
(the dream's real-time pursuer). Neither should be declared.

**Suggested order:** G15 first, since it is hours of work and restores the one label the first pass declared. Then
the MANUAL pass, which is cheap and moves two labels to Declare. Then G14, which brings the Captions label within
reach; whether captions default on is Lily's call. G3's rename can ride with G14.

## 4. Lily's answers to the first pass's questions

All seven were answered on 2026-12-01 and all seven are built.

| Q | Ruling | Answer | Built in |
|---|---|---|---|
| Q1 | **access_call_timer_20261201** | Keep silence as an answer, but add a setting that stops the timer | PR 717 |
| Q2 | **access_dream_assist_20261201** | Yes, as one switch | PR 711 |
| Q3 | **access_song_captions_20261201** | Full lyric captions | PR 713 |
| Q4 | **access_vantry_subtitles_20261201** | Show them as subtitles like residents' lines, always on | PR 717 |
| Q5 | **access_dream_warning_20261201** | Force the gradual beginning for that dream instead | PR 717 |
| Q6 | **access_flicker_beats_20261201** | They become slow dips, as the prologue's veils already do | PR 714 |
| Q7 | **access_manual_save_20261201** | A manual save at the bed and the 4B desk as an act in the world, keeping the bedside reload | PR 728 |

No new question is raised here. Whether captions should default on (G14) is a design call for Lily when that gap is
taken up.

## 5. Sources

- Valve, *Accessibility Features*, <https://partner.steamgames.com/doc/accessibility_features>, read 2026-12-01.
- Production source and tests at **af5cf516d**, and at **abc0e6f1a** for line numbers carried over, as cited inline.
- PR descriptions and lane receipts of PRs 711, 713, 714, 717, 727, 728, 753, 773, 791, 795 and 798, and the text-scale
  receipts in `C:/ov/logs/text_scale/stage2d` and `stage2g`.
- The superseded V1 audit: `design/STEAM_ACCESSIBILITY_DECLARATION_AUDIT_2026-08-26.md`. Its §9 evidence template
  still applies to every future claim.

## 6. What changed in this refresh

| Label | 12-01 | 12-05 | Moved by |
|---|---|---|---|
| Custom Volume Controls | Declare | Not yet: one gap (G15) | Codex's review: zero is -60 dB, not a mute |
| Adjustable Text Size | No | Declare | PRs 773, 795; the G16 slice; Lily's **text_200_read_20261205** |
| Camera Comfort | Not yet | Declare | PR 714 (G1); the G9 slice; Lily's **access_camera_comfort_20261205** |
| Subtitle Options | Not yet | Declare | PRs 717, 727, 795; the G8 slice; Lily's **access_subtitle_options_20261205** |
| Captions | Not yet | Not yet | PR 713 (lyrics), one cue added |
| Save Anytime | No | No, by ruling | PR 728 |
| Playable at Your Own Pace | No | No: one blocker | PR 717 (call timer) |
| Adjustable Difficulty | No | No: partial | PR 711 |
| Controller claim (no label) | blocked by G2 | MANUAL only | PRs 714, 791 |

## What this document does not do

It implements nothing, ticks no box and drafts no store page. Where only a human can confirm a claim, it says
**MANUAL** and stops there.
