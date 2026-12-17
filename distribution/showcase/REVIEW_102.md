# Windows release review · Pass 102

These are local verification results for the 101g Windows payload and successive source changes. The 101g installer was kept intact. Paths below are under C:/ov/reports/orison_showcase/qa/v4. Each windows directory contains the script, local profile, frame captures, logs and check receipt. Where present, media.zip identifies the overrides.

## Time to first input

The standalone entry skipped the campaign title that starts loading skyline assets. It now requests 56 scenes after the first marquee frame, before native construction. The normal horizon builder still owns mounting and releases the requests. Early refusal collects any outstanding requests.

| Run | Input ready | Skyline stage |
| --- | ---: | ---: |
| windows102aBaseline | 53.066 s | 8.337 s |
| windows102bEarly | 49.576 s | 6.653 s |
| windows102dEarly | 49.526 s | 6.648 s |
| windows102eBaseline | 51.066 s | 8.338 s |

Mean improvement of 2.515 s to input and 1.687 s in the skyline stage. Two runs per version on the same RTX 4080, fresh profile copies of the completed household, hidden desktop. BOOT102 is engine uptime at readiness. The skyline interval is the difference between the city shells and horizon milestones. No system cache flush or second machine. Continue work on loading. Even after this improvement the first input takes almost 50 seconds.

## Picture and sound

- windows102cSpeech passed 16 checks. The shared caption renderer used to erase the manually assigned background at the start of every cue. The game now defaults to 65% shade, honours the prior setting, and exposes a slider with live preview and persistence. See settings.jpg and compare windows102aBaseline/site0.jpg with windows102bEarly/site0.jpg.
- windows102fYear passed 295 scripted checks and captured 149 cut frames. Ran one restored solo household through the 12 street poster bookings in order. Each approach to the poster was staged. Walked the stairs, started each performance and played the live transport without seeking. Verified the current camera, weather layer and complete cut list, end of recording, sky restoration, title, credits, exploration and Stacy's return. This verifies the playback path. Spot checks of stills do not establish lip sync, pose quality or freedom from flicker in every frame.
- Found a stale performer credit in February after a January booking. The reused card updated its title alone. Now it refreshes Lily's vocal credit on each booking. Added a dark backing to the opening stage caption and fixed rounding across minute boundaries. These edits came after the year run.

- windows102gCards and windows102hReplay caught an early compile error. The corrected isolated test initially crashed because it ran live stage physics with no stage and freed the test director. After isolating the card there were unused nodes in windows102jCards. The final windows102mCards run passed 74 checks, including forward and reverse calendar changes, with no logged errors. windows102kReplay passed 48 checks through January and February in the live venue. Compare 02-credits.jpg to the same file in windows102fYear.
- FIRST_VISIT_TEST.md contains a neutral brief. The optional first_visit.json in windows102kReplay recorded transitions at the roof, street and bar during automated testing. No human blind session is claimed. The five park sign tests also passed.

## Content evidence

- imports102/source.json and verified.json cover 45 watched textures and the one mismatched song. A new isolated Godot project used the source files and their import settings at their original paths. No changes were made to the live import cache. The clean output for **all 45 textures** matches the Windows pack byte for byte. This supersedes the stale-cache discrepancy in 101g. The 28 base and normal maps matched source art by hash, and 14 roughness files preserve every grayscale pixel in green with white red and blue channels. The three bakelite maps have a separate source. This is technical evidence only.
- imports102/audio-spectrum.json compares the game's 40 source Ogg files with the music catalogue. All 40 Ogg hashes matched. The 36 library masters plus Pull Up a Chair matched catalogue MP4 hashes. At 8 kHz mono, the median cosine similarity of corresponding 50 ms spectra for each pair was at least 0.997. The one-second-shifted controls reached at most 0.777. Only four pairs passed the stricter direct waveform test. Desk Lamp Confessions has a quiet gap around 30.1–34.95 s in both versions. Neither Clockwork Waltz master was located in the checked paths, and Three A.M. Radiator has no recorded master hash.
- Audio matching cannot confirm generator accounts, usage terms, cover ownership or missing creation records. The current catalogue still lists 37 tracks without a linked production record, and all 40 are marked for in-game use only. Reconcile before marketing. Review third-party cabinet permission, private exhibits, voice and character sources, public contact details and notices separately.

### One deliberate exclusion

windows102lMusic failed one check. Godot confirmed that Three A.M. Radiator has identical compressed packets, sample positions and duration in the original pack and clean import. The Windows pack disables looping while the source import enables it. The master is missing. A reference search in scripts, scenes, resources and import tables in 101g found only the track's own import record. The next V4 build omits this unused campaign bed. The original source and campaign build are untouched.

Dry run of copy_showcase_base against the actual production_pair05 Windows base using a counting output stream yielded 10,929 retained entries before and 10,927 after. Only three_am_radiator.ogg.import and its .oggvorbisstr were removed. All retained directory checksums were unchanged. Run the next assembled installer and repeat the audit. The old 101g pack will continue to exhibit the mismatch.

## Still open

Run a consenting blind half hour, repeat on another PC with controller and keyboard, address remaining startup and renderer warnings, build the next single installer and test install, upgrade, play, save and uninstall. Keep the optional experimental host separate. No external distribution or commercial clearance.
