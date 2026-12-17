# Please Stay on the Line · Windows Preview 106a

**Private playtest build.** [Windows installer](C:/ov/releases/Orison-V4/Setup-106a/Please-Stay-on-the-Line-V4-Setup.exe) · 2,673,614,424 bytes · 4.0 Preview 106. Play solo is selected first. Multiplayer is marked Preview. The optional host was excluded from both Windows tests.

Installer SHA-256 `49FFDF7663B3856A330193503328BADE83612D3FDAFDDFC11564A2D99A85D500`

## Windows and saves

[Local receipts](C:/ov/reports/orison_showcase/qa/v4/checks106a) include setup.json, package.json and both installation logs. Checked 11,564 main pack members covering 3,887,714,819 bytes of payload. The package includes the guest loading and paving changes, objective shading, marked milk and checkpoint recovery described in REVIEW_104.md and REVIEW_105.md. Verified the updated scripts and performer tops. Omitted the unused Three A.M. Radiator bed.

- Installed Preview 103 into the dedicated QA folder then upgraded to 106. Also installed 106 separately after uninstall. Both silent installations matched all 15 client files and preserved seven copied profile files. Verified version, shortcut executable, working folder and empty arguments. Both uninstalls removed registration and shortcut. Verified unchanged top-level profile hashes across 17 files on upgrade removal and 32 on fresh removal. See baseline.json, upgrade.json, fresh-install.json and the two *-uninstalled.json files.
- Two direct launches of the installed executable with logging and automatic exit reached readiness at 48.991 and 48.609 seconds on this RTX 4080 PC. No gameplay driver in these launches. See windows106bLaunch and windows106bMenu. These checks do not cover clicking through the wizard or manually launching from Start.

## Installed play results

All 553 assertions passed across six automated runs. Folders are under [V4 QA](C:/ov/reports/orison_showcase/qa/v4). Each contains runtime_contract.json, the external driver, logs and captures. No content overlays. Tests used separate profiles with copied checkpoints between related processes.

| Folder | Passed | Evidence |
| --- | ---: | --- |
| windows106aRescue | 38 | On the upgraded copy, recovered a deliberately damaged test checkpoint using a completed 103 household backup. Six staged discoveries saved without duplicate payments. |
| windows106cFirst | 120 | Fresh start, 12 unskipped scenes, roof and street, 5¢ milk delivery, 1¢ relay cost, Overlook return, dance and disk checkpoint at 7¢. |
| windows106dHome | 32 | Restarted, walked to 4B, bought three pieces for 6¢. Blocked overdraft. Pocket pennies unchanged. |
| windows106eCases | 117 | Restarted with 1¢ and three pieces. Reached all six flats, played each call and dream through its reply, tested a retry, checked individual saves, payments, lights and waking cell changes. Finished the remaining three purchases and blocked an extra charge. Disk shows chapter 8, cases 6, stock 6 and purse 13¢. |
| windows106fTickets | 216 | Needle Drop and Moth Hunt paid 1, 2 and 3 tickets each with staged approaches and aim. Verified best scores, 12 saved tickets and no late payouts. |
| windows106gSpend | 30 | Reloaded earned tickets. Gift, outdoor firework, cleanup and three 4B prizes. No penny charge. Verified reload. |

Opening input and gaze were scripted. The route took 454.939 seconds after selection. See checks106a/opening.json and windows106cFirst/first_visit.json. Readiness took 49.437 seconds. Arcade mean frame time was 28.04 ms over 102 frames, p99 73 ms. Bodega p99 was 86 ms over 245 frames. Both samples include captures. Prioritize a longer uncaptured measurement and startup profiling. Inspect the objective over the apartment prize shelf in windows106gSpend/earned-room.jpg during free play.

## Distribution review

- Checks106a/with-art.json covers the installed notices, all 18 font listings, the Freesound record, 48 processed paths, no raw paths and zero direct filename hits for the three excluded IDs. Check renamed derivatives independently. asset-links.json relates 45 watched textures to clean imports and 39 catalogued music files to source hashes.
- Run `python distribution/showcase/audit_v4_payload.py INSTALL_FOLDER` to generate a JSON file, then `python distribution/showcase/audit_v4_music.py FILE.json`. See music-with-art.json. All 36 music entries without linked production records matched local MP4 and audio hashes, installed imports and cover images. Across 32 frequency bands sampled every 128 ms, minimum timing correlation was 0.97779. Largest shifted comparison was 0.38942. The first frame and cover differed by at most 1.14 mean channel levels at 64×64. This corroborates the media relationship only. It does not establish authorship or permission.
- Preserve the in-game-only music restriction. Reconcile the 36 missing production records and separate tony_rawks_ska.ogg. Review promotional rights separately. Guest Hushbreakers notices identify a demo with all rights reserved. Confirm distribution permission for it and the exhibits. Close character, likeness, voice, generated material, contact and signing reviews before public release.

## Remaining validation

Use FIRST_VISIT_TEST.md for fresh consenting players and keep their observations separate from scripted results. Repeat on a second PC and controller. Check loading, the three balances and the first unsignposted detour. Repeat the full twelve-show camera and costume review and the remaining cabinets on this exact build. Follow up the guest scene UID fallback, vector shader warnings and skin diffusion disabled on transparent views. No external publication or deployment.
