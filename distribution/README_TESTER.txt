PLEASE STAY ON THE LINE — {{BUILD_KIND}} {{BUILD_NUMBER}}
Version {{VERSION}} · commit {{SHORT_SHA}} · not for redistribution

INSTALL
Unzip the whole folder. Keep PleaseRemainOnTheLine.pck and
orison_hose_math.windows.x86_64.dll beside PleaseRemainOnTheLine.exe.
Run the EXE from that folder.
(The files keep the game's earlier working name on purpose.)

WINDOWS WARNING
This private test build is not code-signed. Windows SmartScreen may warn because
the file has no established reputation. Continue only because you trust the
person who gave you this exact build. The accompanying .sha256 file lets you
verify that your ZIP is byte-for-byte the issued artifact.

WHAT THIS BUILD IS
Queens, 1928. You wake in flat 4B of the Orison, an apartment house above the
Harukiya bar, on 10 November 1928. The opening teaches the flat with your own
hands, introduces Vantry, the radio, lamp and printer who keeps you company,
and ends at the title.
{{CAMPAIGN_SCOPE}}
This is an unfinished build: expect rough edges, missing polish and long loads.

INPUT
Keyboard/mouse and controller are supported. The cursor shows when something
can be handled: click to grab it, move the mouse to work it within its range,
and click again to let go. Escape (Menu on a controller) opens Building
Services, which holds controls, sensitivity, invert-Y, dead zone and the
other settings; they are also on the title screen. Please report the exact
controller model and the last action that worked if you get stuck.

CONTENT NOTE — READ BEFORE PLAY
The story concerns the player character's own murder. The build contains death,
dark and distorted versions of familiar rooms, dream sequences, being pursued,
a sleep-disorder depiction and a 1928-29 setting, including Prohibition-era
drinking at the bar. Where sleep takes the player, it comes as
gradual involuntary sleep onset; the diagnosis is not named in the game, and project materials
identify the depiction as narcolepsy. Sudden-onset profiles are not enabled
and have not received playable human review.

YOUR COMPUTER'S DATE
The opening reads your computer's local date and time once, to choose where in
the game's year you arrive. It is used only inside the game and is not sent
anywhere.

MICROPHONE — READ BEFORE PLAY
The optional Songbook at the bar can open your microphone and save a vocal
recording locally. Nothing uploads that recording. Before the first mic check,
the Songbook explains this and offers NOT THIS TIME; that choice performs the
song without opening or recording the microphone. Windows may not provide a
separate per-app permission prompt for this desktop build.

WEATHER AND NETWORK
Network weather is off by default, so weather makes no internet request and the
authored Queens conditions remain the fallback. If you enable FETCH LIVE
WEATHER, the game sends fixed Queens coordinates to Open-Meteo. If your Windows
environment supplies an OpenWeatherMap API key, the game sends the Queens
request and key to OpenWeatherMap. If you also enable local weather, the game
sends the city or postal text you enter to Open-Meteo for lookup and requests a
forecast for the resulting coordinates. The weather provider receives connection
information such as your IP address. The game contains no analytics or crash
uploader currently known to us.

LOCAL FILES
Settings, saves, screenshots and optional Songbook vocals live under Godot's
user-data folder named {{USER_DATA_FOLDER}}. Removing the unzipped game does
not automatically remove that user data. Ask for platform-specific removal
instructions before deleting anything you want to keep.

REPORT A PROBLEM
Include {{BUILD_KIND}} {{BUILD_NUMBER}}, version {{VERSION}}, commit
{{SHORT_SHA}}, operating system, CPU/GPU/RAM, input device, where you were in
the game, what you expected, what happened, and whether it repeats. Do not
attach a log, recording or screenshot containing personal information without
reviewing it and explicitly consenting to share it.
