# A year at Harukiya

The local month at launch books the show, the two listening stations and the poster wall for one visit. The rooftop clock changes the sky independently. The band takes requests with T and Shift+T or left and right on the D-pad. F or Y starts the set. A request leaves the advertised show on the wall.

Adela plays the keyboard. Lily plays upright bass. Stacy plays the brush kit. The keyboard takes a bank of struck metal bars or a reed register, and the hi-hat can carry a ring of paired jingles. The original recordings set the clock. Adela sings lead. Lily answers or joins her on five of the short songs. These are staging choices made by listening to the combined vocal stem. Glass Orchard and Under the Canopy use held vowels and breaths without lyric cards.

## Performance scripts

| Month | Song | Direction |
| --- | --- | --- |
| January | Glass Orchard | Match the bridge lattice to the chiming glasses and the celesta bars. Give the first breath to the listener, then move in on the held vowel. Cross the water between phrases and return to the room before the bow. |
| February | Stripes of Velvet | Start on Lily and let a curl of smoke echo the curve of the bass. Adela takes over in profile. Let the visitor choose a sightline before the reeds bring Adela back. Lily answers in rose light. |
| March | Bloom in the Quiet | Build three small blooms. Let the siphon answer the keys before the first vocal entrance. Give the room to the visitor between lines. Cross the river before the last line lands in close-up. |
| April | Waiting for the Cloudburst | Hold the river before Adela enters. Return the floor to the listener as the storm builds. Let the siphon forecast the storm and take the bridge into her profile, then shorten the cuts from brush to string to refrain. Let the final key release the storm. |
| May | Under the Canopy | Open under the rotating fan. Let the first long vowel widen into a two-shot, walk during the breath, then push in on the second swell. Match the jingle ring to the bridge steel. |
| June | Golden Hour Blinds | Start wide in gold and find Adela at the piano. Open the room for the first open window. On the repeat, bring Lily into the light, let the till chatter, then take the rhythm outside. |
| July | A Threat in the Blue | Set the permit’s prim little conductor against blue daylight. After the walk, roll the frame off level. Cut through the truss to the last vocal warning and end abruptly at the drums. |
| August | Amber Rivers | Cut from Adela to the river and carry the amber reflection to the glasses. Leave space to walk. Hold on Lily while Adela sustains the last line underneath her, then reunite them. |
| September | The Third Thread | Introduce string, bar and jingle in three cuts. On the third thread, move from Adela to the pair. Hand the room back on the resolution and return to a pair of dancing stools. |
| October | The Discipline of Shadows | Enter from the street. The first confession moves from an overhead brush stroke to a low angle. After the walk, tilt the stage against the straight bridge girders. Let smoke and the bass carry the exit. |
| November | Kindness for the Unseen | Meet Adela before the first word. Walk through the verse, then find Lily on the wordless answer. Cross the river to the framed conductor and pass the title line from Adela to Lily. |
| December | Pull Up a Chair | The long invitation. Let the visitor find a place between the piano and the brushes, follow the exchange between Adela and Lily and the replies from the counter, take the bridge out to the river, and return for the refrain and the full-company bow. |

## Playback

Every cut uses elapsed recording time. The floor passages restore the listener's own position and gaze. The intermission can return the visitor to the bar and rebind the band for another request. The full ending leads to credits and free exploration.

[season_direction.py](season_direction.py) contains phrase and mouth-shape keys, lyric captions, camera cues and four lighting marks per show. A 100 Hz vocal envelope shapes the sustained notes. The drum attacks and estimated keyboard and bass parts use separated recordings, with a beat-based bass fallback. These parts are performance approximations. To revise the measured input, run [extract_season.py](extract_season.py) against the private stem folders. Ordinary edits only need the checked-in [measurements](season_features.json).

The ten short cut lists and instrument scores live in [season.json](../../game/showcase/season.json). Regenerate with [arrange_season.py](arrange_season.py) using NumPy, FFmpeg and FFprobe. April keeps its [storm score](../../game/showcase/cloudburst.gd) and December its [long edit](../../game/showcase/live_set.gd). The twelve WebP prints are keyed by track ID. Monthly lettering and paper damage are separate from the illustrations.

## Wardrobe and rehearsal

[The Blender fitting pass](../../art/blender/scripts/fit_harukiya_bodices.py) rebuilds the three performance bodices from their original cut patterns. Supply an output directory outside the game for review. Compare the upper edge from front, side and back with the musicians playing. After a geometry change, remeasure the moving cloth against the standing profiles before updating source bindings.

Run [season_live_probe.gd](season_live_probe.gd) as a test script with an isolated user profile and a fresh ORISON_SHOWCASE_QA output folder. It enters the venue directly, samples the three standing bodices, cues all ten short performances in order and checks camera selection, player movement, return gaze, live mouths, rests, keyboard motion and the final credits. It intercepts the first nine credit rolls to keep the same room. Set ORISON_SAMPLE_VOCALS to 1 for timestamped close-up samples. These captures are for review only.


## The counter band

Rebuild with Blender 5.2 using [build_harukiya_ink_band.py](../../art/blender/scripts/build_harukiya_ink_band.py) and an output directory for the editable scene and mesh checks. [ink_band.gd](../../game/showcase/ink_band.gd) uses the live score for drum, piano, voice and bass entrances. The featured group changes every four beats. The free-running jukebox gets a private spectrum analyzer while a record plays. The fan, lamps and stools share the room pulse. Actors and the visitor keep nearby seats grounded. The visual seats borrow the original room triangles and leave physical supports and seat reservations in place.
