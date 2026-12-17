# Please Stay on the Line · First 30 minutes

## Give the player only this paragraph

Please play for half an hour as if you just got the game. Go wherever you like. You can stop at any time. Tell me when something surprises you, when you feel lost or when you think the game did something you did not ask for. You can play quietly if you prefer.

## For the observer

Use a private local Windows account with no previous play history. Leave the optional rehearsal host unchecked. Keep the player away from walkthroughs, release notes and test evidence. Never clear an existing player's data. Run one first-time player on keys and mouse and another on a physical controller. Repeat on a second PC. Use the actual installed shortcut at least once.

Record build hash, display size, input device, time to first picture, time to usable controls and any unresponsive period. Start the 30 minutes at usable controls. Ask permission before observing or collecting a local log. For a consenting instrumented run, append `-- --play-log` to the game launch arguments. No network account is needed for solo play. Keep observations anonymous.

Write down the minute, what the player expected, what happened, what they tried next and whether they recovered. Mark any hint the observer gave. Allow a minute of confusion before offering help unless the player asks to stop. A restart or a hint is useful evidence.

Watch for choices at arrival, the first street landing, a shop or resident interaction, a game or performance, recognition of the different currencies and finding home. Leave these goals unspoken. If an activity is never attempted, record it as unseen. After the session ask what they would do next, what they thought they had earned, what they expected to keep and where they would go to spend it. Reopen the game together and compare with their prediction.

## Local evidence

With logging enabled, quit normally and preserve first_visit.json and visit_log.json from the isolated profile before launching again. The first file samples state changes at most four times per second after readiness, up to 256 changes or 30 minutes. It records elapsed time, area, intro index, mode and progress counts. An initial balance may be restored. A location alone does not prove the player understood it. The frame log covers performance and may include loading. A crash can prevent both files from being written. Neither is a transcript or a substitute for the player's feedback.

Run `python distribution/showcase/summarize_first_visit.py --kind observed FOLDER` on the two saved logs. Pass additional folders in visit order if needed. Use `--kind scripted` separately for automation. The summary excludes folder names and separates the story purse, pocket pennies and tickets. Compare changes with the player's description of what they earned. Time of last change only marks an observation. Keep a separate session clock.

Treat a crash, lost save or blocked route as a release blocker. Prioritize the earliest repeated confusion, then single-player friction and cosmetic issues. Reproduce each defect on a copy of the affected profile and repeat the blind test with a fresh player after the fix.
