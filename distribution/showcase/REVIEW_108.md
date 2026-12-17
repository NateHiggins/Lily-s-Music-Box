# Orison V4 · Installation and first evening review

The [Preview 107a installer](C:/ov/releases/Orison-V4/Setup-107a/Please-Stay-on-the-Line-V4-Setup.exe) remains the private Windows candidate. The edits below are for the next package. Preserve the earlier installers and the separate multiplayer preview.

## Candidate as installed

[Evidence](C:/ov/reports/orison_showcase/qa/v4/checks108a) includes the setup receipt, file hashes, scripted visit summary, payload audit and uninstall log. Uninstall removed the registered program and shortcut. All 32 checked files across the test profiles kept their hashes. A separate local test folder on the development PC is not a clean second computer.

- windows108bPad passed 162 checks. The first harness tried to load a game singleton too soon. Fixed the harness and restarted on an empty profile. Button events used the controller input path. Walking and gaze were scripted. The 12 scenes played in order without skips. Fell to street, handed in milk for 5¢, spent 1¢ on the six lights, rode the free train both ways, earned 1¢ on the floor keys and 2¢ dancing. Checked chapter 8 and 7¢ on disk. The opening took 457 seconds after choosing solo. Readiness took 49.1 seconds.
- For the six tenant calls, all 12 shows, apartment and arcade results see [the previous review](RELEASE_107a.md). These were separate tests. No blind participant or physical controller was involved in this pass.

## Changes tested as overlays

- windows108cGuide passed 28 checks. Start, D-pad, A and B opened, navigated and closed the illustrated book. First street help opens on Story walk. Choosing a different page is respected on reopening. Chapter 8 opens home help. The final chapter was staged in this short check.
- windows108eReward passed 32 checks. One staged completed call unlocked the RB walk. A staged wardrobe award correctly produced distinct keyboard and pad text. The screenshot caught dialogue covering the reward, prompting a further fix.

- windows108gSight passed 65 checks with all seven changed game files loaded together. The test waited for landing dialogue, triggered the award and saw the Barn owl subtitle after speech with over four seconds left. The same run entered the grocery, completed the errand and relay, returned to the street and found all nine occlusion boxes. Reviewed the door, milk, register, payment and unlock frames. The unlock shot is the first frame of the fade.

## Half Baked render measurements

Two runs on the development PC with a fresh QA profile each, Godot 4.7.1 custom, Forward+, Vulkan, RTX 4080, 3440 × 1440. Used the scripted walk, one second to settle, then twelve seconds of fixed gaze per stop without frame capture. See 108dTiming.json and 108fWalls.json. The baseline passed 23 checks. The bodega-only overlay passed 21. The overlay driver omits two checks of the base pack entry point and settings. Both walks completed the milk handoff, arcade relay and exit.

| Stop | Installed fps | Wall change fps | Installed p99 ms | Wall change p99 ms |
| --- | ---: | ---: | ---: | ---: |
| Menu | 49.8 | 49.9 | 22.63 | 22.31 |
| Roof edge | 49.7 | 49.9 | 24.40 | 23.78 |
| Landing | 37.9 | 38.2 | 32.14 | 30.52 |
| Milk | 50.0 | 49.9 | 23.20 | 23.08 |
| Till | 29.4 | 40.8 | 39.97 | 28.30 |
| Arcade | 42.5 | 42.7 | 30.42 | 30.24 |
| Street after arcade | 39.6 | 40.2 | 29.74 | 29.60 |

The new visibility bounds sit 12 mm inside the opaque architectural boxes. The till's median draw calls fell from 16,799 to 11,273. Glass, doors, collisions and interaction geometry are unchanged. The comparison is local. Walking positions, weather and passing traffic can vary. The landing still had two frames over 50 ms on both walks. Startup took 49.43 and 49.31 seconds respectively. No startup improvement claimed.

## Distribution

Both DLL hashes match their build records and both records name the same Godot C++ SDK commit and library hash. The next packaging step preserves the original notice bytes and adds attribution for voice input. The temporary packaging test rejected a changed copy of either DLL and a replaced notice. It also checked the updated Windows guide.

All 18 fonts have notice entries. The Freesound ledger is included, with 48 processed files and no source paths detected. Local cache hashes differed for 42 historical textures. All 45 packed texture hashes matched the separate clean-import record from pass 102. Of 40 catalogued music entries, 39 are present. The radiator title track is absent. Review the separate tony_rawks_ska.ogg entry. See payload.json, asset-links.json and native-review.json.

Keep distribution private. The project restricts catalogued tracks to in-game use. The 36 missing production links, promotional use, Hushbreakers and exhibit permission, voice and likeness records, character and generated asset review, public contact and signing remain open. File matches do not establish permission. No store upload or deployment.

## Next qualification

Package the changes and repeat the connected route in the new installer. Get a blind half-hour session with a first-time player on keyboard and a separate one on a physical controller using [the observer brief](FIRST_VISIT_TEST.md). Check the 49-second load, guest scene UID fallback, vector shader warnings and skin scattering warning on transparent views. Repeat the longer tests on a second computer before making performance claims.
