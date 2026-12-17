# Roof to Harukiya for Windows

Build from this repository root. The base directory is the extracted **full Windows x64** release from production pair 05 (revision `bb656bbdc`), including its matching runtime, PCK, native hose extension and notices.

```powershell
python distribution/showcase/build.py $baseDir $payloadDir --exhibits $exhibitDir --hushbreakers $hushbreakersDir
ISCC "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
```

For V4, first generate the eight procedural surface sets in a new scratch folder outside the game. Use Python with NumPy 2.5.1 and Pillow 12.3.0. Import that project with the Windows 4.7.1 editor through the shared Godot queue. Use a fresh destination folder for each build.

```powershell
python -B distribution/showcase/generate_v4_finishes.py $finishProject
# Queue the editor with --headless --editor --import --path $finishProject
python -B distribution/showcase/build.py $baseDir $payloadDir --exhibits $exhibitDir --hushbreakers $hushbreakersDir --v4 --finish-project $finishProject
```

The builder checks the 24 source hashes, Godot source and import stamps and matching Windows resource paths. It omits the old payloads and checks the new bytes after packing. Reuse the isolated project for subsequent builds with the same recipe hashes.

The builder reads the three fitted performance tops from the Godot import cache in `game`. If those imports are stale, supply `--wardrobe-project $wardrobeProject` pointing to the matching Godot project root. Its glTF documents and binary geometry must match the checkout. The builder checks Godot’s source and scene digests, then reads the finished pack back to verify the required files, including the ink city and band models.

For the encore branch, supply the private approved Hushbreakers showcase/playtest directory (revision f01885c2). The packer verifies both files and copies `Hushbreakers.pck` and its license notices in `NOTICES.txt` alongside the executable. Keep these files together and outside source control. Leave Build 25 in its own directory.

The exhibit directory contains the full newspaper as `speaker/front.webp` and `speaker/back.webp`, the nine pages of the first comic book as `lilith_01/page_01.jpg` through `page_09.jpg`, the loading still as `presentation/curtain.jpg`, and the credits backdrop as `presentation/skyline.jpg`. The standalone daily strip already ships in the base export. Keep the supplemental artwork outside the public repository. The live stage uses the base export’s song, score and performance rigs. The showcase cameras run from that song clock. Use absolute paths and an empty payload directory. The packer copies the approved hiring contact from `distribution/showcase/employment-contact.txt`. Installed copies read it beside `Orison.exe`. Upgrades replace the stock placeholder or an empty file and preserve a customized contact.

## Roof and skyline

Ask Vantry for **Take the guided sky tour**. The 15 highlights run for about three minutes. Use the mouse or right stick to look around, Left/Right or LB/RB to change sights, and Esc or B to return to the roof. At the finale, E or A continues through the rest of the 53 views. The full tour stops at the last view. Weather and astronomy also offers each sight individually.

The tour uses the detached preview calendar. Its lunar eclipse and October Moon follow the Queens ephemeris. The November eclipse starts two minutes before totality and advances one game minute per second. The tour lets the double rainbow keep its color during the cyclone. Returning to exploration restores the normal lens, clock speed and weather treatment.

Run `blender -b -P art/blender/scripts/build_showcase_roof.py -- <external_review_directory>` with Blender 5.2. The script reads the roof layout, city elevations and street frame, writes review stills and the native scene outside the checkout, and exports `game/showcase/observatory.glb`. Keep the sign centres and rotor pivot in `observatory.gd` aligned when changing their mounts.

On the roof, the cup rotor follows the sky's cloud wind speed. The parapet lights and distant signs respond to solar elevation, including during time travel. Check the initial telescope target, the two rear weather stations and the jump before promoting a new portable build.

## Character assets

The installer uses the checked-in scene `game/showcase/oni_guest.scn`. When the approved model changes, run `distribution/showcase/import_guest.gd` through the serial lane with the matching showcase executable. Set `ONI_SOURCE` to the absolute `art/source/held_characters/oni` directory and `ONI_OUTPUT` to the absolute scene path. This imports the standing guest and embeds the mipmapped material. The scene contains no dialogue or schedule.

Rebuild `game/showcase/ink_glove.glb` with `art/blender/scripts/build_showcase_glove.py` using Blender 5.2. Check the open and closed grip, then inspect a draw and a strike in the installed game. During a shot the arms share the table camera and the cue's depth buffer. Elsewhere the fixed-lens overlay keeps the gloves at a consistent scale.

## Akane’s bar games

Talk to Akane before the show or during free exploration. Choose pool or darts with the mouse, number keys or D-pad and A. Pool alternates shots until someone sinks three balls. Hold the mouse button or controller A to charge, then release. Drag the mouse back to take manual control of power. A scratch voids that shot’s points. A correct dart earns two points times the ring multiplier, plus the clue bonus. Darts counts both players’ answers across three Rainbow Round cards, with extra cards to break a tie. At the result, R or controller X returns to Akane. Esc or B leaves. At the table and cabinet you can still practise alone or play Cam.

Beat Akane at both games during one visit, in either order, to unlock Keep the Change. Drag a penny to an empty circle on the floating apple and release when the balance reads SAFE. On controller aim with the right stick and release A. First splash loses. If all seven stay dry, the last player wins.

## Optional shopping arcade preview

Build this branch to an empty, separate **portable** payload directory. Run its own `Orison.exe` with the adjacent pack, extension and notices. The standard installer targets the release candidate's installation. Keep Build 25 and its installer separate.

Walk straight into the front rail marked **STREET** and keep moving to leap, or use **Space / Y** near the edge. After the bounce, follow the red lantern down the stairs and turn right through the red door. To leave Harukiya, walk back through that door, climb the steps and follow the teal **Vantry Arcade** sign. Walk under the arch to enter. The centre openings at the ends of the promenade lead to the street and Harukiya. **Q / Y** is a shortcut back to the street after the jump.

In Harukiya, **Q / LB** opens the arcade before or after the set. **F / Y** cues the band and **T / Shift+T** or **D-pad right / left** previews the next or previous month before the set. The [performance calendar](SEASON.md) follows local time at launch. During the walk-on or performance choose **Back to the bar** to stop and cue the band again. **Skip to credits** goes to the closing card. Finishing the whole song also opens the shopping arcade choice there.

Look at a brass cabinet and press **E**, click or use **A**. **Esc / B** leaves the cabinet except at Hushbreakers, which has its own controls.

- Across from Radio Service, steer Wyrm Stack with WASD, arrows or the D-pad. Space or A starts a round and pulses a drifting piece. Eat gold and carve pink tiles to score five.
- The violet cabinet by Shoe Rebuilding plays Hushbreakers. Enter or A confirms. Use WASD, arrows or the left stick to move. Space swings, J swaps, K uses the tool and L interacts (B, X, Y and A on a controller). Esc or Start opens the game's menu. E or controller Back steps away and holds the match until you return. Quit in the game menu takes you back to the promenade. Leaving the arcade ends the session.
- At Radio Service, select one of eight records with up/down and play or stop it with Enter or A. The record follows you along the aisle.
- At Photo Supplies, frame with the mouse or right stick. Left/right selects a print style. Enter or A saves a PNG under **Pictures / Vantry Arcade**.
- At the Gilded Moth, turn the selector with Q/E, the shoulder buttons or a click. Drag, hold WASD or the arrow keys, or lean the left stick to tilt the labyrinth and picture puzzle. In Memory, click two cards or use the D-pad and A to find eight pairs.
- At Run the Car, watch for paper passengers. Click their floors, then the destinations shown under Aboard. Alternatively choose a floor with up/down or the wheel and send the cage with Enter or A. Give the doors time to close.
- At the Postmaster’s Trial, match each envelope to the name on a pigeonhole. Use DEAD for unlisted recipients. Click a box or select one with the arrows or D-pad and confirm with Enter or A. The mechanical clerk stamps each decision.
- Each penny machine gives you two minutes per credit. Click or press Enter or A to play. Esc or B leaves the machine and resets the round. Only six built-in illustrations appear in the Moth.
- Watch the floor near the shoe shop. Aim at Tardi and use the same interaction to inspect it.

Press **R / B** on the promenade to return to your place in Harukiya. The pause menu also offers **Back to Harukiya**. The promenade uses the resident passage and its storefronts. The rest of the building and shop transactions stay outside this demo.

The jade Wyrm Stack tower and violet Hushbreakers organ play silent exhibition games between customers. These games have their own state and leave your scores alone. Look for the amber gramophone at Radio Service and the cherry bellows camera at Photo Supplies.

### Rebuilding the arcade

Use Blender 5.2 with a separate external review directory for each script.

```
blender -b -P art/blender/scripts/build_showcase_station.py -- <station_review_directory>
blender -b -P art/blender/scripts/build_showcase_gallery.py -- <gallery_review_directory>
```

Review the native scenes and stills before packaging. The station script exports the machines and ropes. The gallery script reads the plaza roof plan and exports the inner vault, shop trim, clock surround, floor inlays and two fixture patterns. Godot binds catalogue materials to metre UVs, mounts the shades at the switched bulbs and restores the borrowed surfaces on departure. The daylight roof shell and public clock remain part of the resident passage.
