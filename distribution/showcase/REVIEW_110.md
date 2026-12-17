# Please Stay on the Line · Windows release review 110

## Candidate and method

Use the single [Preview 109a installer](RELEASE_109a.md), SHA-256 `24B084A15AEFF164861C651F667F32FAD5E8A9863ADE75C231BEE5F3D68D5AF6`. This pass used a new local destination and isolated profiles on the development PC. The default client install matched the 15 manifest items. The optional rehearsal host remained separate. [Install and audit records](C:/ov/reports/orison_showcase/qa/v4/checks110a) sit alongside the test folders below. Each completed suite writes runtime_contract.json. These are scripted checks. The QA runner supplies inputs and some starting states. A person walking in blind may have a very different experience.

## Installed build

| Folder under [local QA](C:/ov/reports/orison_showcase/qa/v4) | Coverage |
| --- | --- |
| windows110aOpening | 162 checks. Fresh solo profile, simulated controller buttons with scripted gaze and movement. All 12 opening scenes without skipping, roof drop, milk, relay, two trains, keys, dance and chapter 8 with 7¢ on disk. Play solo to the end of that route took 455.7 seconds. See checks110a/opening.json for events relative to readiness. |
| windows110bGames | 177 checks. 15 payouts totalling 38 tickets. Includes mounted Hushbreakers and temporary visiting cards. Shortened clocks and staged scoring positions exercise game payout logic. Does not measure human difficulty. |
| windows110cSides | 216 checks. Needle Drop and Moth Hunt earned 12 tickets with scripted interaction and aiming. |
| windows110dSpend | 36 checks. Reloaded the 12-ticket copy, spent tickets separately from pennies, delivered one gift, fired one bloom, refused a second, checked the display in 4B, focused and left a shelf and validated the disk state. |
| windows110gYear | 359 checks. All 12 posters through full performances, bows, credits and free movement in the bar. Copied completed story profile. The two singers produced 7,516 samples, 2,567 active mouth samples and zero timing or mesh mismatches. Lily has no vocal cues in January, March, April, May, September or October. |

The five routes passed 950 checks in total. The same candidate previously passed [the six stories, progress and reload checks](RELEASE_109a.md). This pass extends that evidence. It does not count the earlier checks again.

## Music and camera

The observer samples both scored singers after rendering, compares their animation clocks with the director and checks live mouth shape values against the face controller. A singer may be silent for an entire number. This distinguishes a missing mesh update from a phrase without cues. It cannot judge whether a vowel sounds right. The first observer read the parked bar after entry and collected no samples. I stopped windows110eYear and corrected it to use the live scene. Its partial output is excluded.

The February, May and September laundry cut was obscured by a rooftop sign. The revised camera clears it. Five frocks wear collars, puff sleeves, waistbands and pegs, with a staggered open vowel. August's bare tug gained a deck stripe, portholes, wheelhouse trim, a banded stack and a whistling mouth. The first camera pass still caught an overhead span near the start. A higher position cleared it. Compare [February before](C:/ov/reports/orison_showcase/qa/v4/windows110gYear/02-06-Chorus.jpg) with [February after](C:/ov/reports/orison_showcase/qa/v4/windows110lFinal/02-06-Chorus.jpg), and [August before](C:/ov/reports/orison_showcase/qa/v4/windows110gYear/08-03-Tug.jpg) with [August after](C:/ov/reports/orison_showcase/qa/v4/windows110lFinal/08-03-Tug.jpg).

windows110jShots and windows110lFinal each passed 114 checks using temporary local source overrides. The latter replayed the four full shows after the final edits, including start, midpoint sample and late framing checks. I reviewed those stills. All 632 active mouth samples matched in the final rerun. Neither override changes the installer.

## Hushbreakers

The host mounted a verified guest pack whose scene scripts used a fallback path. windows110iGuest passed five first-load checks. windows110kGuestPlay matched all 175 gameplay checks from windows110bGames and revealed a second fallback in the playable shell. The revised mount registers missing main and shell script identifiers only after verifying the guest pack hash and mounting successfully. It leaves existing identifiers untouched. windows110mGuest passed six mount checks. windows110nCombined matched all 175 gameplay checks, with neither UID warning. The combined override contained byte-matched source copies of hushbreakers.gd, live_set.gd, ink_skyline.gd and tenement.gd. The override skips the two normal pack and profile checks. It does not replace packaging and clean installation.

## Loading

Playbill input in windows110aOpening took 54.267 s. The event recorder began at 54.284 s. World startup marked completion at 38.734 s. Venue preparation reported 3.508 s. The horizon interval took 6.714 s including 0.692 s of window preparation. Stage measurements are nested and exclude some first-frame work. Local cache state was uncontrolled.

windows110hCost passed six checks. After normal startup, two warm passes rebuilt the 997 active shapes from the original 18,182,568 vertex entries, with zero face differences. The 113 out-of-reach parts stayed excluded. Reading the shared near-detail surfaces took 604 and 1,043 ms, other surfaces 4 and 154 ms, index expansion 257 and 258 ms and setting faces 2,399 and 2,410 ms. The shapes never entered the live physics world. These are separate warm diagnostics, not a startup speedup. The earlier windows110fCost temporary redirection failed to resolve a test script. Its result was discarded and the overlay generator retired.

Focus future timing on shape construction, the interval between world readiness and the first usable menu, and the first frame after each transition. Keep exact native geometry and test cancellation and re-entry. Remaining engine warnings include dynamic vector extraction and subsurface scattering in a transparent viewport.

## Sound records

* direct-audio.json covers 306 raw audio entries matching their project files. The installed dance recording and supplied High Heels on Polished Oak had a correlation of about 0.9996 at zero lag in the 4 kHz comparison.
* ska.json links the Tony Rawks track to the project's procedural composer. Re-encoded and project audio had identical decoded PCM hashes. The packed imported track matched the corresponding cache file.
* voices.json links 28 bar and 56 telescope clips to exact source texts, hashed dry recordings, output hashes and model settings. Fifteen patron lines use five approved cast profiles. Receipt reference hashes and transcripts matched those profiles. The remaining lines use the operator design. The Sun uses the later scope-voice07 pickup. I listened to it and confirmed the current line. The audit keeps transcripts and reference audio out of its report.
* quarter.json covers 45 residents. All 135 installed speech envelopes reproduced exactly from decoded audio at 12 samples per second. All 45 freshly synthesized effects matched installed PCM at 16-bit precision. This does not reproduce or clear the speech model.

## Release gates

Keep the installer private. File identity establishes provenance only. [Review 108](REVIEW_108.md) still applies to the outstanding production links for 36 music assets, promotional rights, guest content, character and likeness checks, generated assets, voices, contact details and signing. This pass did not authorize any distribution.

Use the [half-hour protocol](FIRST_VISIT_TEST.md) on fresh profiles with independent players, physical controller, keyboard and mouse, and a second PC. Record confusion and recovery separately from scripted completion. Preserve the prior builds and saves. Include the unpaid practice wording from 109 and any qualified source revisions below in the next candidate. Recheck first visit, prior saves, guest play, show cuts, and uninstall after packaging.

The QA uninstaller removed the test registration and shortcut. All 64 checked profile files retained identical hashes. Eight temporary GPU pipeline caches from completed tests were removed separately to recover 1,922,882,124 bytes. No player profile was used. Earlier installers remain intact.