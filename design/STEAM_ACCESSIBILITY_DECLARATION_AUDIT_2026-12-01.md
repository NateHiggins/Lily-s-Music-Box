# Steam accessibility declaration audit: V2, 2026-12-01

Evidence class: **INERT**. This is an audit report for release gate 0 (order **w8b592a0f8625**). It changes no
code and no requirement status, and it ticks no store box. It replaces the V1-era
`design/STEAM_ACCESSIBILITY_DECLARATION_AUDIT_2026-08-26.md`, which described a building, a controller scheme and a
caption catalogue that no longer ship.

- **Base:** `origin/main` at **abc0e6f1a**.
- **Method:** source reading only; Godot was not launched and no test was executed. Every `file:line` below is at
  that commit. Where a claim needs a human with a controller, a screen or ears, it says **MANUAL**.
- **Valve's labels:** read from <https://partner.steamgames.com/doc/accessibility_features> on 2026-12-01. Valve
  states no verification process, and that is a reason to be strict, not a licence. Valve's list has gained a
  **Captions** label since August. It still has no controller label and no remapping label, and it gives no
  photosensitivity guidance.

## 1. Verdict

| Steam label | Today | Why, in one line |
|---|---|---|
| **Custom Volume Controls** | **Declare** | Six persistent sliders, including VOICE / TELEPHONE for speech, reachable from the title screen and in game (§2.7). |
| **Stereo Sound** | **Declare after one MANUAL listen** | Positional 3D audio through the bus tree; Valve asks for left/right placement, which needs one headphone check. |
| **Playable without Quick Time Events** | **Declare after MANUAL** | No QTE found (§2.9), but the maintenance hold-and-tolerance steps need a human to confirm that none is a reaction test. |
| **Color Alternatives** | **MANUAL first** | No mechanic found that carries meaning by colour alone (§2.4), but the comic look over signage and keys needs a visual pass. |
| **Camera Comfort** | Not yet | No head bob, shake or motion blur, and roll can be reduced, but only in game, and the prologue's forced camera moves cannot be turned off (§2.5). |
| **Captions** | Not yet | 62 non-speech cues are captioned, off by default; music, songs, ambience and thunder are not (§2.2). |
| **Subtitle Options** | Not yet | Resident speech is always on screen with the speaker named, but there is no size, background or position control, and Vantry's voice is caption-only (§2.2). |
| **Adjustable Text Size** | No | No scale setting and no stretch mode; menu labels are 10 to 12 px at a 1280×720 base (§2.3). |
| **Keyboard Only Option** | No | Remapping exists, but look has no keyboard action to bind (§2.1). |
| **Mouse Only Option** | No | Walking needs keys or a stick (§2.1). |
| **Save Anytime** | No | One autosave file, no manual save, no slots, and position is not saved (§2.9). |
| **Playable at Your Own Pace** | No | Calls give a 16 s reply window and the dream has a pursuer (§2.9). |
| **Adjustable Difficulty** | No | No difficulty setting (§2.8). |
| **Contrast Controls** · **Narrated Game Menus** · **Playable without Vision** | No | Absent (§2.3, §2.4). |
| **Chat Text-to-speech** · **Chat Speech-to-text** | Not applicable | The game has no chat. |

**The honest declaration today is one label, Custom Volume Controls, plus Stereo Sound after a headphone check.**
That matches August's count. What has changed underneath is a lot, and it moves three more labels within a few
days of work (§3).

**The store copy that is defensible today, outside the labels:**
- "Every control can be remapped, on keyboard and mouse and on a controller."
- "Six independent audio categories."
- "Every resident's spoken line appears on screen, with the speaker named."
- "Optional captions for 62 gameplay sounds, with their direction."

**The copy that is not defensible today:** "full subtitles", "closed captions", "adjustable text", "colourblind
mode", "photosensitivity mode", and "full controller support" until gap **G2** is closed and a pad has played the
prologue.

## 2. Findings by declaration

### 2.1 Input: remapping, keyboard and controller parity

**Remapping is SUPPORTED, which is new since August.**
- Every player action is in one registry with a keyboard-and-mouse column and a controller column
  (`game/scripts/input/input_actions.gd:54-262`, revision 9 at `:23`).
- The bindings are saved to `user://input_bindings.json`, two slots per device (`game/scripts/input/input_bindings.gd:4,13-14,262-270`),
  and applied at boot (`game/scripts/game_boot.gd:103-123`).
- The controls screen opens from the title screen and the pause sheet (`game/scripts/ui/title_screen.gd:466`,
  `game/scripts/ui/pause_services.gd:143`). It is usable by focus alone and refuses a save that would create a
  conflict (`game/scripts/ui/controls_remap_panel.gd:9,70-81,102-133`).
- **Tests:** `game/tests/input_bindings_test.gd` asserts:
  - every player action has a row and no developer key does (`:1423`);
  - no row is fixed (`:1429`);
  - developer keys are refused (`:328`);
  - SAVE writes, applies and reloads (`:1474-1485`).
- **Developer keys** are behind a debug launch or an environment variable, and none appears in the controls
  screen: F1, F2, V, F, H (`input_actions.gd:250-261`, `game_boot.gd:96-97`), F6 and F7 (`game/scripts/dev/developer_notes.gd:11-12,27-31`).
  - The August note about noclip on a bare key is closed (`game/scripts/player/player_controller.gd:598`).
  - **F8** (`game/scripts/ui/shot_capture.gd:180`) and **F9** (`game/scripts/game/mystery_playtest.gd:13`) are still
    hard-coded; check that both are gated in a release export.

**The controller is nearly complete, which is new since August.**
- **Movement and look:** the left stick moves and the right stick looks (`input_actions.gd:56-71`,
  `player_controller.gd:555-567`).
- **Direct manipulation on a pad:** A grabs and A releases, the right stick moves the held part, the D-pad sets
  depth and cycles the axis lock, LT turns the part, and B lets go (`player_controller.gd:1315-1327`).
  Tested at `input_bindings_test.gd:566,739,775,780,789,795-800`.
- **Dialogue:** the controller moves focus and confirms instead of using the number keys (`game/scripts/ui/case_dialogue_panel.gd:395-398`;
  test `:988`).
- **Radio:** the D-pad steps the selector and A plays (`game/scripts/device/companion_world_carrier.gd:431-443`; test `:1310`).
- **Evidence wall:** the red-string pins use the generic grab, so a pad should reach them
  (`game/scripts/building/orison_v2_loop_stage.gd:821-845`). No test drives the wall with a pad: **MANUAL**.

**Gap: the controller's A does not confirm `ui_accept` (G2).**
- Only `ui_cancel` has a pad event (`game_boot.gd:15-17`).
- The pause sheet and the controls screen work around this with shortcuts (`pause_services.gd:308-320`,
  `controls_remap_panel.gd:309-330`).
- The title screen does not (`title_screen.gd:636-648`). Nor do the prologue stinger and sky skips
  (`game/scripts/game/prologue_tardi_stinger.gd:218`, `game/scripts/game/prologue_temporal_sky.gd:354`) or the Otis panel
  (`game/scripts/ui/otis_panel.gd:210`).
- The input test says in its own scope note that it does not cover the title-screen button or a physical controller
  (`input_bindings_test.gd:1604`).
- **A pad player may be unable to start the game.** That needs a MANUAL check with a real pad before any controller
  claim.

**Keyboard-only and mouse-only.**
- The look actions have an empty keyboard column (`input_actions.gd:64-71`), so there is nothing to rebind look to
  (G7).
- Walking needs keys or a stick.
- On keyboard and mouse the radio knobs are turned with the mouse only.

**Hold or toggle.**
- Run is hold-only (`player_controller.gd:1477`) and crouch is a toggle (`:603-604`). There is no option to swap
  either (G4).
- Grab is click on, click off; turning a part is hold-only (`game/scripts/player/constrained_grab.gd:38-40`).

**Sensitivity and inversion.**
- Mouse and controller sensitivity, controller dead zone and response curve, and controller invert Y are all
  present (`game_boot.gd:53-54`, `player_controller.gd:879-908`, `pause_services.gd:247-278`).
- Mouse invert Y is absent (G5).
- The title screen offers the controller settings but not mouse sensitivity (`title_screen.gd:376-391`).

### 2.2 Subtitles and captions: Vantry and the residents

**Residents: SUPPORTED as always-on text.**
- Every resident tree, knock and loop scene draws through `CaseDialoguePanel`:
  - the speaker's name at 15 px (`case_dialogue_panel.gd:119-125,276-277`);
  - the line at 21 px, 17 px for long lines (`:47-49,186-212`);
  - replies at 17 px (`:338`).
- A voice clip only plays when its speaker and text hash match the line on screen
  (`game/scripts/audio/resident_heard_speech.gd:20-31`, `game/scripts/audio/loop_voice_playback.gd:7-8`). So no
  voiced resident line can play without its subtitle.
- **Tests:** `game/tests/resident_conversation_test.gd:312-314,450`, `game/tests/loop_voice_playback_test.gd:317`.

**Other speech on screen.**
- **Luncheonette:** the overheard opinions are text with the speaker named (`game/scripts/props/luncheonette_counter.gd:98-111,316`;
  test `game/tests/luncheonette_route_test.gd:287`), at the engine's default size.
- **Switchboard calls:** shown as `[who] text` at **13 px**, timed (`game/scripts/call/call_interface.gd:150-154,344-346`).

**Vantry: PARTIAL.**
- His 19 spoken words (`game/scripts/audio/prop_audio.gd:11-31`) appear only as sound captions ("Vantry: hello",
  `game/data/audio_cues.json`), and those are **off by default** (`game_boot.gd:76-78`).
- Some babble cues name him "Companion:" instead of "Vantry:".
- His field slips are Label3D on the teletype (`game/scripts/device/mechanical_teletype.gd:231-240`), flown to the
  foreground while being read (`game/scripts/device/companion_screen_frame.gd:129-136`). They are readable, but they
  are world text, not subtitles (G3).

**Not captioned at all.**
- Adela's songs at the Harukiya, the title song, and the broadcast music. The caption layer excludes music by design
  (`game/scripts/ui/audio_caption_layer.gd:3-4`).
- A radio slip names the record (`game/scripts/building/orison_v2_radio_prop.gd:85-98`), but there are no lyrics
  (**Q3**).

**Sound captions.**
- One switch, `gameplay_sound_captions`, off by default, drives both waking and dream captions
  (`title_screen.gd:331-335`, `pause_services.gd:225-229`).
- `game/data/audio_cues.json` holds **62 cues, all captioned**. They cover the V2 doors, switches, elevator, watch
  clock, register, telephone, pipe knock, rain on metal, live electrical, knocks, traffic horns and the companion.
- **Not captioned:** ambience, music, footsteps and thunder.
- Captions give a direction but no distance, as in August by design (`audio_caption_layer.gd:221,252`).
- **Display:** at most three lines, held 2.6 s, outlined but with no background, at a fixed position and the default
  size (`audio_caption_layer.gd:7-9,27-33,66-75`).
- **Tests:** `game/tests/audio_policy_test.gd:45-49,63-65,78-86`, `game/tests/title_screen_test.gd:72-77`,
  `game/tests/pause_services_test.gd:68-72`.

**Caption controls: ABSENT.** There is no subtitle size, background opacity or position setting. Valve's Subtitle
Options requires all three kinds of customisation (G8).

### 2.3 Text size

**ABSENT.**
- `game/project.godot:51-52` sets a 1280×720 viewport with no `window/stretch` mode and no theme. So 2D text is
  fixed in pixels and gets physically smaller on larger screens.
- No setting exists: a search for `ui_scale|font_scale|text_size|content_scale|stretch` finds only a film tool.

| Surface | Size | Source |
|---|---|---|
| Dialogue | 21 / 17 / 15 px | `case_dialogue_panel.gd` |
| Pause sheet | 25 px heading, **11 px** labels | `pause_services.gd:201-272` |
| Title screen | 46 px title, **10–12 px** labels | `title_screen.gd:210-644` |
| Call subtitle | **13 px** | `call_interface.gd:150-154` |
| Bookshelf, dead letters | 15 px | `game/scripts/ui/bookshelf_panel.gd:82`, `game/scripts/ui/dead_letters_panel.gd:81` |
| Newspaper | 15 px body, scaled 0.8–2.0× with the window | `game/scripts/ui/newspaper_typesetter.gd:155,190`, `game/scripts/ui/newspaper_panel.gd:109-120` |
| Slips, evidence cards, carried case | Label3D in the world | `mechanical_teletype.gd:231-240`, `orison_v2_loop_stage.gd:401-415`, `game/scripts/ui/carried_case_view.gd:487-600` |

Valve asks for 38 px text at 1080p, or a setting that reaches it. Nothing here reaches it (G11).

### 2.4 Colour, contrast and the comic look

- **The red string is one colour** (`STRING_RED`, `orison_v2_loop_stage.gd:43,868-874`), so colour carries no
  distinction on the wall. The season bands are labelled with month letters as well as tints (`:31-34`).
- **No mechanic was found that carries meaning by colour alone.** The searches covered wire colours, hot and cold
  taps, and colour-coded state. The AMBER/GREEN/RED constants in `game/scripts/device/service_set_prop.gd:19-21` are
  declared but not used there.
- **The comic look** (COMIC BOOK WORLD and CEL SHADING, `pause_services.gd:205-212`, `game_boot.gd:41-45,224-235`)
  reduces the world to ink-on-manila tones. Lettering and the companion keep their colour
  (`game/shaders/comic_world.compute:1-21`). It is the player's choice and can be switched off.
- **MANUAL:** check that signage, keys and lamp states stay readable in the comic look before declaring Color
  Alternatives.
- **No colourblind mode, contrast mode, screen reader or text-to-speech.** Searches for
  `colou?r.?blind|high.?contrast|tts_|screen_reader` find nothing.

### 2.5 Camera motion and head bob

- **No head bob** in play. The only camera bob is the virus intro walk, reachable from the debug panel
  (`game/scripts/audio/virus_sound_director.gd:197-201`).
- **No screen shake and no motion blur.** Searches for `camera_?shake|screen_?shake|motion_blur` find nothing.
- **Roll** comes from two sources: traffic stagger, 0.085 rad for 0.72 s, and altered gravity
  (`player_controller.gd:44-47,1356-1367,1457-1461`).
  - REDUCE CAMERA ROLL removes both (`:1583-1587`). It also cuts the companion's flight to 15% and the mirror
    crossing to 30% (`companion_screen_frame.gd:190`, `game/scripts/game/prologue_mirror_crossing.gd:56`).
  - It is offered **in game only** (`pause_services.gd:235-240`); the title screen has no such control (G1).
  - **No test asserts it.**
- **Field of view** is fixed at 72° (`player_controller.gd:336`), and there is no setting. Close looks use authored
  angles of 40° to 100° (`:1974`). Resident conversations move the lens by up to 7°
  (`game/scripts/ui/resident_speaker_framing.gd:7`).
- **Forced camera moves** in the prologue:
  - the death-skyline push-in from 64° to 46° (`game/scripts/game/prologue_death_skyline.gd:135-148`);
  - the temporal sky and the stinger, both skippable with `ui_accept`, which is G2 on a pad;
  - the waking (`game/scripts/game/prologue_waking.gd:131`).

  Valve's Camera Comfort lists forced camera movement among the things a player should be able to reduce, so these
  need a reduce option or a skip (G9).

### 2.6 Flashing and photosensitivity

Valve has no photosensitivity label. This section is a duty of care, and it bears on the Camera Comfort and store
copy.

**One switch: `reduce_flashing`, shown as "SUPPRESS LIGHTNING FLASHES", in game only (`pause_services.gd:241-246`).**
- The prologue plays its flashes before a new player can reach the pause sheet, because the title screen does not
  offer the switch (G1).

**Gated by the switch.**
- **Lightning:** up to 12 strokes a minute, each a double pulse. The switch zeroes the bolt, sky, crawler and street
  flash (`game/scripts/building/deterministic_lightning_manager.gd:38-43,156-157,178-179`;
  `game/scripts/building/day_night_director.gd:229-231`).
- **Sky phenomena flagged as flashes** (`game/scripts/building/WeatherManager.gd:375-394`).
- **Street gas-lamp breathing:** about 1–2 Hz (`game/scripts/building/orison_v2_street_lamps.gd:110`).
- **Vehicle light tremor** (`game/scripts/building/orison_v2_street_vehicle_lights.gd:88-91`).
- **Tram arc flashes,** rate-limited (`game/scripts/building/orison_v2_street_trams.gd:442,469,501-528`).
- **The prologue's white veils,** which become slow dark fades (`prologue_death_skyline.gd:150-156`,
  `prologue_waking.gd:153-156`, `game/scripts/game/prologue_director.gd:442`).
- **Tests:** `game/tests/weather_flash_accessibility_test.gd:7-14`, `game/tests/v2_street_lights_test.gd:146-148`,
  `game/tests/v2_street_trams_test.gd:168-175`.

**Not gated, and inside the 3–30 Hz band where photosensitive risk is usually judged (G6).**

| Source | Rate and depth | Where |
|---|---|---|
| Intrusion "stutter" | 5 near-black dips, about 7.7 Hz | `game/scripts/reality/intrusions.gd:322-325` |
| Broken gas mantle | up to about 6.5 Hz at ±40% | `game/scripts/props/orison_v2_gas_fitting.gd:323` |
| Carried-lamp contact chatter | 9 Hz at ±25%, 0.18–0.52 s | `game/scripts/lamp/lamp_optical_state.gd:110-113` |
| Faulty exterior fixture | on-off chatter, 1.6 s in every 19 s | `game/scripts/props/light_fixture_prop.gd:662-667` |
| Neon under infection above 0.55 | letters or name drop out for 0.06–0.34 s | `game/scripts/props/neon_sign_prop.gd:693-728`, `game/scripts/props/harukiya_stage_neon.gd:110-114` |
| Phone screen glitch | about 9.5 Hz | `game/scripts/phoneos/phone_3d.gd:737,774,831-854` |

The Harukiya neon at rest is a ±3% hum at about 1.2 Hz with a 4.2 s ray chase
(`game/scripts/props/harukiya_neon_emblem.gd:226-231`), which is outside the risk band. The dream documents "never
strobes" (`game/scripts/dream/dream_maze_root.gd:997-999`).

### 2.7 Audio sliders after PR 705

- PR 705 routed 14 sound players to their proper buses. It added no slider.
- **Buses:** 18, built in code, with Dialogue and Telephone under Voice (`game/scripts/audio/audio_policy.gd:15-34,146-155`).
- **Sliders:** six, each saved to `user://orison_settings.cfg` and shown on both the title screen and the pause sheet
  (`game_boot.gd:47-52,244-273`; `pause_services.gd:6-13,381-397`; `title_screen.gd:357-375,837-842`).

| Key | Default | Label |
|---|---|---|
| `master_volume` | 0.82 | MASTER |
| `gameplay_volume` | 1.0 | GAMEPLAY / CLUES |
| `voice_volume` | 1.0 | VOICE / TELEPHONE |
| `world_volume` | 1.0 | WORLD / WEATHER |
| `music_volume` | 1.0 | MUSIC |
| `ui_volume` | 1.0 | INTERFACE |

- **Tests:** `game/tests/audio_policy_test.gd:20-23`, `title_screen_test.gd:79-89,137-181`,
  `pause_services_test.gd:93-101,143`.
- **Missing:** a separate dialogue slider (Dialogue and Telephone share VOICE) and a mono downmix (G10).
- **Verdict:** this meets Custom Volume Controls.

### 2.8 Difficulty and assists

- **No difficulty setting.** A search for `difficulty|easy_mode` finds nothing.
- **Assists that exist:**
  - **Temporal-loop companion hints:** authored, the first after 4 loop-minutes and then every 12
    (`game/scripts/game/temporal_loop.gd:60-61,1615-1650`).
  - **Dream guide bells,** where a case allows directional help (`game/scripts/dream/critters/guide_bell_director.gd:46-50`).
  - **ALWAYS WARN BEFORE SLEEP,** on both surfaces (`game/scripts/dream/sleep_pressure_director.gd:115-116,219-221`;
    `title_screen.gd:421`; `pause_services.gd:230-234`).
    - Its label is tested (`title_screen_test.gd:66-71`), but no test covers the onset choice.
    - Where a profile allows only the sudden onset, the setting does not arm the onset at all. That needs a decision
      (**Q5**).
- **Built but not offered:** maintenance steps take `hold_assist` and `precision_scale` multipliers of 1–4×
  (`game/scripts/game/maintenance_activity_run.gd:39-41,68`). No caller passes them and no setting exposes them (G12).
- **Can't be softened:** the hidden sanity pressure (`game/scripts/reality/sanity_director.gd:5-10`).
- **Skips:** only two prologue scenes can be skipped.

### 2.9 Saving, pause and time pressure

- **Saving.**
  - One file, `user://reality_maintenance_save.json` (`game/scripts/game/reality_game_state.gd:14`).
  - Autosave through `commit()` and `commit_background()` (`:75,282`) from about 40 scripts.
  - No manual save, no slots. The player reloads at the bedside, and position is not saved
    (`game/tests/harukiya_continue_witness.gd:203`) (G13).
- **Pause.**
  - Escape or Start pauses the tree (`pause_services.gd:99`).
  - It refuses during a call, while seated, or under another pause (`:75-78`). Tests:
    `pause_services_test.gd:109-119`.
  - About 20 panels and the dream embrace set the call lock (`game/scripts/dream/dream_embrace.gd:53`), so pause is
    not available everywhere.
  - Whether it opens during prologue cutscenes is **MANUAL**.
- **Time pressure.**
  - Calls give a 16 s reply window, and when it runs out silence is taken as the answer
    (`call_interface.gd:28,496-497,565-569`). Silence is an authored answer, so this is a design feature (**Q1**).
  - The dream's pursuer, floor and hazards can end a dream. No one dies, but it is real-time
    (`game/scripts/dream/dream_parkour.gd:26`, `game/scripts/dream/dream_director.gd:18`) (**Q2**).
  - No QTE was found (`qte|quick.time|countdown`).

## 3. Gaps ranked by cost

The costs are estimates for one developer, including the test each change needs. **Label** names the Steam label
the gap unlocks, if any.

| Rank | Gap | Cost | Unlocks |
|---|---|---|---|
| 1 | **G1** Put REDUCE CAMERA ROLL, the flash switch and mouse sensitivity on the title screen; test the roll setting | hours | Camera Comfort, with G9 |
| 2 | **G2** Give `ui_accept` the pad's A in `ENGINE_UI_EXTRAS`, checking it against `interact` in the input context; pad-test the title screen and the two skips | hours | (controller claim) |
| 3 | **G5** Mouse invert Y | hours | none |
| 4 | **G4** A run-toggle option | hours | none |
| 5 | **G10** Mono downmix on Master; split Dialogue from Telephone | about a day | none |
| 6 | **G3** Name Vantry consistently in captions; show his spoken words as a subtitle line (depends on **Q4**) | about a day | Subtitle Options, with G8 |
| 7 | **G6** Route the six ungated flickers through `reduce_flashing`, and rename it REDUCE FLASHING (depends on **Q6**) | 1–2 days | none (duty of care) |
| 8 | **G12** Expose the existing `hold_assist` and `precision_scale` as an assist setting | 1–2 days | Adjustable Difficulty, in part |
| 9 | **G9** A reduce option or a skip for the prologue's forced camera moves | 1–2 days | Camera Comfort |
| 10 | **G7** Keyboard look actions, plus a keyboard path for the radio knobs | 2–3 days | Keyboard Only Option |
| 11 | **G8** Caption and subtitle size, background and opacity; raise the call subtitle from 13 px | 3–5 days | Subtitle Options, Captions (with ambience and music captions) |
| 12 | **G11** A stretch mode and a UI scale setting reaching 38 px at 1080p, then every panel re-laid out at the largest size | 1–2 weeks | Adjustable Text Size |
| 13 | **G13** Manual save, slots kept separate from autosave, and saving the player's position (depends on **Q5** and **Q7**) | 2+ weeks, touches the save authority | Save Anytime |
| 14 | — Narrated menus or screen reader | weeks; Godot 4.7's accessibility server needs evaluating first | Narrated Game Menus |

**MANUAL checks, which cost little and are needed before ticking anything:**
- A headphone listen for Stereo Sound.
- The maintenance steps for any reaction window.
- The comic look over signage and keys.
- A real pad through the title screen, the prologue and the evidence wall.
- Whether pause opens during prologue cutscenes.
- Whether F8 and F9 are inert in a release export.

**Suggested order:** G1, G2, G5 and G4 together in one short PR, then the MANUAL pass. With that done, Camera
Comfort is one gap away (G9), and a controller claim becomes honest.

## 4. Questions for Lily

**Q1:** Calls give 16 s to answer, after which silence is the answer, and pause cannot open mid-call.
- **(a, recommended)** Keep silence as an answer, but add a setting that stops the timer.
- **(b)** Keep it as it is.
- **(c)** Allow pause mid-call.

**Q2:** The dream's pursuer is real-time. Add a dream assist: a slower pursuer, a longer floor grace and earlier
hazard tells?
- **(a, recommended)** Yes, as one switch.
- **(b)** No; the gradual-onset warning is enough.

**Q3:** Captions for Adela's songs and the title song.
- **(a, recommended)** Captions that name the song and singer.
- **(b)** Full lyric captions.
- **(c)** Music stays uncaptioned.

**Q4:** Vantry's spoken words are an opt-in caption today.
- **(a, recommended)** Show them as subtitles the way residents' lines are shown, always on.
- **(b)** Keep them as captions, but turn captions on by default.

**Q5:** Where a dream profile allows only a sudden onset, ALWAYS WARN BEFORE SLEEP currently stops that dream
arming at all. What should the warning do in that case?
- **(a, recommended)** Force the gradual form anyway.
- **(b)** Keep skipping the dream.

**Q6:** Some of the ungated flickers are horror beats: the intrusion stutter and the neon dropouts.
- **(a, recommended)** Under REDUCE FLASHING they become slow dips, as the prologue's veils already do.
- **(b)** Leave them as they are and warn on the store page.

**Q7:** Saving is autosave only, with a bedside reload.
- **(a, recommended)** Add a manual save at the bed and at the 4B desk as a diegetic act, keeping the bedside reload.
- **(b)** Full save anywhere.
- **(c)** Leave it; do not declare Save Anytime.

## 5. Sources

- Valve, *Accessibility Features*, <https://partner.steamgames.com/doc/accessibility_features>, read 2026-12-01. It
  supplies the label list and each requirement summarised in §1 and §2, notes that no verification process is
  stated, and has no controller, remapping or photosensitivity label.
- Production source and tests at **abc0e6f1a**, as cited inline.
- The superseded V1 audit: `design/STEAM_ACCESSIBILITY_DECLARATION_AUDIT_2026-08-26.md`. Its §9 evidence template
  still applies to every future claim.

## What this document does not do

It implements nothing, ticks no box and drafts no store page. Where only a human can confirm a claim, it says
**MANUAL** and stops there.
