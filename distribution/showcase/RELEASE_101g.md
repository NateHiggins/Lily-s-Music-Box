# Please Stay on the Line · Windows Preview 101g

Internal playtest only. The Windows installer is C:/ov/releases/Orison-V4/Setup-101g/Please-Stay-on-the-Line-V4-Setup.exe (2,674,916,942 bytes).

SHA-256 A4F954B231FE3B0E4D219E14BECA7B2BF490B4E19FF42372A28E25525F8C8506

Evidence lives under C:/ov/reports/orison_showcase/qa/v4. See checks101g/package.json for verification of 11,567 pack entries and checks101g/installed.json for hashes of 15 installed files. Per-user clean installation without icons or server. Earlier installers and personal saves were left in place.

## First evening and six stories

These scripted Windows runs tested successive changes using the earlier 97a client and QA content overrides. Each used an isolated profile. See each run's runtime_contract.json, play.log and images.

- windows101aEvening passed 118 checks. The full introduction including the portrait and mirror led to the roof jump, Half Baked, six lamps, station stairs, Overlook, a piano mistake and recovery, return train, bar stairs, dance and eight lights. Chapter 8 saved with 7¢ in the evening purse. About 51 seconds to ready, then 7m36s with scripted inputs and gaze. A new player's pace remains unknown.
- windows101bHome passed 30. Reopened the portrait and chapter, walked from the roof to the lift and furnished 4B. Three purchases left 1¢. The fourth was blocked without charging the carpetbag.
- windows101cDance passed 13. Compared dream.jpg with 101a after moving the dance partner away from the doorway. The end cue gives the balance and points to 2A.
- windows101dCases passed 109. Continued the household, walked to each of six calls, tried a wrong answer on the first, completed the dreams and replies, checked individual saves and Waking Cell progress. Each paid 3¢ in each purse. Finished the six miniatures in 4B and blocked an extra charge. See waking_cell.jpg and finished.jpg.
- windows101eTrail passed 33. Reopened the completed household and checked all six follow-ups with staged approaches.
- windows101fReceipts passed 115. Repeated all six calls after delaying the wardrobe notice. Each reward message was visible.
- Five picture and guide tests passed in test_park_signs.py. Revised directions distinguish solo and partner play, the three currencies and how to cover a shortfall.

## Installed client

Three hidden desktop runs used the clean install with external QA scripts, separate profiles and no replacement game content. Staged locations and aim limit the conclusions about wayfinding.

- windows101gReturn passed 35 checks. Copied five files from windows101dCases. Recovered six answers, portrait, six miniatures and 13¢. Visited the clock, post, two benches, camera and radio. Verified the six unlocks and saved visit mask of 63 without new payouts.
- windows101hTickets passed 216 checks. Live Needle Drop and Moth Hunt rounds each paid 1, 2 and 3 tickets. Both best scores and all 12 tickets reloaded.
- windows101iSpend passed 30 checks. Copied only the earned ticket book. Bought the duck, lamp, globe, sweet and firework. Checked duplicate rejection, no penny spend, one resident gift, one outdoor show and 4B display. Reloaded the book with zero tickets, three decorations and one gift recorded. See earned-room.jpg.
- checks101g/uninstalled.json confirms removal of the test installation and registration. All 13 top-level files in the three test profiles retained their hashes. The original installer remains available.

## Remaining checks before distribution

- Run a fresh blind 30-minute session with no route instructions. Track where players stall or miss prompts, time to street, first paid game, first resident and return home. Repeat on another Windows PC. Check the opening time separately from warm starts. Verify the default shortcut launch and upgrades over a prior install on a disposable machine.
- Recheck the twelve performances through the bow, especially skin in transparent views. Review speech contrast against bright backgrounds, including windows101gReturn/site0.jpg. Resolve the main scene UID fallback, transparent viewport scattering warning and vector extraction diagnostics. Keep experimental multiplayer separate from solo marketing.
- checks101g/content-review.json records 37 of 40 catalogued songs without linked production records. All 40 carry in_game_only. Verify trailer use separately. The packed imports of one track and 42 of 45 historical textures do not match the local cache. Establish provenance and run a clean import and export before reassessing. Three excluded Freesound IDs had no path hits. Check renamed derivatives, guest game permission, cabinet audio, character and voice sources, notices and generated asset disclosures. No commercial clearance or external deployment.
