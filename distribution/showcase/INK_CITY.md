# The Orison after dark

## A walk through the acts

* **Roof** — Turn toward the house water tank for the Aeolian player, its spinning crown, the brass pressure gauge, the rain catcher and the baton conductor. Look up at the vane, the spinning dancer and the lightning rod. Watch the ladder on a lunar stop. Try fog near the parapet, snow or aurora at the organ, a cloud stop for the tailor, and reverse time for the waving shadow. Walk along the ledge past the gargoyles and the pigeon parliament.
* **Telescope** — Examine the objective before using it. Raising the scope switches the music to the rooftop carillon. Scan the roofline for the four singing tanks, the clock, two adjoining advertisements, smokestacks, a sleepless tower, the cranes, the clothesline and the noon whistle. The repairman works the far edge of the billboard. At sunset the tower's shadow moves on its own. Hold the moon near the centre to catch a brief lens wipe. The Queensboro towers conduct the harp, the little elevated train and the tug.
* **Street** — Look down during the fall. The pavement braces for the landing, the windows wake up and the lamps part. The Orpheon cart performs between the two entrances. Approach the lamps, the receiver and the doorman. Look down for the drain, the manhole and the puddle. Walk toward the other end of the frontage for the signal, newspaper flock, mop and hydrant. Follow the moving bulbs to the arcade and look for the meter beyond the entrance.
* **Arcade** — Look up as you enter. The Nickel Revue opens with a ten-second turn and repeats every 160 seconds of arcade time. Check the trapeze, fuse box, change banker, ticket train and little runaway. The cabinets withdraw their arms as you approach. Watch Wyrm Stack's spectator and record wheels, the Hushbreakers usher, the moth, the camera and the prize bear. The undertaker appears on bills with Paper Jam. The playing cabinet or records take priority over the house music.
* **Harukiya** — The bar keeps its own stage and jukebox. In Pull Up a Chair, look for the bridge shots at 0:44, 0:48 and 2:13 and the carillon at 2:52.6. The band takes the final bow.

## Maintenance

The four playlists live in game/showcase/ink_city.gd. Each source resumes its own record when revisited. The automata use the original performance masters and cue sheets. They have no separately recorded mechanical arrangements. The skyline switches to the band's live transport during the show.

Rebuild the castings with Blender 5.2 in background mode using art/blender/scripts/build_orison_ink_city.py and pass an output directory after -- for the native scene and export report. The generator writes the GLB to game/showcase.

Run the distribution tests and use ink_city_probe.gd as an external SceneTree script against the portable player on the QA desktop. Set ORISON_SHOWCASE_QA to an existing output directory. The probe exercises room changes, a real cabinet open and close, the live transport and sampled cue maps. It uses cuts and seeks to inspect frames, so it complements a walk-through and a real-time listening pass.
