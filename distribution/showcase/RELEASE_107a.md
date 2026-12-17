# Please Stay on the Line · Preview 107a

**Private Windows playtest only.** [Installer](C:/ov/releases/Orison-V4/Setup-107a/Please-Stay-on-the-Line-V4-Setup.exe) · 4.0 Preview 107 · 2,673,615,550 bytes. Play solo remains first. Multiplayer remains a separate preview with an optional host.

SHA-256 `1512CFFA8C36BC7382CDF2CD5EA72228060260FD2FDAA22B8A477ACCC146A089`

## What changed

- In 4B, aiming at the prize case clears unrelated walking objectives. Selecting an owned toy opens its entry. A blank space opens the collection for the owner. Visitors can still admire individual prizes. Using the cabinet no longer launches a phone replay. Looking away restores the ordinary objective.
- Eight frames reuse the stair and street prints from Harukiya. The current bill, the next one and six past months hang above the lamp and the miniature city. Only 4B uses the smaller frames.
- The last phrase now shows the whole trio in February, July and August too. In the final 1.6 seconds, Lily leads a short bow with Adela and Stacy following. The movement is applied before hand contact and face processing on the original song clock.
- The permit close-up tracks nearer the conductor. The regular beside the last stool stands clear of the camera in July and December.

## Evidence

[QA root](C:/ov/reports/orison_showcase/qa/v4) contains the following run folders. Each used a local test profile. Live stage tests use a restored household, stage the approach to each poster, walk the stairs, start the show and play the full recording without seeking. The driver selects the return button and stages the next visit. These are scripted observations.

| Run | Result and limits |
| --- | --- |
| windows107aGames | 177 checks passed on the Preview 106 client files. Twelve games, 15 awards and 38 tickets, including partial award, capacity and save failure. Staged positions, shortened clocks, scripted inputs and two temporary visiting games. |
| windows107bShelf | 33 passed using source changes over 106. Verified gaps, occupied toys and walking prompt restoration. |
| windows107cYear | 297 passed on unchanged Preview 106 files. Reviewed 149 cut images. The old completion check only proved arrival at credits. July and December showed an obstructed conductor. |
| windows107dGallery | 34 passed with the first gallery fit. Captures showed the shadow box covered part of the prints. |
| windows107eCurtain | 12 failures in 309 checks on the first revision. The drummer's dip was about 1 cm, below the 1.2 cm target. The camera adjustment alone left the conductor obscured. |
| windows107fWall | 34 passed on the revised gallery. Compare gallery-1.jpg and gallery1.jpg with the earlier wall captures. |
| windows107gYear | 311 passed on the 107 package before installation, with no replacement scripts inside the pack. Checked all 12 posters, calendars, entrances, camera cuts, weather layers, full recordings, bows, credits and return to exploration. Sampled world head height at 1.62, 0.90 and 0.15 seconds before each ending. All 36 performers across the year dipped and rose by more than 1.2 cm. The 72 differences ranged from 1.67 to 3.49 cm. Compared start, middle and exit stills of both permit inserts. |
| windows107hShelf | 36 passed after installation. A copy of the 106 earned book bought decorations, a gift and a firework. Checked 4B interaction, eight distinct pictures, purchases and gift after reload. |
| windows107iCases | 117 passed after installation. Started with the 106 three-piece household. Completed all six phone stories with one retry, checked payments, individual saves and waking cell changes. Finished with six miniatures and 13¢. |
| windows107jGames | 177 passed after installation. Repeated the 12-game test with the same staging limits. Verified 15 awards totalling 38 tickets plus capacity and failed-save behavior. |
| windows107kSides | 216 passed after installation. Needle Drop and Moth Hunt awarded 1, 2 and 3 tickets each. Both personal bests and the 12-ticket balance survived reload. Staged aiming, ordinary input events and live score clocks. |

**857 checks passed on the new candidate** across windows107gYear through windows107kSides. This excludes earlier diagnostic runs. No logged errors or leak messages in the five final runs. The year test used the staged pack. The other four tests ran after the silent per-user installation. The pack SHA-256 matched in both locations. See fresh-install.json for all 15 client hashes, seven preserved profile files and shortcut validation. After play, fresh-install-uninstalled.json verified removal of the test registration and shortcut, with 27 top-level profile files unchanged. No earlier installer was replaced.

The pack audit compared 11,564 members and 3,887,718,518 payload bytes. Seven scripts changed from 106. No members were added or removed. See [package.json](C:/ov/reports/orison_showcase/qa/v4/checks107a/package.json) and [local build records](C:/ov/reports/orison_showcase/qa/v4/checks107a). The previous installers and original saves remain intact.

## Release limits

The 36 music archive comparisons passed again in music-with-art.json. The media relationship does not establish permission. Carry forward the licensing and distribution items in [RELEASE_106a.md](RELEASE_106a.md), including guest game, exhibit, voice, character, music and promotional rights. No public deployment.

Still open are a consenting blind half hour, controller and second PC checks, startup and busy-room frame timing, and the guest UID, vector extraction and transparent viewport skin warnings. Sampling each cut does not prove continuous lip sync or rule out every wardrobe intersection. Shared sessions and guest shelf interaction require separate play. Repeat the full first visit on this installer. The previous scripted introduction and upgrade tests are documented in [RELEASE_106a.md](RELEASE_106a.md).
