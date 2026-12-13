# Vantry Arcade • monthly editions

The Windows preview runs offline. The city calendar can visit 1928 or 1929 without changing the published edition. An edition changes only when the player updates the build or installs a new bill and restarts. No account or network is required.

## What a visitor can do

Use Vantry’s observatory menu to visit the arcade directly, or jump down and walk to Harukiya as usual. R or B returns from the arcade. In the bar Q or LB visits the arcade again. Before the show, T or D-pad right changes the song. F or Y cues the band. During the walkable shots the player keeps control of the listener camera. Esc or Start opens intermission. The credits offer a return to the room.

Each listening station uses the same eight sides in order. Start at any number. The next side plays automatically, wrapping from eight to one. Stop on the phonograph or select the currently playing record at the listening counter. Music ends on departure or when the band takes over.

## Prepare an edition

Build from the repository root following [the showcase instructions](README.md). Keep a fresh private payload directory. Build the independent preview installer with the Hub define so testing never replaces the original showcase.

~~~powershell
ISCC /DHub "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
python -m unittest distribution.showcase.test_programme
python distribution/showcase/programme.py check distribution/showcase/last_tram.json
python distribution/showcase/programme.py install distribution/showcase/last_tram.json $payloadDir
python distribution/showcase/programme.py rollback $payloadDir
~~~

The bundled bill is [Opening Night](../../game/showcase/programme.json). The [Last Tram](last_tram.json) example changes all eight sides, headline act, visiting players and Akane’s opening offer, and adds a tram to the west bay. The first patron hosts Rainbow Round. Cam, Lena, Peter, Evelyn and Juno each have a trivia probability and throwing dispersion. Use three to five different residents. Akane’s tournament progress is separate.

Change the date, title and game rounds in a copy. Select eight unique IDs from [the local shelf](../../game/showcase/record_shelf.json). The first is the house pick. There are two guest positions, east and west. Use a stable ASCII identifier per game. Each windows round is the 16-bit pattern of switches that solves it, read from upper left across rows. Empty puzzles are rejected. Tram rounds are stop numbers 1–9. A changed board sequence gets its own personal best. A blank machines list leaves the seven permanent stations.

The distributor can ship the validated UTF-8 file as Vantry.json for players to place beside Orison.exe. Only use this with the corresponding preview. The installer deliberately leaves the optional bill alone. The operator tool saves the previous valid bill as Vantry.previous before replacement. On a fresh install the first backup is this checkout’s bundled bill, so use the matching release checkout. To recover from a malformed file, move Vantry.json aside and restart. The executable falls back to its own bundled selection. Preserve the previous full installer and bill together for version rollback.

## Monthly production

1. At the start of the month, shortlist two feasible cabinet ideas, clear the music and artwork, and invite supporters to vote on the next machine. Record the closing date and result. Keep the playable public hub free.
2. Mid-month, freeze a recording and build its own stage cues. Rehearse the full set, play each cabinet and check scores after a restart. Run the previous bill against the candidate. A new game type, recording, cast member or rig needs a reviewed build. Bills cannot download or execute code.
3. Give supporters an early Windows build after rights and release approval. Include changes, access instructions, known issues, checksums and a feedback route. Test with a clean install, upgrade and rollback. Recheck gamepad, small displays, jukebox stop, manual selection and accessibility captions.
4. Release the same verified revision publicly after fixing blockers. Archive the installer, matching bill, notices, QA evidence and changes. A broken bill can be withdrawn independently. Keep old downloadable builds available only where rights permit.

The private exhibit set, Hushbreakers playtest pack, music, voices, fonts, artwork, public contact and bundled notices require a distribution review before any external delivery, including patron previews. Song catalogue fiction provides no license evidence. No live Patreon connection, publication, payment collection or online presence is included.

## Later shared rooms

Keep stable place, machine and rules IDs across editions. Start with opt-in friends sharing a room, using an authoritative service for occupancy, machine reservations and the concert start timestamp. Let every client keep its own camera, captions, controls and comfort settings. Match on build and programme hash before sharing a game. Keep local scores separate from competitive results. Restore offline play if disconnected. Establish consent, blocking, reporting, moderation and data retention before public lobbies or chat. Keep billing identity outside the gameplay service.

## Interactive music review

Run hub_probe.gd as the external script of the packaged Windows player through the hidden desktop lane with ORISON_SHOWCASE_QA pointing to a fresh output directory. An empty alternate subdirectory requests a second visit with the other number. The probe accelerates positioning and seeks the listening stations near their ends. Both shows use the actual playback clock. Review the runtime contracts, shots, transitions and sound separately. A successful automated check cannot establish the aesthetic quality of a performance.

Pull Up a Chair uses the original score. The cuts follow the opening piano figure, the sung exchanges and the instrumental break. The 139.45 s truss-to-string transition leads the 139.48 s pluck. The floor returns at 145 s. Check listener position, gaze and contact from two floor positions. The title invitation gives the camera back to the listener.

Waiting for the Cloudburst uses the complete 30.8 s recording. Its shorter phrases motivate faster cuts. The live sky borrows the tour storm and the light on the musicians shifts from crimson to cyan and back. The first verse gives the floor to the player. The second half follows the brushes, bass, solo voice and final keys. The lead timing and trio arrangement are estimates from listening and frequency analysis of a stereo mix. They are not isolated vocal or instrument transcriptions. The stage uses the existing real-time camera, crisp frames and practical lights. No pre-rendered video or simulated film shutter is required.
