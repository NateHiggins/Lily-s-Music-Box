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
