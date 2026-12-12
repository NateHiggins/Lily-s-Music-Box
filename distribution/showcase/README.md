# Roof to Harukiya for Windows

Build from this repository root. The base directory is the extracted **full Windows x64** release from production pair 05 (revision `bb656bbdc`), including its matching runtime, PCK, native hose extension and notices.

```powershell
python distribution/showcase/build.py $baseDir $payloadDir --exhibits $exhibitDir
ISCC "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
```

The exhibit directory contains the full newspaper as `speaker/front.webp` and `speaker/back.webp`, the nine pages of the first comic book as `lilith_01/page_01.jpg` through `page_09.jpg`, the loading still as `presentation/curtain.jpg`, and the credits backdrop as `presentation/skyline.jpg`. The standalone daily strip already ships in the base export. Keep the supplemental artwork outside the public repository. The live stage uses the base export’s song, score and performance rigs. The showcase cameras run from that song clock. Use absolute paths and an empty payload directory. The packer copies the approved hiring contact from `distribution/showcase/employment-contact.txt`. Installed copies read it beside `Orison.exe`. Upgrades replace the stock placeholder or an empty file and preserve a customized contact.

## Character assets

The installer uses the checked-in scene `game/showcase/oni_guest.scn`. When the approved model changes, run `distribution/showcase/import_guest.gd` through the serial lane with the matching showcase executable. Set `ONI_SOURCE` to the absolute `art/source/held_characters/oni` directory and `ONI_OUTPUT` to the absolute scene path. This imports the standing guest and embeds the mipmapped material. The scene contains no dialogue or schedule.

Rebuild `game/showcase/ink_glove.glb` with `art/blender/scripts/build_showcase_glove.py` using Blender 5.2. Check the open and closed grip, then inspect a draw and a strike in the installed game. During a shot the arms share the table camera and the cue's depth buffer. Elsewhere the fixed-lens overlay keeps the gloves at a consistent scale.

## Akane’s bar games

Talk to Akane before the show or during free exploration. Choose pool or darts with the mouse, number keys or D-pad and A. Pool alternates shots until someone sinks three balls. A scratch voids that shot’s points. Darts counts both players’ answers across three Rainbow Round cards, with extra cards to break a tie. At the result, R or controller X returns to Akane. Esc or B leaves. At the table and cabinet you can still practise alone or play Cam.

Beat Akane at both games during one visit, in either order, to unlock Keep the Change. Drag a penny to an empty circle on the floating apple and release when the balance reads SAFE. On controller aim with the right stick and release A. First splash loses. If all seven stay dry, the last player wins.
