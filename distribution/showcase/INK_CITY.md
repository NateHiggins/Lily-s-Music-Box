# The Orison after dark

## A walk through the acts

* **Roof** — Turn toward the house water tank for the Aeolian player, its spinning crown, the brass pressure gauge, the rain catcher and the baton conductor. Look up at the vane, the spinning dancer and the lightning rod. Watch the ladder on a lunar stop. Try fog near the parapet, snow or aurora at the organ, a cloud stop for the tailor, and reverse time for the waving shadow. Walk along the ledge past the gargoyles and the pigeon parliament.
* **Telescope** — Examine the objective before using it. Raising the scope switches the music to the rooftop carillon. Scan the roofline for the four singing tanks, the clock, two adjoining advertisements, smokestacks, a sleepless tower, the cranes, the clothesline and the noon whistle. The repairman works the far edge of the billboard. At sunset the tower's shadow moves on its own. Hold the moon near the centre to catch a brief lens wipe. The Queensboro towers conduct the harp, the little elevated train and the tug.
* **Street** — Look down during the fall. The pavement braces for the landing, the windows wake up and the lamps part. The Orpheon cart performs between the two entrances. Approach the lamps, the receiver and the doorman. Look down for the drain, the manhole and the puddle. Walk toward the other end of the frontage for the signal, newspaper flock, mop and hydrant. Follow the moving bulbs to the arcade and look for the meter beyond the entrance.
* **Arcade** — Look up as you enter. The Nickel Revue opens with a ten-second turn and repeats every 160 seconds of arcade time. Check the trapeze, fuse box, change banker, ticket train and little runaway. The cabinets withdraw their arms as you approach. Watch Wyrm Stack's spectator and record wheels, the Hushbreakers usher, the moth, the camera and the prize bear. The undertaker appears on bills with Paper Jam. The playing cabinet or records take priority over the house music.
* **Harukiya** — The bar keeps its own stage and jukebox. In Pull Up a Chair, look for the bridge shots at 0:44, 0:48 and 2:13 and the carillon at 2:52.6. The band takes the final bow.

## Cues to look for

* On a rainy roof, follow the water from the large gauge on the right of the Aeolian player. The brass hammer meets its gong at the turn of the measure. Three smaller cups tip one after another. The pigeons answer the vocal parts. On a cloud stop the tailor leaves stitches behind the needle.
* Watch the stretch of pavement between the lantern and the arcade during the rebound. The last paver sends a bounce through the marquee. Step up to the ring beside the red doorway to hear the street song get a visual answer from its horn. Follow a loose sheet from the EXTRA stand during a gust. The umbrella stand catches the sheet and folds it into a boat.
* Watch the key ring beside the locksmith when facing a machine. The keys fan out and the long key points toward the selected machine. The gallery is already open, so no unlock or payment is required. Linger a few steps back between the change machine and Hushbreakers. Look at the chair from the aisle. It leans forward. Use E, click or A to pull it open. Its invitation lasts a few seconds, and it folds away for traffic. The player remains on foot.
* The gallery holds a celebration while a game is in progress. Return to the aisle after scoring five in Wyrm Stack, clearing a puzzle, delivering a perfect round, winning a Paper Jam bonus or clearing twelve obstacles in Lily's Midway. Each light takes its cue from its distance to the winning machine. The cabinet games keep their own rules. Each lost pinball also has an undertaker's paper receipt.
* At the bar, the register curls its slip around a coin. The real upper cymbal rocks as the pedal is released. The ceiling fan and sign answer fills in the live score. During Pull Up a Chair the camera finds the breaking wave at 1:41.69. The bridge rivets pop in order and screw themselves back into place. The register, glasses, fan and sign also listen to the jukebox.
* The music players mouth the two voice parts using the recorded vowel and consonant cues. The silver tanks trade the parts across the skyline. No dialogue is synthesized.

## Maintenance

The four playlists live in game/showcase/ink_city.gd. Each source resumes its own record when revisited. The automata use the original performance masters and cue sheets. They have no separately recorded mechanical arrangements. The skyline switches to the band's live transport during the show.

Rebuild the castings with Blender 5.2 in background mode using art/blender/scripts/build_orison_ink_city.py and pass an output directory after -- for the native scene and export report. The generator writes the GLB to game/showcase.

Run the distribution tests and use ink_city_probe.gd as an external SceneTree script against the portable player on the QA desktop. Set ORISON_SHOWCASE_QA to an existing output directory. The probe exercises room changes, a real cabinet open and close, the live transport and sampled cue maps. It uses cuts and seeks to inspect frames, so it complements a walk-through and a real-time listening pass.

## Repeatable immersion walks

Run route_probe.gd once with the normal weather. Repeat with ORISON_TEST_TREAD=1 in a fresh isolated player profile. The second walk selects Rain, walks the length of a section of keyboard, stops, enters the arcade, walks out and visits the bar. It saves road-trail, tread, wet-entry and stairs-out frames alongside the route contract. Leave this flag unset for a release baseline.

For human playtests, give a player one question per trip. Ask where they were, what they did, what they expected, and what the room did in response. Keep the observation column for the reviewer so it doesn't give away the interaction.

| Ask the player | Observe on the return trip |
| --- | --- |
| What can you work out without reading the instructions? | Check the sightline from the landing to the red lantern and teal arch. Repeat after the rebound with the camera turned. |
| What feels solid under your feet? | Walk the ivory row in both directions. Look across it while standing still. A footfall should sound one key and send a short wave down its neighbours. |
| What changes when you take cover? | Follow ripples into dry shelter. Up to five damp prints should grow fainter, then disappear. A dry rainbow alone should leave none. |
| Can you locate the music with your eyes closed? | Listen near the band's keys, then at the gallery entrance. Check stereo direction separately from level. Start a cabinet, finish and listen for the record returning. |
| Where does the room seem to notice you? | Approach the chair, hold still, move again. Try an empty aisle and a crowded one. Check sightlines at standing and crouch height. |
| What are you looking at when you try to start a conversation? | Face Akane and turn away. Check both input schemes and make sure the nearby action reads before the show shortcuts. |
| Can you find your way back without a shortcut? | Leave the bar on foot, climb, turn right, enter the arcade. Read the stair hint both ways. |
| What moves when you think nobody is watching? | Look away during a phrase, then back. Check that music, faces and mechanical actions remain in time. |
| Where does the spell break? | Pause during a ripple, move against a boundary, leave a cabinet during a celebration and return during the next song. Check for leftover prompts, sounds and movement. |

For a new failure, capture the shortest input sequence that reproduces it. Check the same spot after the fix and repeat in the opposite direction. Automated listening checks inspect player gain and transport state. They cannot judge the final speaker mix.


## Contact studies

* Choose Rain and approach the middle cup beside Aeolian. Center it in view within arm's reach. The right glove shelters the cup. Move aside for the return splash and the musical answer. The upstream gauge keeps its beat.
* Walk across the ivory strip in front of Orpheon. A note travels from each pressed key to the keyboard and the organ answers one octave higher after 350 milliseconds. Leave an audible gap between footsteps to hear the echo.
* In the arcade, stand on the change machine side of the cart facing the folding chair. Let it lean toward you before reaching out. A close approach lets it fold to clear the aisle.

Run ink_contact_probe.gd with the same isolated desktop settings as ink_city_probe.gd. It places the player at three marks and replays movement and a mouse click. Compare the A, B and C frames at each interaction. This targeted test skips intervening travel. Use route_probe.gd for uninterrupted walking.
