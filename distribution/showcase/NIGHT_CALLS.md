# Night calls

## Visitor route

Jump from the Orison roof and turn back to the night desk door. Press E or click to enter. The desk names the current line. The lift defaults to the next call. Face the gate and choose another stop with the wheel or arrow keys, then click or press E, or take the return stair. Try E on a lantern porter or a blank section of hall wall between calls.

| Flat | Caller | Gesture |
| --- | --- | --- |
| 2A | Mina Vale | Clear three marks without filling the blank |
| 4A | Peter Wren | Jump two stacks of forms |
| 2C | Juno Kells | Hold and release to stay tuned |
| 5B | Cal Dwyer | Stop the record in the gold arc |
| 3B | Omar Bell | Catch three cup fragments |
| 6C | Mae Kessler | Follow the highlighted arrows in order |

Use Space, left click or A to act. Arrow keys, the mouse wheel or the D-pad select a direction. Scroll up for left or down for right. Right click, Esc or B wakes you. After a call, choose a response. Each completed call pays three pennies once per session. Visit 4B to see the accumulated change and rehearse without earning twice. The encounter writing is provisional. There is no new saved case history.

## Regression route

Use night_calls_probe.gd as an external SceneTree script with an isolated QA player and separate save namespace. Set ORISON_SHOWCASE_QA to an existing, empty writable evidence directory. Run via the project test lane. The probe triggers the fall and stages exterior viewpoints, lobby touch checks and the foot of the stairs. It uses movement input and the lift to reach each flat and 4B, then walks the first return stair. The first call exercises wake, retry, payment and lift routing. Interaction checks use mouse buttons and the wheel during the calls, with keyboard checks for rehearsal and exit. A passing result does not cover every street, shop, weather, input device or reload.

For the optional local log, set ORISON_PLAY_LOG=1 or pass --play-log after the engine argument separator. On normal scene teardown visit_log.json goes to the QA directory or user://. The histogram reports the whole visit by zone with a one-second cap per frame. The last 3,600 samples include five compilation counter deltas, physics time and memory readings. Treat a coincident compile as a lead. Capture readbacks, staged teleports, startup and verbose logging affect these measurements. The optional use_presses counter can miss input consumed by scene handlers. Use the probe receipts for interaction coverage. Record an ordinary uncaptured walk separately before setting a performance budget.

For resource coverage, capture stdout from a separate --verbose run, then use
`python distribution/showcase/pack_coverage.py Orison.pck first.log second.log --companion Hushbreakers.pck`.
The tool verifies remaps and reports observed resource requests, including their remapped destinations. Missing observations cannot establish that content is unused. Test season changes, alternate routes, cabinet games and the bar before proposing cuts. The packer checks replacements against disk independently.
