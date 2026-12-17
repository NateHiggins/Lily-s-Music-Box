# V4 pass 104 · First visit and startup

Changes in the working source for the next Windows build. Preview 103a remains intact. The tests below used Shifts-101g with local script overlays on the hidden desktop, RTX 4080, isolated profiles. They do not replace an installer retest. Earlier pack differences include the stage garment exports and the unused radiator track.

## What changed

- While the street is being built, request the booked guests, the trio and their starting clothes. Collect every accepted request before the next yield. The existing actors still instantiate and fit their clothes. Release the extra references after seating.
- Hold a temporary dictionary of small ground surfaces already read for collision. Reuse them for the paving batches by mesh identity, with fresh reads on misses. Drop the dictionary after this pass. The campaign does not request this cache. Include the new ground script in Windows packaging.
- Use the adjustable subtitle shade behind the walking objective and the lower prompt. Size the backing to the text, retain the outlines and leave it transparent at zero. Compare windows103bFirst/station_route.jpg with windows104hWalk/station_route.jpg and compare landing.jpg with clear.jpg in the latter run.

## Local evidence

Under C:/ov/reports/orison_showcase/qa/v4, see each run's play.log, play.log.stderr, media.zip, images and runtime_contract.json. Times are from engine start. The returning profile used copies of the completed 103eCases household. The staged six-stop tour includes walking through the arcade entrance and checks for repeat rewards and retained progress.

| Folder | Test | Menu ready | Paving |
| --- | --- | ---: | ---: |
| windows104aSplit | Returning baseline with split timings | 51.681 s | 1.231 s |
| windows104bGuests | Read guest outfits early | 49.292 s | 1.108 s |
| windows104eTrio | Include the trio | 49.110 s | 1.213 s |
| windows104fGround | Compare reused surfaces with fresh reads | 49.128 s | 1.235 s |
| windows104gBands | Returning with all changes, 33 checks passed | 49.147 s | 0.543 s |
| windows104hWalk | Fresh with all changes, 28 checks passed | 48.696 s | 0.534 s |

All six runs produced 4,196 patches in 137 batches. The comparison run cached 3,151 surfaces and reported no differences when the paving combiner compared its hits against fresh reads. The initial windows104cSurfaces overlay missed the compiled ground redirect and cached zero. windows104dCast failed during script resolution and the test process exited abnormally. The corrected QA overlay uses the source script at its original path. The production pack builder removes both the redirect and the old compiled file when replacing a script.

Verified all eleven script overrides against the local files from windows104hWalk and checked the resulting pack redirects in memory using put_member and verify_remaps. Eight packing unit tests passed. The new v4_walk_contrast.gd probe opens solo, skips the ride, walks off the roof, checks default, clear and restored shade, delivers milk for 5¢, spends 1¢ on the relay and checks the route to Overlook with 4¢ remaining.

## Limits and next tests

The pacing improvement in the paving stage repeated. Total boot timing varies with machine state, frame work and shader caches. Do not add the trial differences or promise a specific load time. In windows104gBands 4.5 seconds elapsed between guest seating and the next process frame. Actual weather binding took about 0.4 seconds. Profile the long frame and the 2.4 seconds between the companion and startup completion. Inspect a new player's ability to pick out the loose milk bottle among similar shelf stock. The first visit and return tests are scripted. A blind half hour, controller and second PC tests, and a new installed build remain open.
