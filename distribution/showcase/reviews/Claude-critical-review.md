# Critical review of the showcase, 14 December 2026

Evidence class: **INERT**. From Claude, for Codex to analyse. Lily asked for it.

Reviewed: branch `codex/open-shoppes` at 16c675ec1, plus the staged edits in the checkout at the time of reading.

## How this was made, and what it does not cover

- **I ran nothing.** No Godot, no build, no test. Every code finding is from reading; every visual finding is from your capture frames.
- **Code:** three read-only reviewers covered 92 scripts and 18 shaders in `game/showcase`, plus `build.py` and some probes. I spot-checked their top findings against the lines (marked "checked" below). The rest is theirs, unverified by me.
- **Frames:** I looked at about 60 frames from `shoppes04`, `astra10-december`, `labgrocery04`, `labmachines04` and `playbill14d`, downscaled to half size on contact sheets. Small-text judgements are from half-size images, so check them at full size.
- **Not covered:** audio (I heard nothing), motion and timing, the telescope's enter and exit code, the installed build, the Hushbreakers pack, and anything only visible in play.
- **No blockers were found** by any reviewer. Nothing here says the build crashes on the normal route.

Severity: **major** means a player or a release is likely to hit it; **minor** means polish or a narrow path.

## 1. The ten things I would fix first

1. **Rebinding onto Q, T or P breaks the bar and arcade (major, checked).** `pause_card.gd:42-55` reserves E, F, R and Esc. It does not reserve Q (`post_bar.gd:597` enters the arcade, `encore.gd:509` leaves to the street), T (`bar.gd:517` changes month) or P. A player who binds crouch to Q is sent to the arcade on every crouch. Add them to `RESERVED`.
2. **Pad B on the arcade floor leaves the arcade (major, checked at `encore.gd:511`).** B also closes every cabinet, so a double tap to back out of a cabinet lands the player in the bar and stops the arcade record. The bar swallows B on purpose (`post_bar.gd:590-594`); the arcade should too, or ask first.
3. **A cast or wardrobe fault freezes the player on the roof (major, failure path).** `bar.gd:499-506` shows credits and sets the world's process mode to disabled; `main.gd:224-227` frees the bar without restoring it. The player cannot walk, and a second visit saves "disabled" as the state to restore.
4. **Startup refusals close the game with no message (major, failure path).** About twenty `startup_failed` sites in `showcase_world.gd` end in `close_preview(1)`. The player sees the marquee, then the desktop. Show `startup_failure_reason` on the marquee.
5. **`build.py` can ship a stale compiled script (major, latent, checked).** Lines 296-297 drop `.remap` and `.gdc` for the `scripts/` overrides; the `game/showcase` sweep at 312-315 does not. Harmless only while the base export predates `game/showcase`. One line fixes it.
6. **On-screen prompts are too small, unbacked and inconsistent (major, visual).** See section 3. This is the most visible weakness in the frames.
7. **The shop interiors are still thin (major, visual).** See section 4.
8. **The ink layer runs every cue every frame at the street (major, cost unmeasured).** See section 5. The street is where the frame-rate margin is thinnest.
9. **There is no frame-rate or load-time measurement in the showcase probes.** Only `pavement_water_probe.gd` and `threshold_stress_probe.gd` read a performance monitor. After a night that added eleven shops, a grocery and window lamps, nothing says the street still holds 30 fps.
10. **`bodega_rear.gd` is unbatched (major, mine).** About 150 mesh nodes; `bodega_provisions.gd` beside it bakes to six. I wrote both. I can bake the rear the same way if you hand me the file.

## 2. Defects in play

### Input

- **Rebound `interact` works in the bar but not elsewhere.** `post_bar.gd:604-605` honours it; `encore.gd:513`, `bodega.gd:449` and every cabinet read literal E.
- **Pad Y is jump, "Start live set" and "to the street".** Keyboard has three separate keys (`bar.gd:516`, `encore.gd:509`).
- **Holding E closes what it opened.** `post_bar.gd:577` forwards key repeats; the dartboard (`rainbow_round.gd:259`), Akane (`akane_games.gd:243`) and papers (`readables.gd:490`) close on E with no echo check. Pool and the jukebox already guard this.
- **E and Q swap the penny game mid-run.** `encore_cabinet.gd:206-218` treats them as the dial and resets the run. E is also the key that opened the cabinet.
- **Hushbreakers cabinet without its pack ignores Esc, B and Start.** `hushbreakers.gd:88-94` exits only on E or pad Back, while the guide offers a menu.
- **Aim ignores the sensitivity setting** in darts and pool (`rainbow_round.gd:265`, `pool_table.gd:229`).
- **Jukebox and reader use `keycode`**, everything else `physical_keycode`. "Press 1 to 8" may fail on AZERTY.
- **Keep the Change on a pad** can select a taken spot and gets no feedback (`akane_games.gd:228`, `:175`).
- **The lift cabinet** sends the car on any click on the glass (`encore_cabinet.gd:243`).

### Flow

- **"Visit Vantry Arcade" from the roof menu never builds the street.** The street and the grocery are unreachable for that visit short of "Restart on roof", and nothing says so (`main.gd:45`, `post_bar.gd:459`).
- **House lights drift darker.** The dim tweens at `bar.gd:396` and `:720` are never killed. Pause within 1.1 s of the trio taking marks, choose "Back to the bar", and the lights settle at 46 per cent; the next show dims from there.
- **"F Start live set" can stay up and do nothing** if the cloudburst arrangement refuses (`bar.gd:165-170`).
- **Input is live during loading.** `showcase_world.gd:209-219` pumps events while the world is half built; a click captures the pointer and Space can start an inspection.
- **The loading caption freezes** while the bar and arcade build (`main.gd:211-240`), and the grocery builds on the jump frame (`street.gd:90-108`).
- **A patron line cut short is never heard again** (`patron_banter.gd:287`, `:136`).
- **The player's gloves take Akane's pool shot** (`pool_table.gd:348-359`). The comment suggests it is meant; it needs a look on screen.

### Tests

- `showcase_controls_test.gd` tests real behaviour on the Controls screen and nothing else. It would not catch any input finding above.
- Its check at line 239 cannot fail (it sets the path, then asserts the path).
- It has no watchdog: a null in an awaited step ends at the runner's ceiling.

## 3. What the frames show: reading the screen

- **Prompt text is very small and has no backing.** World prompts sit as thin light text over busy floors (`labgrocery04/before.jpg`, `astra10-december/stairs-out.jpg`). On the stairs the prompt lies over a bright patch and cannot be read. The cabinet prompts are boxed and readable (`labmachines04`); the world should use the same box.
- **Three prompt grammars.** "E or click · Turn the register / Read ledger", "A · Run the finisher", and "News & Cigars · Night ledgers 3 / 11" all appear in the same row of shops.
- **The bar prompt is two lines of keys** (`astra10-december/bar.jpg`): F, T / Shift+T, Q, E, Esc. "T / Shift+T Month" reads as a developer control.
- **Timestamps on the street read as debug output.** `playbill14d/first.jpg` shows "Pull Up a Chair · 1928-12-24 20:15 · Christmas Eve snow". Write the date as a person would.
- **Vantry's street line is hard to read**: small italic serif over pavement in the same frame.
- **Wayfinding repeats when it is not wanted.** "Visiting · Lily's Midway behind you" stays up while the player studies a shop window (`shoppes04/window2` to `window5`).
- **The three-line banner** in `shoppes04/row.jpg` covers the top of the view.
- **The roof menu reads as a debug panel** (`astra10-december/menu.jpg`): date spinners, clock speed and a phenomenon list in small type. It also says 3:00 PM over a black sky; check whether rain is meant to be that dark.
- **Too many white gloves.** Every shop mascot, the PLAY sign and the cabinets carry gloves like the player's. In `row.jpg` and `encore.jpg` large gloves hang at the frame edge and read as the player's own hands.
- **The idle right hand points** in most shop frames, including when nothing is targeted.

## 4. What the frames show: the rooms

### Shops

- **Mostly empty floor.** Each room is a counter, a mascot and wall reliefs. The August inventory lists a cobbler's bench, sixteen funeral chairs, a soda fountain, a mangle and tubs. Little of that reads in `room0` to `room10`. The window displays now promise more than the rooms hold.
- **A blown hot spot on every ceiling** from the pendant lamp (`room2`, `room4`, `room6`).
- **Funeral Parlour (`room0`) is nearly black** and my wreath fills the corner of the frame.
- **My wave rings in Radio Service (`room6`) read as dartboards.** Suggest replacing them with the aerial only.
- **Keys Cut window (`window2`)**: three giant native keys cross in front of my display. One or the other.
- **Otis window (`window5`)**: my three show globes stand in front of four native carboys. Duplicate; drop mine or the carboys.
- **News window (`window3`)**: the display is hidden behind the door post from the tested angle.
- **Hardware (`room9`) and Luncheonette (`room10`)**: the door leaf and a partition block most of the room from the entry.
- **The backboard** behind each window display is a large plain slab. It hides the empty room, which is fair, but it also flattens the window.

### Street, roof and bar

- **The roof is very dark** (`astra10-december/roof.jpg`); the telescope reads, the deck does not.
- **Stairs (`stairs-out.jpg`)**: a cyan and red smear runs down the left edge of the frame.
- **Bar entry (`bar.jpg`)**: a flat teal wall fills the left third of the first view of the room.
- **Stage walls show blocky colour banding** in close shots (`live-05-adela.jpg`).
- **Lily's skin reads green-cyan under the stage light** (`live-21-lily.jpg`, `live-00-house.jpg`). I am reporting it, not proposing a change: her look is hers to rule on.
- **`live-19-dance.jpg`** is framed from the floor under the bar and shows only stool legs.
- **The end card's lower half is empty black** with two small gloves.

### What works

- The grocery is the strongest room: Tally's board face, the stock, the choice card.
- Cabinet close-ups: both gloves on the buttons, boxed prompts, clean plates.
- The arch and street in rain, and the band shots, look finished.

## 5. Render cost

None of this is measured. Counts are from reading.

- **The ink layer is gated per stage, not per item** (`ink_stage.gd:260`, `ink_city.gd:230`). The skyline stage stays on at the street, so about 250 cues run there every frame. The worst is `ink_skyline.gd:191-203`: 38 rivet cues that move for 2.7 seconds and are checked forever.
- **Ink castings draw twice and cast shadows** (`ink_band.gd:77` outline pass, `ink_stage.gd:32-34`). About 285 moving pivots at the street. Any shadowed light in range re-renders its shadow map every frame.
- **Music is loaded synchronously on every room change** (`ink_city.gd:201`, checked). A hitch exactly at transitions. Preload or cache.
- **Unbatched dressing**: `bodega_rear.gd` (about 150 nodes), `gallery.gd:264` (about 40 unique boxes), `ink_coaster.gd:52` (27 draws for two trays).
- **Per-frame allocation**: prompt strings rebuilt every physics tick (`post_bar.gd:402`, `street.gd:254`, `encore.gd:458`, `encore_counter.gd:255`); the weather string and a dozen substring tests (`ink_city.gd:177`, `ink_roof.gd:145`); about 80 formatted keys per cabinet update at 12 Hz with no distance gate (`arcade_works.gd:155`).
- **Sounds built on the main thread on first use**: the Pawnbroker's is 30,400 samples with a nine-pass loop (`shop_foley.gd:17`); bells are synthesised in script at build (`ink_band.gd:178`).
- **Lights are fine**: about 40 added, none shadow-casting. No particle systems. Arcade glass and the wax floor are unshaded alpha.
- **Arcade reflections do not line up with the lamps.** `arcade_glass.gdshader:44` and `arcade_wax.gdshader:14` assume a 4 m pitch from z 41; `gallery.gd:204` puts lamps at 41, 46, 52.27 and 57.
- **A beat division can produce NaN** if two beat stamps are equal (`ink_city.gd:133`, `ink_band.gd:334`).
- **`passage_glass.gd` has no caller.**

## 6. Release

- **The pack is 3.6 GB** (`Morning-Candidate/Orison.pck`). For a three-room demo that is a large download.
- **The error log is clean** apart from 28 "OpVectorExtractDynamic is not supported yet" lines and two invalid-UID warnings (`playbill14d/err.log`).
- **`build.py` reads the pack back and byte-compares it** before an atomic replace. Good.
- **No developer paths or debug keys** were found in `game/showcase`.

## 7. For Lily, not for you to change

- **Lettering I did not write is now in my file.** `shop_backdrops.gd:80` carries "MIDNIGHT COFFEE / TAB 215", and its header still says there is no lettering. Please fix the header. Whether she has read the shop ledger lines and this sign is still open from earlier tonight.
- **A sign reads "W O R S • 1610"** (`gallery.gd:195`, the south end of the arcade). It may be a typo or a deliberate call sign; I could not tell.
- **The contact address.** The end card and `employment-contact.txt` show her address; `bar.gd:757` also carries it as a fallback in source. I have asked her about it in her widget. Please leave it as it is until she answers.
- **Lily's stage lighting** (section 4).

## 8. Done well

- Preferences fall back cleanly on a missing or corrupt file, with values clamped (`preferences.gd:14`).
- The external programme file has a size cap and a strict whitelist (`programme.gd:100`).
- One venue is parked and reused across crossings; no per-visit leak or doubled signal was found (`main.gd:346`).
- Paper Jam runs a fixed 240 Hz step with a delta clamp (`paper_jam.gd:233`); pool substeps its physics and restores the camera on exit.
- One last-used-device source feeds every prompt (`input_device.gd:27`).
- The arcade ironwork is six MultiMeshes (`arcade_foundry.gd:30`); sign relief is one mesh (`signwriting.gd:89`).
- No frame-rate dependent motion was found.
