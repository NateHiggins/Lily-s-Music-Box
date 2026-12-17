# Orison · Private Preview 126

[Visual walkthrough](C:/ov/reports/orison_showcase/qa/v4/checks126a/walkthrough.html) · [Windows package inventory](C:/ov/reports/orison_showcase/qa/v4/checks126a/package.json)

[Windows installer](C:/ov/releases/Orison-V4/Setup-126a/Please-Stay-on-the-Line-V4-Setup.exe) · 2,678,194,316 bytes

SHA-256 `5230D283E6E199A39E72477E8E1825B2C2DECCC247EC9F17A8EFA0A71536AA99`

The 11,576 package members match Preview 124 except for the apartment and dressing room scripts. The other staged files compare byte for byte. No new artwork, audio or network feature was added.

## A controller could enter My look and get stuck

The same test script ran against both Windows packages. [Preview 124](C:/ov/reports/orison_showcase/qa/v4/windows124kCloset/runtime_contract.json) passed menu entry but ignored height, turn and Back. [Preview 126](C:/ov/reports/orison_showcase/qa/v4/windows126bCloset/runtime_contract.json) passed 15 checks. The D-pad changes rows and options. The shoulder buttons turn the model. B discards a preview and A saves an unlocked look. The trial previewed Tall, cancelled, then saved Short. The saved height index was 3. Keyboard input reopened the saved look and switched the instructions.

[Controller preview](C:/ov/reports/orison_showcase/qa/v4/windows126bCloset/preview.jpg) · [Keyboard after saving](C:/ov/reports/orison_showcase/qa/v4/windows126bCloset/keyboard.jpg)

The earlier immediate-input probes on 124 and 126 fired before the first stable title frame. Both missed the initial selection. The matched runs wait for a rendered frame and 650 milliseconds before input. They do not prove that input during the opening transition is retained. The buttons are synthetic. Physical controller testing is still required.

## Six rooms

The [six-call replay](C:/ov/reports/orison_showcase/qa/v4/windows124hGallery/runtime_contract.json) ran 115 checks over staged Preview 124 with the new apartment script. That script matches the packaged 126 copy by SHA-256. The room captures show the new prints in all six rooms and the retained 4B display. The 24 pictures come from the existing press archive. They are personal clippings, separate from the purchasable issues.

| Resident | Pair above the bed | Pair over the washstand |
| --- | --- | --- |
| Mina | Pen and oath in the rain | Nave and a silent crowd |
| Peter | Ticker and plaza | Airship and hats on a wire |
| Juno | Night switchboard and radio operators | Lightning and lanterns |
| Cal | Rowboat and boardwalk | Stadium and soda fountain |
| Omar | Hand deliveries and ice cutting | Frozen pipes and lamplight |
| Mae | Camera in the marsh and mountains | Windows and fire escapes |

## Clean install on the development PC

The [installer check](C:/ov/reports/orison_showcase/qa/v4/checks126a/fresh-install.json) verified five fixture files, the registry entry, shortcut and 15 client files. [Independent file verification](C:/ov/reports/orison_showcase/qa/v4/checks126a/standalone-check.json) matched the installer and installed client and found no extra files. The same verifier rejected the [staging folder with host tools](C:/ov/reports/orison_showcase/qa/v4/checks126a/with-host-check.json) and a [folder without the client](C:/ov/reports/orison_showcase/qa/v4/checks126a/wrong-location-check.json). The [observer kit](C:/ov/reports/orison_showcase/qa/v4/checks126a/observer/START-HERE.md) is ready for a second PC.

The [ordinary entry test](C:/ov/reports/orison_showcase/qa/v4/checks126a/normal-launch/result.json) launched the installed executable in its own folder on the hidden desktop. It used empty disposable profile directories, no script override, no Orison test environment, Windows directories only on PATH, a frame-count exit and opt-in local logging. The title was ready in 50.284 seconds. No saved cases or network mode were active. The game exited normally. The [native dependency inventory](C:/ov/reports/orison_showcase/qa/v4/checks126a/native-imports.json) covers direct and delayed imports only. This test does not isolate the operating system, disable network hardware, click a shortcut or establish performance on a clean second machine. The driver still logged 28 OpVectorExtractDynamic messages.

The installed package passed 26 recovery, 23 cash, 20 profile and 17 newspaper checks. The [scene scan](C:/ov/reports/orison_showcase/qa/v4/windows126pLinks/dependencies.json) found no unresolved links among 3,941 checks across 436 scenes.

## Qualification

The [previous build review](RELEASE_124a.md) covers the wallet fixes, July timings and remaining rights questions. The full route and concert results still need verification for 126. No independent playtest, physical controller, second PC, commercial rights clearance or distribution approval is implied.
