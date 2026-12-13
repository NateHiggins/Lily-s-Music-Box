# Vantry Arcade • seasonal programme

The default cabinet lineup features **Paper Jam** in the west bay. Hold and release Space or gamepad A to launch. Use A/D, the arrow keys or the shoulder buttons for the flippers. Drag down on the table to tension the spring. Release when the launch marker turns green for an extra 500 if you hit N first. After launch press either half of the glass to flip. Stamp different letters within 1.6 seconds to build a chain up to ×4. File N, W and C for 1,000 and ten seconds of double pay. Refile during overtime for 3,000 and one extra ball on the first surplus per credit. The table gets a little steeper each filing, up to four increases. A pinball entry uses one ball count in `rounds`, either `[3]` or `[5]`. Each count has its own record. The Last Tram edition replaces Paper Jam in that bay.

Paper Jam uses a short sample of `red_stapler_mechanism_work.ogg` from Normal Working Conditions. The original Red Stapler Waltz plays only when the listening counter is quiet. The calculator, cardstock, spring slide and page sounds also come from that project. The filing bell comes from the game’s mechanical sound library. Review rights before sharing.

The [performance calendar](SEASON.md) chooses the show, posters and eight records from the local month at launch. The rooftop clock is independent. Optional older Vantry bills can still supply machines, patrons and the opening challenge. Their edition name, song and record fields are superseded by the calendar.

## Mechanical cabinets

The house build loads the moving stock from **arcade_works.glb**. Rebuild it with Blender using **art/blender/scripts/build_arcade_works.py** and a private review directory after the double dash. Review the assembly and run the windowed Paper Jam and Lily tests before packaging. Each bay uses its own mechanism. A change of bill can select the puppet theatre, pinball desk, shuttered tenement or tram depot without changing the pack. Wyrm Stack uses a bed of rising keys. Hushbreakers keeps its native game running on the organ screen. The penny machines retain printed artwork and instructions beneath the moving hardware.

## What a visitor can do

On the roof, Esc or Start opens Vantry’s sky menu. Walk forward into the STREET rail to leap, or press Space or Y. Walk to Harukiya or use Visit Vantry Arcade from the roof menu. The arcade entrance lists the two visiting machines by side and the featured song. The centre openings at the promenade ends lead to Harukiya and the street after the jump. The red door in the bar leads back outside. R or B and Q or LB remain travel shortcuts. Before the show, T and Shift+T or D-pad right and left move between months. F or Y cues the band. During the walkable shots the player keeps control of the listener camera. Esc or Start opens intermission. Choose Back to the bar to leave the set immediately or Skip to credits to see the closing card. Only finishing the song counts as hearing the full set.

Each listening station uses the same eight sides in order. Start at any number. The next side plays automatically, wrapping from eight to one. Stop on the phonograph or select the currently playing record at the listening counter. Music ends on departure or when the band takes over.

## Optional cabinet updates

The Clockwork Midway puts Lily’s Midway in the east bay and Paper Jam in the west. Opening Night restores Last Light in the east via **opening_night.json**. On an upgraded preview a prior custom bill still takes precedence. To select the new pair, run
`python distribution/showcase/programme.py install distribution/showcase/lily_midway.json $payloadDir`
and restart. Use the rollback command below to restore the previous edition.

Press Space, Enter, Up, gamepad A or click the glass to start, then press again
to jump. Clear a drum or spring target for 10 points, catch a note for 50 and
earn one point per 12 mm of belt travel. Each hit costs a ticket. Esc or B leaves.
Use `"game": "lily"` with `"rounds": [3]` or `[1]` for separate record tables.
A jointed puppet runs above a continuous tread. The cams, drum pairs and rising jacks follow the same course as the collision checks.
The five pitches use its spectral_queen bell, rendered at A4 by the original
Python synthesizer. The cabinet needs no Python runtime.

Build from the repository root following [the showcase instructions](README.md). Keep a fresh private payload directory. Build the independent preview installer with the Hub define so testing never replaces the original showcase.

~~~powershell
ISCC /DHub "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
python -m unittest distribution.showcase.test_programme
python distribution/showcase/programme.py check distribution/showcase/last_tram.json
python distribution/showcase/programme.py install distribution/showcase/last_tram.json $payloadDir
python distribution/showcase/programme.py rollback $payloadDir
~~~

The bundled bill is [The Clockwork Midway](../../game/showcase/programme.json). [Opening Night](opening_night.json) restores the earlier east-bay puzzle. The [Last Tram](last_tram.json) example changes all eight sides, headline act, visiting players and Akane’s opening offer, and adds a tram to the west bay. The first patron hosts Rainbow Round. Cam, Lena, Peter, Evelyn and Juno each have a trivia probability and throwing dispersion. Use three to five different residents. Akane’s tournament progress is separate.

Change the date, title and game rounds in a copy. Select eight unique IDs from [the local shelf](../../game/showcase/record_shelf.json). The first is the house pick. There are two guest positions, east and west. Use a stable ASCII identifier per game. Each windows round is the 16-bit pattern of switches that solves it, read from upper left across rows. Empty puzzles are rejected. Tram rounds are stop numbers 1–9. A changed board sequence gets its own personal best. A blank machines list leaves the seven permanent stations.

### Test and stage a monthly change

Use Python 3.11 or newer on the operator’s machine. Close the player before changing its bill. Use a QA installation for the commands above. Install and rollback read the installed pack’s fallback, check the target shelf and cabinet scripts and refuse invalid updates before replacing the bill. The first change backs up the actual player default. A later change backs up the previous override. Repeating an install preserves the backup. Restoring the bundled edition removes the override so a later full installer can update the default. Move a damaged override aside before installing. Keep each release’s full installer and matching bill if a full version rollback is needed.

To stage a change, run the new bill through the installed hub probe first. Pass its headline runtime contract and the exact tested player folder to the bundler.

~~~powershell
python distribution/showcase/programme.py bundle distribution/showcase/last_tram.json $payloadDir $receipt $newZip
~~~

Use a new ZIP name each time. The tool checks the bill, cabinet claims, headline, return route and five embedded source hashes against the receipt. It requires the SHA-256 hashes of the player and both packs to match that playthrough and records them alongside the default and selected edition hashes. This is a local consistency check. It cannot authenticate a sender, certify the entire binary or clear distribution rights. The generated archive contains only Vantry.json, build.json and player instructions. Keep private paths, receipts and patron details out of the archive. No player needs Python. Quit, save any current Vantry.json outside the game folder, copy in just the new Vantry.json beside Orison.exe and restart. Reverse that swap to withdraw an update. Never put a bill inside Build 25.

### Check the exact supporter download

Use the actual ZIP on a separate QA installation. Save the SHA-256 from the bundler in the release notes and compare it through a trusted channel. **verify** reads the ZIP without extracting anything or changing the player. **install** repeats verification before replacing the bill. The optional digest checks the whole archive, including its instructions. Keep the loose JSON command for development.

~~~powershell
python distribution/showcase/programme.py verify $newZip $qaDir --sha256 $expectedDigest
python distribution/showcase/programme.py install $newZip $qaDir --sha256 $expectedDigest
~~~

For each route use a fresh QA directory. Copy the intended source bill to **expected.json** there before starting **route_probe.gd** through the hidden desktop lane. Omitting this file checks the bundled default. The probe places the player at the roof jump mark and uses movement input from the landing. It checks the whole bill, street advertising, entry into Harukiya and the return from the arcade. Keep this runtime contract separate from the music and cabinet contract.

~~~powershell
python distribution/showcase/programme.py qualify $qaDir $newZip $hubReceipt $routeReceipt
python distribution/showcase/programme.py rollback $qaDir
~~~

Restart after rollback and repeat the route and **qualify** with the restored edition’s ZIP and both matching receipts. The qualification command requires the same executable, packs and bill in both playthroughs and reproduces the archive byte for byte. Retain both receipts for each edition. If a check fails, hold the rollout, restore the last tested edition and verify its route. Do not switch versions in a running player.

### Approval before any Patreon post

- Lily chooses the monthly offer, early access period, public release date and feedback address. Confirm the public name and contact card on a clean installation. Record her acceptance of performance timing, captions and the cabinet feel with a physical controller.
- Verify redistribution permissions for every included asset and third-party pack, review notices, and decide how to sign the Windows installer. Test a fresh install and an upgrade on a second machine, including a prior override and retention of personal records.
- Confirm that the creator account, benefits and delivery channel are ready. Use authorized test accounts to check supporter access, public access after the window, revocation and the previous download. Keep moderator contacts and an incident withdrawal procedure available. No account or posting action is part of the local commands.
- Publish only the approved installer, bill ZIP, matching checksums, changes, known issues and rollback instructions. Keep test captures, contact drafts and QA paths private.

## Monthly production

1. At the start of the month, shortlist two feasible cabinet ideas, clear the music and artwork, and invite supporters to vote on the next machine. Record the closing date and result. Keep the playable public hub free.
2. Mid-month, freeze a recording and build its own stage cues. Rehearse the full set, play each cabinet and check scores after a restart. Run the previous bill against the candidate. A new game type, recording, cast member or rig needs a reviewed build. Bills cannot download or execute code.
3. Give supporters an early Windows build after rights and release approval. Include changes, access instructions, known issues, checksums and a feedback route. Test with a clean install, upgrade and rollback. Recheck gamepad, small displays, jukebox stop, manual selection and accessibility captions.
4. Release the same verified revision publicly after fixing blockers. Archive the installer, matching bill, notices, QA evidence and changes. A broken bill can be withdrawn independently. Keep old downloadable builds available only where rights permit.

The private exhibit set, Hushbreakers playtest pack, music, voices, fonts, artwork, public contact and bundled notices require a distribution review before any external delivery, including patron previews. Song catalogue fiction provides no license evidence. No live Patreon connection, publication, payment collection or online presence is included.

## Later shared rooms

Keep stable place, machine and rules IDs across editions. Start with opt-in friends sharing a room, using an authoritative service for occupancy, machine reservations and the concert start timestamp. Let every client keep its own camera, captions, controls and comfort settings. Match on build and programme hash before sharing a game. Keep local scores separate from competitive results. Restore offline play if disconnected. Establish consent, blocking, reporting, moderation and data retention before public lobbies or chat. Keep billing identity outside the gameplay service.

## Visitor regression checks

Run **visitor_probe.gd** with the same isolated profile, hidden desktop lane and fresh **ORISON_SHOWCASE_QA** directory as the packaged route checks. Run once with the house bill and once with the visiting bill. Keep the capture directories separate from the route and music tests.

The probe checks roof wayfinding, a Twister visit to the sheltered arcade, both guest bays, postal trays scoring seven, eight and zero, picture rewards, the Akane sightline, dart release and leaving the live show. It positions the player at each machine and sets the first two Moth games to their won state to check the reveal. It completes Memory by matching the shuffled deck. Inspect the resulting pictures for layout, contrast and occlusion. These checks do not measure how easily a new player finds a machine.

## Interactive music review

Run hub_probe.gd as the external script of the packaged Windows player through the hidden desktop lane with ORISON_SHOWCASE_QA pointing to a fresh output directory. An empty alternate subdirectory requests a second visit with the other number. The probe accelerates positioning and seeks the listening stations near their ends. Both shows use the actual playback clock. Review the runtime contracts, shots, transitions and sound separately. A successful automated check cannot establish the aesthetic quality of a performance.

Pull Up a Chair uses the original score. The cuts follow the opening piano figure, the sung exchanges and the instrumental break. The 139.45 s truss-to-string transition leads the 139.48 s pluck. The floor returns at 145 s. Check listener position, gaze and contact from two floor positions. The title invitation gives the camera back to the listener.

Waiting for the Cloudburst uses the complete 30.8 s recording. Its shorter phrases motivate faster cuts. The live sky borrows the tour storm and the light on the musicians shifts from crimson to cyan and back. The first verse gives the floor to the player. The second half follows the brushes, bass, solo voice and final keys. The lead timing and trio arrangement are estimates from listening and frequency analysis of a stereo mix. They are not isolated vocal or instrument transcriptions. The stage uses the existing real-time camera, crisp frames and practical lights. No pre-rendered video or simulated film shutter is required.
