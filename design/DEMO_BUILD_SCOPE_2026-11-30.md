# Prologue demo: scope and readiness, 2026-11-30

Evidence class: **INERT** (scope and readiness report for release gate 0-B, work order **w981445d64117**).

Read with **RELEASE_PLAN_2026-11-30** (sections 2, 3 and 5), Bible §VIII.5.p (the V2 opening) and its 2026-10-30
prologue release direction, **ORISON_DIRECTION_PROPOSAL_2026-11-21** and **PHASE_AB_GAPS_2026-11-30**. The Bible
outranks this document. Nothing here is uploaded, published or ruled; the choices in section 3 are Lily's.

## 1. What the prologue is

The Bible rules the opening (§VIII.5.p): flat 4B on 10 November 1928; the curtain, the hot and cold valves and the
medicine cabinet handled by hand; the drawn protagonist revealed in the mirror; the reflection-only companion
crossing into the room; Vantry's typing arm. The last line is **I am connecting you to the present, please stay on
the line...**, after which the sky runs to the player's sampled local date inside the modelled year, the title is
shown, and a 17-second cutaway to the empty historical bedroom (the Tardi stinger) ends the sequence. The prologue
release direction of 2026-10-30 makes this polished prologue the teaser.

In code the prologue is `prologue_director.gd` over `prologue_state.gd`, 19 phases from **dream** to
**prologue_complete**. Everything after that phase is the year: `temporal_loop.gd` refuses its offers and copies
until the prologue phase reads **prologue_complete** (`temporal_loop.gd` 1328, 1830), and
`first_shift_director.gd` hands over at the same phase (runtime root `_on_prologue_phase_changed`).

## 2. The demo's end, as ruled

Lily ruled on 2026-11-30 (**demo_end_point_20261130**, **demo_end_card_20261130**, **demo_after_end_20261130**):
the demo runs past **prologue_complete** through S01 and the first lead's slip, and ends at the first fare. The end
card says the title and "End of the prologue" and nothing else until a store page exists. After the card the title
offers a fresh BEGIN THE NIGHT, and CONTINUE never resumes past the end. Her end point is the one that needs the
year's opening accepted for players first (section 5).

Built (this branch), all behind the export feature **demo**, so the full build takes none of these paths:

| Surface | Full build | Demo build |
|---|---|---|
| S01 and the first lead's slip | as today | as today |
| The first JUMP (the first fare) | travels to the lead | refused before any money, calendar or player time moves; the save is marked ended; the end card shows |
| End card | none | `demo_end_card.gd`: the title and "End of the prologue", held 8 s (a click or key after 2 s returns sooner), then the title |
| Title after the end | CONTINUE | BEGIN THE NIGHT only; it starts a new campaign and keeps the ended save as the usual archive |
| CONTINUE of an ended save | n/a | refused by `RealityState.can_continue()` and by `GameBoot.begin_game` |
| Developer tools, network weather, microphone | off unless the launcher or player turns them on | the same |

The export preset **Windows Demo** (`custom_features="demo"`, output `build/windows_demo`) is the only thing that
turns it on; `tools/export_friends_build.ps1 -Preset "Windows Demo"` exports it. The world still loads whole,
because the prologue runs inside the live V2 building, so the demo's size and load time are the full game's
(section 4). `game/tests/DemoEndTest.tscn` proves the three rulings against the real loop, clock, economy, save,
card and title.

## 3. Rulings

Answered as above. Nothing else in the demo's scope is open.

## 4. Measurements on a release export

The patched release template, warmed checkout and `tools/export_friends_build.ps1` at origin/main **66ee4fdaf**
(EXPORT PASS; the gate code above changes no load or frame path). Exported files: `PleaseRemainOnTheLine.exe`
74.0 MB, `PleaseRemainOnTheLine.pck` 3,925.8 MB. Measured on the exported EXE and PCK from an empty project folder
with an isolated user folder, 2560x1440 borderless, vsync off, RTX 4080, on the hidden desktop. The script drives
the real title's BEGIN THE NIGHT and waits for the launch test's bedroom-control condition; frames are 60 warm +
150 sampled at the prologue's bed and bath anchors, four headings each. Cold is a fresh user folder (no shader
cache); warm reuses the cold run's shader cache with its save set aside.

| Measure | Target | Cold shader cache | Warm shader cache |
|---|---|---|---|
| Process start to the title drawn | 30 s | 3.0 s | 2.8 s |
| BEGIN THE NIGHT to the world ready | | 174.9 s | 109.3 s |
| BEGIN THE NIGHT to bedroom control | | 203.2 s | 134.4 s |
| Bed anchor, median / p95 frame (worst heading) | 33.3 ms | 14.0 / 16.5 ms | 14.9 / 17.4 ms |
| Bath anchor, median / p95 frame (worst heading) | 33.3 ms | 15.8 / 18.9 ms | 16.2 / 18.5 ms |
| Errors logged | 0 | 0 | 0 |

Startup to the title and the prologue's frames meet the targets. The load from BEGIN THE NIGHT to control does not:
about 66 s of it is first-launch shader compilation and about 109 s is world composition that a warm cache does not
remove. It is the demo's largest gap and is ordered separately ("Demo load time").

Packaging was not completed: `tools/package_friends_build.ps1` refuses at its audio-emitter audit
(`audit_audio_emitters.py --check`: 44, the same on current main), so no ZIP size is recorded.

## 5. Known gaps before a public demo

- The prologue, S01 and the first lead are not yet accepted for players (direction proposal, phase table); her
  end point needs them accepted first.
- The provenance audit and AI disclosure (release plan session A) must land before any public page.
- `LICENSE` landed on main with PR 693 after the measured commit; packaging would use it.
- The packager's audio-emitter audit fails on main (44), so no friends or demo ZIP can be made until it is cleared.
- BEGIN THE NIGHT to control takes 134-203 s (section 4).
- The exported file names and the user-data folder keep the earlier name `PleaseRemainOnTheLine`, on purpose, so
  saves survive. The window title already reads Please Stay on the Line.
