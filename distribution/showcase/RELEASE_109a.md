# Please Stay on the Line · Preview 109a

[Private Windows installer](C:/ov/releases/Orison-V4/Setup-109a/Please-Stay-on-the-Line-V4-Setup.exe) · 4.0 Preview 109 · 2,673,616,475 bytes

SHA-256 `24B084A15AEFF164861C651F667F32FAD5E8A9863ADE75C231BEE5F3D68D5AF6`

## Candidate

Includes the illustrated solo guide, controller prompt and reward fixes, Half Baked visibility changes and native library notices described in [review 108](REVIEW_108.md). The guide opens on the story walk in town and home help after the dance. It keeps the player's page between visits in the same stage. The new solo wardrobe notice waits for spoken captions.

[Evidence folder](C:/ov/reports/orison_showcase/qa/v4/checks109a) contains the verified pack inventory, installer hash, installation log, file checks, notice and media comparisons. All 11,564 entries passed the pack check. The seven changed runtime files matched their source bytes. The offline default installed 15 client files matching the manifest, with a valid Start menu shortcut and working directory. The rehearsal host is separate and unchecked. Tested in a dedicated folder on the development PC.

## Installed route

These are automated checks on the Windows candidate with isolated profiles and scripted movement. Test folders sit beside the evidence folder. The controller inputs were simulated. No human blind test is claimed.

| Folder | Evidence |
| --- | --- |
| windows109aPad | 67 checks. First ride skip, street landing, guide navigation, return from pause, reward after dialogue, milk, register, arcade relay and exit. Staged chapter and reward for help and caption checks. |
| windows109bHome | 32 checks. Loaded a copy of the real windows108bPad opening checkpoint from 107. Portrait and 7¢ restored. Walked to 4B, bought three pieces, rejected overdraft and kept the carpetbag balance. |
| windows109cCases | 117 checks. Loaded 109bHome. Walked from the roof to all six tenants. Completed each dream and submitted a reply, including an exit without payment and one unhelpful answer with a retry. Checked receipts, progress on disk, payments, waking cell growth and retiring phone lights. Completed 4B with 13¢ and no seventh charge. |
| windows109eReload | 10 checks. Reopened the completed copy with the original portrait, six calls, no pending reply, full town and 13¢. Tapping F7 once neither replayed the story nor charged again. |

**226 checks passed on the installed candidate.** Uninstallation cleared its registration and shortcut. All 34 checked QA profile files retained the same hashes. Earlier builds were preserved.

Separately, windows109dPractice passed 35 checks with a later source-only change to tenement.gd. The bedroom prompt identifies unpaid practice and hides the selector when only Mina is available. Starting and leaving practice kept both balances and story progress intact. Preview 109 still says “Play again” on the first visit. Include the new wording in the next package.

## Timing and distribution limits

The installed guide test reached input at 49.84 seconds. In startup-stages.json, four composition traces show a median 6.69 s in the horizon interval and 5.89 s in the street, arcade, bar and receiving interval. These are stage boundaries. They exclude work outside world composition. Measure mesh preparation and collision setup separately before changing the skyline. Check startup cancellation, the full street view and transit collisions after any change.

The 45 clean texture imports, 18 font records and Freesound ledger matched. The media references and import evidence were unchanged from Preview 107, so its 36 archive comparisons carry forward. Both native DLLs have shared attribution in the installed notices. These checks confer no rights. Keep the candidate private pending the licensing, promotional, contact and signing items in [review 108](REVIEW_108.md).

Still needed are independent blind half-hour sessions, physical controller and second PC testing, full uninterrupted opening on this candidate, and repeat show and all-cabinet coverage. Earlier [show and midway coverage](RELEASE_107a.md) applies to 107. Investigate the existing guest scene UID fallback, vector extraction and transparent viewport skin warnings. No external distribution.
