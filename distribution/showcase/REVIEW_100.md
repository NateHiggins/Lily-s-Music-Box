# Eastern Plaza and the Overlook · 16 December 2026

Internal development pass against Shifts-97a. The installer remains unchanged. Local evidence is in C:/ov/reports/orison_showcase/qa/v4. Every test directory contains the script, exact QA override archive, isolated profile, logs and runtime_contract.json. The walking tests include screenshots. The new station script is on the V4 packaging list and build.private_payload found all 125 listed paths.

## Findings and corrections

- windows100aTrain followed the straight line from Vantry Arcade to the station entrance. A shop support stopped the player at (22.51, 0, 9.61). See entry.jpg.
- windows100bTrain passed 68 checks with a corner detour. The recorded objective still pointed 52 m behind the player on the boarding platform. The piano accepted a fresh crossing after an extra note. Check-in, the 1¢ song reward and both free train rides worked.
- windows100cTrain passed 102 checks with updated directions. From the roof, the test walked to Half Baked, paid for the relay, reached Eastern Plaza, climbed three switchbacks, boarded, made a deliberate false start on the piano, completed the row, saved the tune, rode back and descended to street level with 5¢. Outbound walking used surveyed positions and checked each landing. Return walking used the game’s own next target. See play.log, station_route.jpg, keys.jpg and home.jpg.
- windows100dKeys passed 49 headless checks. Both directions at the landings, missed and repeated notes, reverse recovery, timeout reset and ordinary improvisation are covered. The timeout probe calls the same reset used by the clock.

## Limits

The walking tests use scripted gaze and input, skip the opening ride and stop when Harukiya becomes the street objective. They do not verify a first-time player can interpret the captions. The new station cues apply to solo play. Verify the shared piano with two seats separately. Recheck the route inside a fresh installer. The next continuous run should play the introduction without seeking, then return by the corner shop to the red stair, walk into Harukiya, dance, and verify the 7¢ save at chapter 8.
