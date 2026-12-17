# Please Stay on the Line · Preview 111a

[Private Windows x64 installer](C:/ov/releases/Orison-V4/Setup-111a/Please-Stay-on-the-Line-V4-Setup.exe) · 2,673,617,140 bytes

SHA-256 `4F35B6C8C38741D7CAB214AA556A9B43A8ED493A865CC7B883C31655CE62D4E2`

## What changed

The package incorporates the paid story versus free practice distinction from [109](RELEASE_109a.md), the singing laundry, the tugboat and four corrected concert camera moves, and the two Hushbreakers script reference fixes from [110](REVIEW_110.md). The four revised files in the pack matched the exact combined test copies. The verifier checked all 11,564 pack entries and recorded individual checksums for the next comparison. Other staged files matched Preview 109.

Windows setup defaulted to the offline client. The optional host remained unchecked. All 15 installed client files matched, with no Python or command scripts in that installation. The private rehearsal menu is labelled separately and backing out did not connect. This pass did not test hosting or public multiplayer.

## Installed coverage

[Local package records](C:/ov/reports/orison_showcase/qa/v4/checks111a) include package.json, setup.json, fresh-install.json, story-visits.json and the audit results. The [QA root](C:/ov/reports/orison_showcase/qa/v4) holds the following separate folders. All routes used a hidden desktop with isolated profiles on the same PC. Story movement and controller buttons were scripted. Some cabinet tests use staged scoring opportunities and shortened clocks. Times include load variability on this machine.

| Folder | Checks | Result |
| --- | ---: | --- |
| windows111aOpening | 162 | All 12 introduction scenes, roof drop, milk errand, arcade relay, two train rides, keys, dance and chapter 8 on disk with 7¢. 453.9 seconds from starting solo. |
| windows111bHome | 37 | Restored portrait and purse. Walked to 4B. Unpaid practice kept both balances and the pending calls intact. Bought three furnishings, refused overdraft. |
| windows111cCases | 117 | Walked to all six phones. Completed each dream and reply, including leaving and retrying. Checked payment and waking cell after each. Finished 4B with all six pieces. |
| windows111dReload | 10 | Portrait, all six calls, no pending answer and 13¢ after restart. Single tap could neither reset nor pay again. |
| windows111eDisplay | 27 | Fullscreen default, F11, 1280×720 and 1920×1080 window sizes, illustrated guide, offline preview, settings, cancel quit, restore fullscreen. |
| windows111fGames | 177 | Cabinet payouts, ticket cap, failed saves and duplicate prevention. No guest script lookup warning. |
| windows111gSides | 216 | Needle Drop and Moth Hunt, 12 tickets, both records preserved at reload. |
| windows111hSpend | 36 | Copied earned tickets, bought prizes, gave a gift, launched fireworks, checked the apartment and verified reload. |
| windows111iYear | 363 | All 12 posters, performances, bows, credits and return to walking. Zero pose clock and mesh mismatches across 7,524 singer samples including 2,575 active mouth samples. This checks game cues, not perceived vocal alignment. |

[Verified run inventory](C:/ov/reports/orison_showcase/qa/v4/checks111a/verified-runs.json) records 1,145 successful checks. The audit matched the hash of each recorded probe, the installed client, the installer and 28 input files across five profile handoffs. There was no media override in these nine tests. Re-run `python distribution/showcase/audit_v4_installed_runs.py C:/ov/reports/orison_showcase/qa/v4 111` while the test installation exists.

A separate fresh launch in windows111jBoot used the shortcut target and its working directory with no test script. Local logging and automatic exit after 240 frames were enabled. It reached the initial state in 48.792 seconds. The QA uninstaller removed its shortcut, registration and client, with the 52 checked profile files unchanged. The private installer remains in Setup-111a. Earlier builds and personal saves were preserved.

Reviewed [February laundry](C:/ov/reports/orison_showcase/qa/v4/windows111iYear/02-06-Chorus.jpg), [August tugboat](C:/ov/reports/orison_showcase/qa/v4/windows111iYear/08-03-Tug.jpg), May and September at three points per move. The prior sign and beam obstructions were absent in the sampled frames.

## Performance and release decisions

Playbill input took 53.032 seconds in the opening test. The event recorder started at 53.257 seconds in that run and 48.673 to 50.060 seconds in the three restart runs. These measurements do not establish a startup improvement. Short samples at the first bodega and arcade crossings include transitions and capture overhead. Measure actual player stalls before reducing detail.

The installed audio, voice, resident, procedural track and package content reports reproduced the previous results exactly. The local checks match files, cues and production records. No additional commercial permissions are established. Keep the installer private. The [open release items](REVIEW_108.md) include the 36 music production links, promotional rights, guest and exhibit clearance, generated material, voices, character and likeness review, public contact and signing. Dynamic vector extraction and transparent viewport skin warnings remain under review.

Run the [independent first half hour](FIRST_VISIT_TEST.md) with consenting fresh players, a physical controller, keyboard and mouse, and a second machine. The automated route measures completion and persistence. It cannot assess whether a new player understands the game or enjoys it.
