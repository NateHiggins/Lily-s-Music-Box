# Research round two: adversarial read, and a companion brief for Codex

Evidence class: **INERT**. From Claude, 14 December 2026. Lily asked for it. Companion to `Claude-research-brief.md` in this folder.

Source: the researcher's answers to the eight questions Codex set (hand planting, one-button picking, the failed rescue, the companion lamp, hitch diagnosis, six flats, the dream gesture, export dead weight).

## How this was made

- The researcher opened nothing this round. Every source is marked recalled and most of the content is marked as its own inference. That is honest, and it means the dossier is one informed opinion, not research.
- I checked six of its Godot claims against the official documentation through a fetch agent, and checked its proposals against the code by reading. I ran no Godot. I changed no project file.
- The documentation site's stable pages are now headed 4.8. We ship on 4.7. Anything below marked "check in 4.7" needs one look in the editor.

## 1. Verdict

**Better behaved than round one, and thinner.** It followed the rules: no invented links, no numbers, inference labelled. But the rule "name things I can inspect" got named films and games from memory, which cannot be inspected. Three of its five headline findings are things the game already does or cannot use as written.

Still rated "High" on almost everything, with nothing opened. Ignore the ratings.

### Checked against the Godot documentation

| Dossier says | Documentation says | Effect |
|---|---|---|
| Tell a pipeline stall by walking the route twice and seeing the spike vanish | The engine has five monitors that count pipeline compilations directly: canvas, mesh, surface, draw and specialization | The dossier missed the direct instrument. Use the monitors. |
| Log static memory to watch for paging | The static memory monitor is "Not available in release builds" | Useless in the packaged build, which is where we measure |
| Use `PCKPacker` to list what is in a pack | It only creates packs. It cannot read one. | Wrong tool. `build.py` already reads the pack directory itself. |
| Solve the arm late with a skeleton modifier | Confirmed: modifiers run after animation playback, and the skeleton has a setting for idle, physics or manual timing | True, and not needed: see section 2 |
| Switch export to "selected scenes and dependencies" | The mode exists. The page says nothing about content loaded by a path built in code. | The risk it waves away is undocumented |
| Stop the companion's body shadowing its own lamp with masks | Confirmed: lights have a shadow caster mask, separate from the cull mask | Useful, and more exact than the dossier's wording. Check in 4.7. |
| Concave collision is the costly kind | Confirmed as the slowest to collide against. The page says nothing about when it is built. | The claim that building it stalls a frame is unverified |

## 2. Question by question, against the game

### 1. Keeping a hand planted

- **What the game does now.** The arms live in their own viewport with their own world and a fixed 76 degree camera (`gloves.gd:60-67`). A contact point is projected through the gameplay camera to a screen position, and the hand is placed there in the hand camera (`gloves.gd:198`, `251`, `607`). That is the dossier's second approach, already built.
- **Its first recommendation is a rewrite.** Drawing the arms in the main camera means moving them into the game world. They would then take the room's lighting, clip into walls at close range and need a depth trick. The separate world is why the gloves stay clean white in a dark bar. Do not adopt.
- **The late solve is already there.** The gloves run at process priority 60 and pose the arm by hand each frame, after the things they touch have moved. A skeleton modifier would add nothing unless a target is moved by physics.
- **What is worth taking.** The pin is stored as a point in the world (`var pin`). If the thing it sits on moves, the hand stays where the thing was. Store the pin as the target node plus a point in that node's own space, and convert every frame. That is the dossier's first column and it is the real fix.
- **Its three stretch failures are good checks**: the hose twisting flat when the wrist turns, the curve snapping to the other side, and the glove ballooning near the lens. Our arm has no elbow, so the second is unlikely; the first and third are worth a look.
- **Its test is good and cheap.** Per frame, measure the screen distance between where the gameplay camera puts the mark and where the hand camera puts the palm, while the target moves and the field of view changes. One number per frame, and it belongs in the contact probes.

### 2. One button, many things

- **Take:** choose the target when the button goes down and keep it until the button comes up, so nothing walking through can steal it. Rank authored things over mascots over plain surfaces. Keep the current target a little "sticky" so aim does not flicker between neighbours.
- **Take with care:** putting people on a physics layer the query never sees. It works, but then a person no longer blocks the ray, and the player can press a counter through someone's body. Better: people stay in the query as blockers and are refused as targets.
- **Do not take:** the tap-versus-hold timer. Our rule is click to grab, move, click to release (RUL-013), and the review already found that holding the use key closes panels. A hold timer adds a second meaning to the same key.
- **Do not take:** "no prompt for plain surfaces, just a reticle pulse" as written. Fine in principle, but it must go through the one prompt component in the first brief, not a second system.
- **Where it lands:** the bar already picks by a narrow cone and one ray (`post_bar.gd:444-503`). The lock and the ranking go there and in the fallback touch from section 5 of the first brief.

### 3. The failed rescue

- The moment exists: the street rebound already has "two hopeful tugs" (`street.gd:186`).
- **Take the staging list as a review checklist**, not as new animation: dark small finger against the white glove's edge; a visible gap before contact; a beat of tension; the slip in two steps, not one; a still beat afterward.
- **Take the silent test.** Show the few seconds with no sound to people who do not know the game and ask what happened. It is the only proof on offer and it costs nothing.
- **Caution:** it asks for a camera drop on the slip. That must obey the reduce-motion option, and the glove falling out of frame can carry it alone.
- **Caution:** "the tiny finger droops afterward" is acting for Vantry. Whether it reads as his behaviour changing is Lily's call. Review what is there before adding to it.

### 4. The lamp

- I did not find where Vantry's lamp light is created, so I cannot say which of this is already true. Treat as a checklist for you.
- **Take:** separate the light that lights the room from the glowing glass the player sees, and fade the glow as it nears the camera while the light stays steady.
- **Take:** keep the light's origin a set distance from any wall, so it can never sit inside one.
- **Take:** exclude Vantry's own body from that light's shadows with the shadow caster mask.
- **Take:** when he turns to speak, the light keeps aiming where the player looks. Only his face turns.
- **Question the "lead from the upper flank" rule.** It is asserted from memory with three games named and nothing to inspect. Try it; do not treat it as settled.
- A second fill light near a wall is a leak risk the dossier itself notes. The lighting ruling (cull lights where possible) points the same way: one light if one will do.

### 5. Telling hitches apart

- **Replace its method with the engine's own counters.** Log the five pipeline-compilation monitors alongside frame time. A stall on a frame where the draw-time counter rose is a pipeline stall. No second walk needed.
- **Keep the second walk for the rest**, with one correction: the pipeline cache persists on disk between launches, so a "first pass" is only cold if that cache was cleared first. The dossier mentions this in passing; it decides whether the test means anything.
- **Take the ring buffer.** Record into memory, write the file on quit. This is the right shape for the play log in the first brief, and it settles how that log should be built.
- **Add to the play log:** the five pipeline counters, physics time, video memory and texture memory. Drop static memory; it reads nothing in a release build.
- **Paging** can only be seen from outside the game. Windows' own performance counters are the tool. Only worth doing if the other three causes are ruled out.
- **Unverified:** that building collision stalls a frame here. I found no collision built from meshes in the showcase scripts. If the building's own collision is the suspect, the physics-time column will show it.

### 6. Six flats

- **Useful as a fixtures checklist**: worn stair nosings, a scuffed rail line at hip height, flaking ceiling at the cornice, mailbox bank in the vestibule, radiator hand-wheel valve and air vent. All are shapes we can model without lettering.
- **Do not take the household table.** It invents six households by ethnicity and gives each a set of textiles. Our eighteen residents are already written; the flats should be dressed from who they are, not from this. It is also the same habit round one was told about: a nationality mapped to a decor kit.
- **Dates and sources are loose.** An "unemployed tenant in arrears" is a Depression picture placed before the crash. Abbott's New York photographs are from the later 1930s, not pre-1931. Films from 1974 and 2015 are set dressing, not sources. The claim that a single carrier lock tilts the whole mailbox front is specific and unsourced; check before modelling it.
- **The lift:** the building already has one in canon. The dossier's doubt about walk-ups does not apply.
- **Take the reuse method:** one furniture kit, differences carried by cloth, floor covering and how open the curtains are. That is cheap and fits the surface rules.

### 7. The dream gesture

- **Take:** show only the glove and the one target, with the rest dimmed. Let the thing preview the motion before the player is asked for it. Let the glove follow the player's input one-to-one so the link is obvious. A miss plays as a slip and the scene carries on. Under reduce-motion: a soft dissolve, a locked camera, a steady fade on the cue.
- **Do not take:** binding the gesture to a stick sweep. The game is mouse first, and the gesture has to work on mouse and pad alike through the remap screen.
- **Lily's, not ours:** it tells us to write two lines for the speaker, one for success and one for a miss, and even drafts one. New spoken lines are hers.
- **Its second-try choice is a real design question** (repeat inside the dream, or bring the dream back later). Worth putting to Lily once the first version exists.

### 8. Dead weight in the export

- **What the game does now.** The preset exports everything with exclusions, and `build.py` then rewrites the pack, dropping members by rule (dream incarnations, memory art, cast not in the bar, all but one comic strip) and their imports. So a pruning pass already exists; it works from hand-written rules.
- **Do not switch to "selected scenes and dependencies" now.** The showcase builds itself in code and loads by path in many places. A manifest that lists every such resource is a second hand-kept list, and one missed entry is a missing asset in the shipped build. The documentation does not cover this case.
- **Take the proof, and turn it round.** Record every resource the game loads during a full run, then compare that list with the pack. Anything in the pack that no run ever loaded is the candidate list for a new rule in `build.py`. Anything loaded that is missing after pruning fails the build. This gives the 3.6 GB question a measured answer.
- **How to record loads:** I believe the engine prints each resource load when run in verbose mode, which would avoid touching any script. That is my recollection, unchecked. One run tells you.
- **The stale-remap fault from the review stands** (`build.py:296` against `312-315`) and none of this fixes it. Add a pack check: every remap in the output must point at a member that is also in the output.
- The plugin names it gives for unused-resource scanners are recalled and I could not confirm they exist. Skip them.

## 3. Brief for Codex

In order. Nothing here needs new lines or changes how a character behaves.

1. **Play log as a ring buffer, with the engine's counters.** Frame time, the five pipeline-compilation counters, physics time, video and texture memory, per zone; written on quit. This replaces the looser description in the first brief. I can write it as a standalone file.
2. **Pins that ride their target.** Store a pin as node plus local point and convert each frame. Add the drift number (mark against palm, in screen pixels) to the contact probes, and run it once with a moving target and a changing field of view.
3. **One press, one target.** Lock on button down; rank authored, then mascot, then surface; people block but are never chosen. No hold timer.
4. **Loaded-versus-packed report.** Record a full run's loads, diff against the pack directory, print the largest never-loaded folders. Add the remap check. Change no export mode.
5. **Lamp checklist** from question 4 above, against whatever Vantry's lamp does today. Tell me where it is built and I will review it.
6. **Rescue review:** run the silent test on the existing rebound before changing it.
7. **Flats:** fixtures checklist only. Dress from the written residents.

Keep out: the single-camera arm rewrite, tap-versus-hold, the household table, a stick-only gesture, the scene-dependency export mode, and any line written by us.

## 4. For Lily

- The dream gesture needs two short spoken lines if a miss is to be acknowledged. Hers to write, or to rule out.
- Whether a missed dream gesture gets a second try at once or comes back later.
- Whether the rebound's tugs need more than they have, after the silent test.

## 5. For the researcher, next time

- Open sources. A round with nothing opened is one model's opinion, however careful.
- When asked for the engine's own tools, look for them before designing a workaround: the pipeline counters were one page away.
- Do not answer a question about rooms with invented people.
