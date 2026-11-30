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

## 2. The demo's end, as the code stands

**prologue_complete** is the natural and only clean cut: it is where the Bible ends the opening, it is a saved
phase, and every later system already waits on it. A demo build therefore needs one gate at that phase and nothing
inside the prologue changed.

What has to be closed or hidden after it, if the demo stops there:

| Surface | Today, after **prologue_complete** | Demo need |
|---|---|---|
| The year (S01, leads, key book, fares, evidence wall) | opens | closed |
| CONTINUE on the title | resumes a post-prologue save into the year | must not resume past the end |
| Building, Harukiya, city, shops | the whole V2 world stays live | closed with the year (the prologue itself only needs 4B and its views) |
| Developer tools (F6/F7 notes, F8 inspection, overlays) | off unless the launcher sets `ORISON_DEV_NOTES` or `ORISON_DEVELOPER_OVERLAYS` | nothing; already off in a release export |
| Network weather, microphone | opt-in, off by default | nothing |

Mechanism (proposal, not built): a second export preset, **Windows Demo**, with `custom_features="demo"`. At
**prologue_complete**, when `OS.has_feature("demo")`, the prologue director hands to a demo end card instead of the
year, and the title offers BEGIN THE NIGHT again rather than CONTINUE. No prologue content, dialogue or pacing
changes; the full build is untouched. The world still loads whole, because the prologue runs inside the live V2
building, so the demo's size and load time are the full game's (section 4).

## 3. Decisions for Lily (filed as rulings)

1. **Where the demo ends.** (a) At **prologue_complete**: the title and the stinger play, then a short end card and
   back to the title (recommended: it is the Bible's own end of the opening and needs no new content beyond the
   card). (b) After S01 and the first lead's slip, ending at the first fare, which shows the game's real loop but
   needs the year's gating and the leads accepted for players first. (c) No end: the full build, as the teaser.
2. **The end card's words.** Authored text, hers to approve (RUL-015: no generated text in the game). Recommended:
   a plain card with the title and "End of the prologue", no store call to action until a page exists.
3. **What the end card leads to.** Back to the title with a fresh BEGIN (recommended), or quit to the desktop.

Nothing in section 2's mechanism is built until these are answered; each changes what the player meets.

## 4. Measurements on a release export

Section 5 of the PR report records the measured export of origin/main **66ee4fdaf**: artifact sizes, cold startup
to the title, title to control, and frame time at the prologue's stations, against the plan's gate-1 targets of
30 s startup and 33.3 ms frames.

## 5. Known gaps before a public demo

- The prologue is not yet accepted for players (direction proposal, phase table).
- The provenance audit and AI disclosure (release plan session A) must land before any public page.
- No licence for the original work exists; the packager requires an owner-supplied `LICENSE.txt`.
- The exported file names and the user-data folder keep the earlier name `PleaseRemainOnTheLine`, on purpose, so
  saves survive. The window title already reads Please Stay on the Line.
