# Please Stay on the Line · Windows Preview 103a

**Internal playtest only.** The Windows installer is C:/ov/releases/Orison-V4/Setup-103a/Please-Stay-on-the-Line-V4-Setup.exe (2,673,610,715 bytes). Windows displays 4.0 Preview 103. Play solo is the default. Multiplayer remains a preview and the host is optional.

SHA-256 4D1957CABC6DAFAF0E334936543223F3C8DB4C8520541C8F9D401DCCDA29C6B2

Evidence root is C:/ov/reports/orison_showcase/qa/v4. Build records are in checks103a. Each windows103 directory contains an isolated profile, run script, checks, logs and images. These runs use the installed client with external test scripts on the hidden desktop. No replacement game assets. Earlier installers and personal saves were left in place.

## Packaging and saves

- package.json verifies 11,565 pack members with 3,887,707,348 payload bytes. Relative to 101g, six scripts and three stage garments changed. The unused Three A.M. Radiator bed and import record were omitted. See REVIEW_102.md for the loop mismatch, startup timings, credit and caption fixes.
- Installed 101g into a dedicated test directory, then ran the new installer over it with a copy of a completed household. Five copied profile files stayed byte-identical. Windows registered the new version and 15 delivered files matched their hashes. See installed.json. Uninstalled after play and verified 11 profile files across the two test profiles in uninstalled.json.
- A separate fresh install matched all 15 files in fresh-install.json. Both install scenarios used silent per-user setup without shortcuts or the host. clean-uninstalled.json confirms registration removal and unchanged hashes for 19 top-level files across four test profiles.

## Installed play checks

| Run | Passed | What it shows |
| --- | ---: | --- |
| windows103aReturn | 35 | Upgraded installation loaded six completed calls, six miniatures, portrait and 13¢. Six staged discovery stops saved a full visit mask without repeat rewards. |
| windows103bFirst | 120 | New profile through the ride, portrait, landing, milk, arcade lamps, Overlook train, failed note and recovery, return train and dance. Chapter eight saved with 7¢. |
| windows103cDress | 160 | Staged bar entry, walk-on, stage clothing, movement, keys, strings and brushes. Sought near the bow, let playback finish, checked credits, work uniform and rebooking. |
| windows103dHome | 32 | Reopened a copy of the fresh evening. Walked to 4B, spent 6¢ on three pieces, refused an unaffordable fourth and kept the carpetbag balance. |
| windows103eCases | 117 | Reopened the furnished save, walked to six phones and completed all six dreams and replies. An unhelpful reply stayed open. Checked each payment, disk save and waking cell update. Finished 4B with six pieces and 13¢. A seventh charge was blocked. |

All 464 scripted checks passed. See windows103eCases/finished.jpg for the completed miniature town.

## What still needs work

- The menu took 50.164 seconds to become usable on the first evening run. The opt-in first_visit.json captured 28 state changes without hitting its cap. Scripted inputs reached the checkpoint in 455 seconds after starting play. The ride reached the roof at 209 seconds. Use FIRST_VISIT_TEST.md with an unfamiliar consenting player to assess pace and discoverability.
- In visit_log.json the street averaged 23.3 ms per frame with a 34 ms 99th percentile. The brief arcade sample reached 121 ms at the 99th percentile. Measure longer uncaptured visits, including cabinet play. These tests include screenshot stalls. Check the wardrobe notification over light paving in station_route.jpg.
- In the inspection portraits lily-pluck.jpg and stacy-brushes.jpg a stand and the drums obscure parts of the hands. Check the live camera angles separately. Recheck the transparent viewport skin warning, shader warnings and the guest pack's scene ID fallback. Previous full twelve-show and ticket tests are documented in REVIEW_102.md and RELEASE_101g.md. They are separate runs on earlier payloads.
- Repeat standard interactive setup and shortcuts, controller play, save recovery and startup on a second PC.

## Distribution review

client-review.json checks all 18 font listings and local license texts plus the Freesound attribution record in the installed notices. Found 48 processed Freesound paths, no raw paths and no direct filename hits for the three excluded IDs. Renamed derivatives still require source review.

asset-links.json matches the 45 watched textures against clean imports from pass 102 and links 39 catalogued music entries to source and packed hashes. Of those, 36 lack a linked production record. Review the separately composed tony_rawks_ska.ogg as well. Keep catalogued tracks in game only under the current project decision. Check marketing use independently.

Before distribution, resolve guest cabinet and exhibit permission, character and likeness sources, voice and generated asset records, music and cover provenance, public contact details and signing. Matching bytes and notice text establish no commercial permissions. No external release.
