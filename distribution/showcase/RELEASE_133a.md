# Please Stay on the Line · Windows Preview 133

Local preview for Windows x64. The default installation is the game client. The optional rehearsal host is separate and unchecked. Choose Play solo for the opening ride.

Installer file `Please-Stay-on-the-Line-V4-Setup.exe`

Size 2,683,353,266 bytes

SHA-256 `69A6D101182FAC9CF493ECFFA608F2F809FE02BE1FCC6867A145227E920BD4D9`

## Changes since 129

Opening prompts now prioritize the roof jump and point to Half Baked on landing. The train recognizes the return trip to Harukiya. The piano sightline is clearer. Street preparation starts upstairs and grocery shelf geometry ships prebuilt. See [stage and bell checks](REVIEW_130.md) and [street and installer checks](REVIEW_132.md).

## Local evidence

The payload comparison identified 11 changed scripts, one added geometry file and no removed entries. All 156 opening checks passed in the staged game through the solo dance and seven-cent checkpoint. The street geometry and window digest matched the baseline. The first street frame measured 1,685 ms in this run. That pause remains visible.

The pack-specific audio check passed 409 checks on 130 imported sounds and a freshly rendered ska cue. The direct audio comparison matched all 306 direct files including the supplied Lindy Hop recording. One recording may have both a direct and imported entry. All 36 catalog tracks with local MP4 evidence matched. These checks establish correspondence only.

To repeat, run `audit_v4_payload.py` with the isolated finish project. Run `prepare_v4_audio.py QA_FOLDER PACK_PATH` before launching `v4_imported_audio.gd` in that isolated test folder. Keep the generated audio and private test files outside the distribution.

The installer version and hash were checked against the release record. A fresh install of this revision, independent first visits, hardware controller testing, second-machine verification, rights review and commercial sign-off remain open.
