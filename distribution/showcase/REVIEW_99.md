# First errand and import review · 16 December 2026

Internal development pass. The preserved 97a setup predates this work.

## Solo walk

C:/ov/reports/orison_showcase/qa/v4/windows99bMilk contains runtime_contract.json, play.log, the probe, media.zip and screenshots. Windows client Shifts-97a ran with four updated scripts mounted for QA (negative, subtitles, daily and playbill). The APPDATA profile was isolated. The script skipped the opening ride, aimed the camera and used forward movement with live collisions, then sent real F7 key events. No teleport or chapter assignment. All 21 checks passed. This is a scripted regression, not blind feedback.

Compare windows99aMilk with windows99bMilk. The first errand now has priority over the unsolicited daily invitation. End and the pinned guide remain available. Landing recalls the bearing to Half Baked. The register shows the 5¢ evening balance, the six relay inputs cost 1¢ total, and the exit shows the train bearing after returning to the street. The first 30 minutes still need uninterrupted testing through the train, keyboard, dance and home with a returning profile. Watch for the F5 unlock toast competing with venue prompts. Review the register frame rate in motion.

## Windows content evidence

Run python -B distribution/showcase/audit_v4_payload.py C:/ov/releases/Orison-V4/Shifts-97a. The detailed result is windows99bMilk/import-hashes.json. Base Orison.pck SHA-256 is 865cf350b19c22bbc1c67f728c2c443c1151c6ea52acfbd6b6e2c0897d4fc1b2.

* All 40 tracked music sources match their local Godot import stamps. 39 packed imports match the local binary. three_am_radiator differs near the end of the resource, starting at byte offset 1323679. Verify looping in a fresh export. This comparison cannot establish licensing or audible equivalence.
* Of 45 historical texture paths, the three procedural bakelite files match both local stamps and packed imports. For the other 42, the package differs from the local import and the local stamp differs from the current PNG. The cache cannot validate the package against the new sources. All 45 stamp source MD5 values matched the corresponding PNGs at 370533f6f^ in a separate read-only Git comparison. 39 current PNGs match the replacement commit 370533f6f. File names alone would have missed those changes.
* Before release, use a clean import of the current texture sources and rebuild the base export that feeds build.py. Compare the new packed files with that exact cache. Inspect material appearance, record producer evidence and verify the remaining rights in RELEASE_97a.md. Keep the previous pack, saves and installer. No distribution approval.
