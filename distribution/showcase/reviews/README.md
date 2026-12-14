# Claude review material and capture tools

Evidence class: **INERT**

The three dated reviews record suggestions for V3. They are historical context. They do not approve dialogue, revise canon or prove a feature works. The quarter recordings remain review takes.

## Diagnostic scenes

Run these on the hidden Godot lane with a separate writable output folder for each scene. For example, in PowerShell from the repository root, with the output folder in $shots, run

```powershell
$env:PEOPLE = 'evelyn_marsh'
$env:ONLY = 'standing'
$env:LIGHTS = 'neutral'
pwsh -File tools/run_godot_serial.ps1 -Windowed -Scene res://tests/CastPoseTest.tscn -ShotDir $shots -LogPath "$shots/run.log" -TimeoutSeconds 155
```

| Scene under game/tests | Purpose | Controls |
| --- | --- | --- |
| CastPoseTest | Compare wardrobe fit in standing, seated and moving poses | PEOPLE contains comma-separated cast IDs. SET selects a wardrobe. ONLY filters poses. FILM=1 captures motion. |
| StageLookShot | Full-length, bust and face lighting comparisons | Set ACTORS to lily=res://assets/characters/lily/lily.gltf or a comma-separated list of equivalent bindings. |
| LilyBassShot | Check stage silhouette beside the house bass | BASS optionally supplies an external glTF. This is a static wardrobe check, independent of the live hand rig. |
| DreamTissueShot | Compare mapped and flat tissue under the same raking light | No additional input. |
| V2LookShots | Four compass views from each selected performance station | ORISON_PERF_STATION selects a station such as street_arrival. This capture deliberately skips the performance report. |
| V2DrawCallCensus | Attribute draw calls by hiding groups and measuring the change | ORISON_PERF_STATION selects the station. ORISON_CENSUS_BUDGET_S limits sampling. Use the long suite runner for the default 240-second budget. Check cut_short before interpreting the results. |

The last two scenes exercise the underlying city runtime. They do not measure a whole V3 session with the showcase layers active.

## V3 guest and hand checks

- Run `res://tests/CastMovesLineup.tscn` with `SET=club` and an isolated shot directory. Optional `PEOPLE` takes comma-separated cast IDs. Check the six poses in each group and inspect `motion.json` for missing joints or malformed tangent frames. Joint height measures the imported rig, not the sole of the shoe.
- Run `res://tests/NeighbourShiftTest.tscn` for all 24 hours, every delivery address, route exchange and a pair of live walking rigs. The schedule in `game/showcase/neighbour_shifts.gd` advances one hour per two minutes of simulation while the sky holds still. Choosing a new sky time resets the anchor. A requester stays on the agreed route. For a manual check, take an errand, let an hour pass out of sight, return and deliver it. The five performance seats keep their authored reactions.
- Run `res://tests/GloveFlexTest.tscn` with an isolated shot directory for signed curl on both gloves. Inspect the images for thumb placement, cuff seams and prop clearance separately.
- Set `ORISON_V3_CENSUS=street` on a showcase route probe to measure draw-call changes as individual layers are hidden and restored. Allow for the cold start. The deltas overlap and cannot be summed. This is a diagnostic run with the scene paused during sampling.

## Ink Local

The arcade gateway source has already retired the old kiosk. A cached October import still includes it. On those imports `InkLocal.clear_gateway` removes the relocated stair triangles in the Harukiya frame and rebuilds the matching collision. The original removal manifest accounts for 3,364 triangles across six surfaces. A clean import should remove zero.

Run `res://tests/InkLocalCheck.tscn` on the windowed hidden lane with a writable shot directory. Inspect the two services, the public side of the gates and the stairs. The test checks public approach clearance, restricted gate spans, door phases and a refused pass. It does not replace a full street walk.

From the Orison door go along the same pavement toward 41st Avenue, opposite the arcade. Walk between the globe lamps and descend the stairs. At the reader try E or the gamepad use button. The player should keep their pennies. Watch a full 60-second cycle from the right-hand viewing bay, test both gate openings, then go up the stairs and check the street camera, weather and escort.


### Following a commuter

The passenger and mail trains share the neighbourhood clock. Each train has one arrival and one departure, at 30-second intervals. The 48-entry manifest in `ink_commute.gd` repeats at noon. Most residents spend eight and a half game hours in the quarter before their booked train home. Three shorter rotations keep both turnstiles busy. The player still has no pass.

Watch the right-hand gate from the foot of the stair, follow its passenger up and look back at the SUBWAY sign. The returning rider uses the other lane. Two pools of ink carry bar and arcade customers across the traffic. The station interior and street are separate spaces. The same actor changes parents on the way to its normal activity, keeping its touch mark and speech identity. Oversized riders fold down to fit. Distant haunts use a transition at the stoop, without simulating a walk through every building.

Run `res://tests/InkCommuteTest.tscn` on the hidden lane with a new shot directory. It samples all 96 services in a day, both travel directions, original duty hours, the kiosk offset and actor identity. The test steps the clock explicitly. Check gameplay separately for live boarding, street presence, a return trip and a refused player pass.
