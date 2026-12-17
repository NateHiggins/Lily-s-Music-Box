# Please Stay on the Line · Private Preview 122a

[Local Windows installer](C:/ov/releases/Orison-V4/Setup-122a/Please-Stay-on-the-Line-V4-Setup.exe) · 2,678,191,615 bytes

SHA-256 `2E36B5E3A5DF2736E285D666D25FF3D832D05AC4E2DA6BDCCD2CCB1543F97584`

## Wallet recovery

The [package audit](C:/ov/reports/orison_showcase/qa/v4/checks122a/package.json) compared all 11,575 members with 120a. Only showcase/neighbourhood.gd changed. Copies of earlier QA households came from 101bHome, 111cCases, 116hSpend and 116lReread. The original households remain separate.

The [original test](C:/ov/reports/orison_showcase/qa/v4/windows121dRecovery/runtime_contract.json) reproduced autosave overwriting the last unreadable wallet and an abandoned write taking priority over the backup. The [new packaged check](C:/ov/reports/orison_showcase/qa/v4/windows122aRecovery/runtime_contract.json) passed 26 checks, including new purchases, an interrupted write, a blocked backup destination and recovery through a second load. If neither generation is readable, the wallet stays read-only. If the backup is readable, a repair keeps the damaged primary with its hash and leaves the backup intact. The next normal save resumes rotation.

## Clean installation on the development PC

The [fresh install](C:/ov/reports/orison_showcase/qa/v4/checks122a/fresh-install.json) matched 15 client hashes, the shortcut, registration and five copied profile files. Host scripts were excluded. The [installed recovery check](C:/ov/reports/orison_showcase/qa/v4/windows122oRecovery/runtime_contract.json) passed 26 checks with no engine errors or warnings. All 21 copied fixture files and their originals retained their original hashes.

The [installed reader](C:/ov/reports/orison_showcase/qa/v4/windows122nPress/runtime_contract.json) passed 17 calendar checks against the installed pack hash. The [scene scan](C:/ov/reports/orison_showcase/qa/v4/windows122pLinks/dependencies.json) inspected all 889 scene paths. It counted dependencies in 436 scenes, matched 3,941 links and loaded both repaired costumes.

## First visit and six calls

The [opening](C:/ov/reports/orison_showcase/qa/v4/windows122aOpening/runtime_contract.json) passed 196 checks with synthetic pad buttons, scripted walking and staged gaze. Counting the menu backdrop as a roof visit gave a false zero. The updated summary reports the intro at 1.039 seconds, roof at 219.995, street at 224.020 and first errand payment at 241.229 after controls unlocked. This script follows the introduction and leaves the roof quickly. It does not measure how a new player finds the way.

[Returning to 4B](C:/ov/reports/orison_showcase/qa/v4/windows122bHome/runtime_contract.json) passed 37 checks. [All six cases](C:/ov/reports/orison_showcase/qa/v4/windows122cCases/runtime_contract.json) passed 117, with [ten more after restart](C:/ov/reports/orison_showcase/qa/v4/windows122dReload/runtime_contract.json). [Display checks](C:/ov/reports/orison_showcase/qa/v4/windows122eDisplay/runtime_contract.json) covered 720p, 1080p, F11, guide navigation, settings and leaving the network preview offline.

## Startup investigation

The [isolated skyline benchmark](C:/ov/reports/orison_showcase/qa/v4/windows121cHorizon/profile.json) used 120a resources and a timed copy of the horizon script, the real entrance transform, a 256 m collision radius and preloaded stock. The two headless runs retained 997 collision parts and excluded 113, matching the live street. Both used 6,060,856 triangles. Building their shapes took 2.57–2.67 seconds of 4.71–4.98 seconds total. Distance mesh assembly took 0.97–0.99 seconds. Pane preparation took 0.59–0.62 seconds. The report uses microseconds except for windows in milliseconds and the three counts. No geometry changes or faster startup claimed.

## Installed baseline completed

The [installed audit](C:/ov/reports/orison_showcase/qa/v4/checks122a/verified-runs.json) passed 1,445 scripted checks. All twelve shows returned to exploration. Across 7,516 samples, all 2,559 active samples reached the mesh with no timing mismatch reported. The [timing report](C:/ov/reports/orison_showcase/qa/v4/checks122a/concert-timing.json) counted 25,381 post-draw intervals outside screenshot work and four over 33.33 milliseconds. April had a 116.26 ms interval just after cutting to the siphon. These are observations on one RTX 4080 development PC.

The [uninstall check](C:/ov/reports/orison_showcase/qa/v4/checks122a/fresh-install-uninstalled.json) confirmed shortcut and registration removal and unchanged hashes for 3,710 profile files including generated caches. The installer remains available.

## Distribution review

[Music evidence](C:/ov/reports/orison_showcase/qa/v4/checks122a/music-evidence.json) · [Recording checklist](C:/ov/reports/orison_showcase/qa/v4/checks122a/music-records.md) · [Asset inventory](C:/ov/reports/orison_showcase/qa/v4/checks122a/content-review.json)

The 36 recordings without generation records match their source media, cover frames and packed copies. Three other shipped entries share two partial manifests. Check the owner fields in both. The package contents review, direct audio report, voice receipts, reproduced ska cue and cartoon resident audio checks match 118a. Keep private. The [release scope](RELEASE_SCOPE.md) still calls for independent player sessions, a second PC and clearance of the remaining [distribution questions](REVIEW_108.md).
