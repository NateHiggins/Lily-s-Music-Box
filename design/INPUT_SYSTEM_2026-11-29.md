# Unified input system: inventory, design and migration, 2026-11-29

Evidence class: **INERT**. This is an inventory of the player's inputs as the code stands on `main` at
`f40591b9d`, a design for one keyboard/mouse and controller input system with a remap menu, and a
migration plan. It is not acceptance. The prototype test it names writes its own receipt; this
document proves nothing at runtime.

Lily asked for a review of every intended player interaction and a unified controller and keyboard
input system that players can remap from a menu. The interaction contract is unchanged and governs
everything below: **RUL-013** (the cursor marks an operable part; click grabs, motion moves it within
its constraints, a second click releases) as written in `design/DIRECT_MANIPULATION_2026-10-12.md`,
**RUL-018** (directional input walks through an authorized doorway), tutorials on printed field
slips, held objects in the inventory, and **RUL-015** (no language model in the game). Nothing here
changes how any character acts.

Open choices that are hers are filed as rulings (section 10). Everything else is a first draft.

## 1. How input works today

There is no `[input]` section in `game/project.godot`. The autoload `GameBoot`
(`game/scripts/game_boot.gd:5-71`) registers every named action in code from five tables:
`ACTIONS` (one physical key each), `JOYPAD_ACTIONS` (one pad button each), `JOYPAD_AXES`,
`JOYPAD_EXTRA_BUTTONS` and `ACTIVITY_KEY_ACTIONS`. `game/scripts/props/plate_camera.gd:10` adds two
more actions lazily. Godot's built-in `ui_*` actions run the menus.

Keys are registered by `physical_keycode`, so they follow key position rather than layout. That is
right, and the new system keeps it.

Around that core, about thirty scripts read keys, mouse buttons or pad buttons directly. They ignore
`InputMap`, so a remap would never reach them. Section 3 lists them.

Look sensitivity, controller sensitivity, dead zone, response curve and invert-Y already persist in
`user://orison_settings.cfg` through `GameBoot.settings` and are edited in the title screen's
services sheet and the pause sheet. There is no binding screen.

## 2. Inventory of intended player interactions

Columns: the **action** id (the existing `InputMap` name where there is one), what the player does,
the current keyboard/mouse and controller bindings, and where it is handled. "—" means unbound.
"HARD" means the binding is a literal in the handler, outside `InputMap`.

### 2.1 Walking (world layer)

| Action | Player intent | Keyboard / mouse | Controller | Handled in |
|---|---|---|---|---|
| `move_forward` `move_back` `move_left` `move_right` | Walk; also walks through doorways (**RUL-018**) | W S A D | Left stick | `player_controller.gd` (`get_vector`), `door_passage_guide.gd` |
| (mouse look) / `look_left` `look_right` `look_up` `look_down` | Look | Mouse motion, HARD | Right stick | `player_controller.gd:546-605` (mouse), `:498-503` (stick) |
| `run` | Run | Shift | Left trigger | `player_controller.gd:1331` |
| `crouch` | Crouch toggle | C | L3 | `player_controller.gd:537` |
| `jump` | Jump; over an inspectable, enters the free-cursor close look instead | Space | Y | `player_controller.gd:549-558`, `:1401`, `:1456` |
| `interact` | The primary verb: grab a part, release it, use, sit, put down | Left click, HARD | A | `player_controller.gd:510`, `:582`, `:597`; `use_primary_interaction` `:1169` |
| `interact` (held) | Wind the clock spring | Left click held, HARD | A held | `clock_prop.gd:355` |
| `door_key` | Use the key in the keyhole under the reticle | K | D-pad up | `player_controller.gd:508`, `use_key_interaction` `:1185` |
| `lamp_toggle` | Carried service lamp on/off | L | LB, and X | `player_controller.gd:517` |
| `radio_toggle` | Carried radio power | R | RB | `player_controller.gd:519` |
| `teletype_read` | Raise or lower the service set / companion teletype to read | E | D-pad down | `service_set_carrier.gd:368`, `companion_world_carrier.gd:428` |
| `teletype_next` `teletype_previous` | Turn the paper; with Shift, browse reports | ] [ (Shift modifier HARD) | — | `service_set_carrier.gd:372-377`, `companion_world_carrier.gd:439-444` |
| `teletype_closer` `teletype_farther` | Bring the paper nearer or further | = - and wheel (wheel HARD) | — | `service_set_carrier.gd:352-361`, `companion_world_carrier.gd:435-438` |
| `teletype_service` | Service set function while reading | Y | — | `service_set_carrier.gd:364` |
| `companion_type` | Start typing to the companion while reading | Enter | A | `companion_world_carrier.gd:425` |
| `carried_case` | Open the carried case | Tab | — | `carried_case_view.gd:141` |
| `inspect_care` | Open the caretaker notebook at the care page | I | R3 | `caretaker_notebook.gd:112` |
| `pocket_ledger` | Open the pocket ledger | P | Back | `caretaker_notebook.gd:112` |
| `street_rock_kick` | Kick a street stone | G | B | `street_rock_play.gd:109` |
| `music_player` | Open the record library | M | — | `orison_v2_music_library.gd:267` |
| `plate_camera` | Raise the plate camera; pressed again, take the picture | O | — | `plate_camera.gd:96` |
| `plate_camera_lower` | Lower the camera unused | X | — | `plate_camera.gd:102` |
| `shot_capture` | Screenshot with pose file | F | — | `shot_capture.gd:186` |
| `capture_device_toggle` | Hide or show the carried device and paper | H | — | `shot_capture.gd:183` |
| `release_mouse` | Free the pointer | ` | — (pointer only) | `player_controller.gd:592` |
| `pause_services` | Pause and the services sheet | Escape | Start | `player_controller.gd:602`, `pause_services.gd:137` |

Dreams, including the dream parkour, use the walking layer unchanged: the parkour is `move_*`,
`run` and `jump`. No dream script reads input of its own except the developer tentacle key below.

### 2.2 Grabbed part (direct manipulation)

| Action | Player intent | Keyboard / mouse | Controller | Handled in |
|---|---|---|---|---|
| (grab motion) | Move the latched part within its constraints | Mouse motion, HARD | Right stick (`move(stick*450*dt)`) | `player_controller.gd:501`, `:587`, `:598`; `constrained_grab.gd` |
| (release) | Second primary press releases | Left click, HARD | A | `use_primary_interaction` `:1170` |
| (depth) | Push or pull a free part | Wheel, HARD | — | `player_controller.gd:559-563` |
| (rotate) | Hold to turn a free part instead of moving it | Right button held, HARD | — | `constrained_grab.gd:34-36` |
| (axis lock) | Lock motion or turn to the part's X, Y or Z | X Y Z, HARD | — | `constrained_grab.gd:37-42` |

### 2.3 Close look (inspecting, free cursor)

| Action | Player intent | Keyboard / mouse | Controller | Handled in |
|---|---|---|---|---|
| (cursor) | Point at a part on the held or inspected thing | Mouse, HARD | — (stick look is disabled while inspecting) | `player_controller.gd:498`, `:581-585` |
| (click) | Grab, operate or release under the cursor | Left click, HARD | A (polled `interact`) | `player_controller.gd:582-584` |
| (zoom) | Zoom about the cursor on a reading view | Wheel, HARD | — | `player_controller.gd:564-571` |
| (leave) | End the close look | Space, Escape, ` | Y, Start | `player_controller.gd:549-552`, `:576` |

### 2.4 Typing

| Context | Keyboard | Controller | Handled in |
|---|---|---|---|
| Companion teletype editor | A native `LineEdit` takes every key; Backspace pulses the rig; Escape closes | A submits (`companion_type`), B closes (`companion_cancel`). There is no way to type letters on a pad | `companion_session.gd:231-259` |
| Developer note (F6) | `LineEdit`; Escape closes | — | `developer_notes.gd:97-139` |
| Weather location (title) | `LineEdit` | — | `title_screen.gd` |

### 2.5 Panels (modal readers, activities, minigames)

| Panel | Keyboard / mouse | Controller | Handled in |
|---|---|---|---|
| Maintenance activity | `activity_adjust_left/right` (A/←, D/→), `activity_commit` (E, Space), wheel HARD, Escape via `ui_cancel` | D-pad left/right, A, B | `maintenance_activity_panel.gd:117-154` |
| Caretaker notebook | same activity actions; `ui_cancel` | same | `caretaker_notebook.gd:94-113` |
| Carried case | Left/right click HARD, R rotates HARD, Tab/Escape close | left stick, A (`interact`), Y (`case_turn`), d-pad via `ui_*` | `carried_case_view.gd:140-210` |
| Case dialogue | Number keys 1–9 choose, 0 is silence, HARD; mouse on buttons | Focus and A (`ui_accept`) on the choice buttons | `case_dialogue_panel.gd:394-406` |
| Songbook | Escape, 1–4, ←/→, ↑/↓, Enter, R, all HARD | — | `songbook_panel.gd:856-935` |
| Otis panel | `ui_up/down/accept/cancel`, left click | `ui_*` | `otis_panel.gd:202-250` |
| Bookshelf | Escape, Tab HARD; left click | — | `bookshelf_panel.gd:216-232` |
| Cookbook, dead letters, point ball | Escape HARD; left click | — | `cookbook_panel.gd:234`, `dead_letters_panel.gd:248`, `point_ball_panel.gd:204` |
| Darts | Escape, Enter HARD; left click | — | `darts_panel.gd:308-324` |
| Newspaper | Left click HARD, `ui_cancel` | B | `newspaper_panel.gd:396-465` |
| Pocket paper | Left click HARD, `carried_case`, `ui_cancel` | B | `pocket_paper_panel.gd:99-106` |
| Arcade cabinet | W A S D, Space, Shift, left click, Escape, E, all HARD by physical key | — | `arcade_panel.gd:84-118` |
| Record library | `music_player`, panel controls | — | `orison_v2_music_library.gd:266-313` |
| Phone (PhoneOS) | Arrows, Enter, Escape, Backspace, HARD | — | `phone_device.gd:162-175`, `phone_3d_viewer.gd:65-77` |
| Call interface | `ui_cancel` | B | `call_interface.gd:331` |
| Prologue stingers | `ui_accept` skips, `ui_cancel` | A, B | `prologue_tardi_stinger.gd:214-219`, `prologue_temporal_sky.gd:352-356` |

### 2.6 Menus

| Surface | Input | Handled in |
|---|---|---|
| Title screen | Mouse and `ui_*` focus navigation; `ui_cancel` backs out | `title_screen.gd:861` |
| Pause / services | Opened by `pause_services`; `ui_cancel` or `pause_services` closes; focus navigation | `pause_services.gd:136-140` |
| Idle detection | Any key, button, motion or stick movement counts as activity | `temporal_loop.gd:1265-1276` |
| Prompt glyph family | Last device used chooses keyboard, controller or touch prompts | `player_controller.gd:607-618` |
| Touch | On-screen buttons press the same named actions | `touch_controls.gd` |
| Controller confirm | The pinned engine has no pad event in `ui_accept`. The pause sheet gives each of its buttons a shortcut of the `interact` pad button, scoped to that button (`pause_services.gd:284-296`); other menus have no controller confirm | `pause_services.gd` |

### 2.7 Developer keys (dev only; never in the remap menu)

| Key | Function | Gate | Handled in |
|---|---|---|---|
| F1 `debug_panel` | Building debug panel | Debug launch | `building_debug.gd:995-1030` |
| F2 `intro` | Run the intro virus director | Debug panel | `building_debug.gd:1019` |
| V `noclip` | Noclip | `ORISON_DEVELOPER_OVERLAYS=1` | `player_controller.gd:532-536` |
| F6, F7 | Developer note, developer screenshot | `ORISON_DEV_NOTES` | `developer_notes.gd:11-12` |
| F8 | Free inspection camera (WASD/QE, Shift/Ctrl speed, wheel, `, F) | Debug or roof preview | `shot_capture.gd:141-180` |
| F8 | Tentacle debug toggle | Debug scene | `dream_tentacle_debug.gd:49` |
| F9 | Mystery playtest sheet | `ORISON_MYSTERY_PLAYTEST=1` | `mystery_playtest.gd:13`, `resident_conversations.gd:191` |
| Tab, Escape, P, H, PgUp, PgDn, arrows | Roof weather preview | Preview scene | `roof_weather_preview.gd:149-203` |
| Right drag, wheel | Dream ecology warehouse orbit | Debug scene | `dream_ecology_warehouse.gd:601-606` |
| Escape | Review controller pointer release | Review scene | `orison_v2_review_controller.gd:22` |

`shot_capture` (F) and `capture_device_toggle` (H) are mounted in every V2 run, not gated. Lily ruled
them developer tools (ruling **input_capture_keys_20261129**): hidden from the controls screen and,
from M2, only live with the developer switch.

## 3. Conflicts, gaps and hard-coded keys

### 3.1 Conflicts

| Id | Binding | Actions | When both are live | Severity |
|---|---|---|---|---|
| C1 | R | `radio_toggle` and the carried case's HARD rotate key | The radio is polled before the `call_locked` return (`player_controller.gd:519`), so with the case open R probably both turns the case and switches the radio. Not yet observed in a run. | Probable defect |
| C2 | R | `radio_toggle` and the songbook's HARD retake key | Same polling path | Probable defect |
| C3 | X | `plate_camera_lower` and grab axis X | Only if the camera can be raised during a close look | Possible |
| C4 | Y | `teletype_service` and grab axis Y | Only while reading and holding a free part | Possible |
| C5 | F8 | Inspection camera and tentacle debug | Developer only | Low |
| C6 | Pad A | `interact`, `companion_type`, `activity_commit`, `ui_accept` | Three call sites retire the polled press by hand (`companion_session.gd:242`, `pause_services.gd:110`, `retire_interact_press`) | Works; brittle |
| C7 | Pad X and LB | both `lamp_toggle` | Always | Wastes a button |
| C8 | Escape | `pause_services`, `ui_cancel`, `release_mouse`'s exit, and fourteen HARD Escape checks | Context | A remapped pause key would not close most panels |
| C9 | E | `teletype_read`, `activity_commit`, the arcade's HARD exit | Separated by `call_locked` today | Context; fine |
| C10 | Space | `jump` (and close look), `activity_commit` | Separated by `call_locked` | Context; fine |
| C11 | Tab | `carried_case`, the bookshelf's HARD Tab | Bookshelf is modal | Context; fine |

### 3.2 Controller gaps

A controller cannot: open the carried case, open the record library, page or move the teletype paper,
use the service set function, raise the plate camera, aim the cursor in a close look, push, pull,
turn or axis-lock a grabbed part, zoom a reading view, type a letter, play the songbook, use the phone
or play the arcade. Case dialogue works through focus.

### 3.3 Keyboard gaps

`interact` has no `InputMap` keyboard event; it is a literal left click in four places. Look has no
key binding. A player without a mouse cannot play.

### 3.4 Hard-coded handlers (migration list)

`player_controller.gd` (left click, wheel, mouse motion), `constrained_grab.gd` (right button, X Y Z),
`service_set_carrier.gd` and `companion_world_carrier.gd` (wheel, Shift modifier),
`carried_case_view.gd` (clicks, R), `case_dialogue_panel.gd` (1–9, 0), `songbook_panel.gd`,
`bookshelf_panel.gd`, `cookbook_panel.gd`, `dead_letters_panel.gd`, `point_ball_panel.gd`,
`darts_panel.gd`, `newspaper_panel.gd`, `pocket_paper_panel.gd`, `arcade_panel.gd`,
`maintenance_activity_panel.gd` (wheel), `phone_device.gd`, `phone_3d_viewer.gd`, `clock_prop.gd`
(held `interact`, already an action), and the developer files in 2.7 (which stay HARD by design).

## 4. One action vocabulary

The existing action ids stay. Renaming them would churn about thirty consumers and every touch
button for no player benefit. New ids are added only where a HARD binding has no name yet.

One registry, `game/scripts/input/input_actions.gd`, is the single list. For each action it holds:

- `id`: the `InputMap` name;
- `label`: the words in the remap menu (period plain: "Carried lamp", not "lamp_toggle");
- `layer`: which context owns it (section 6);
- `kbm` and `pad`: default bindings, as binding strings (section 7.2), up to two per device family;
- `remappable`: whether the menu may change it. False for developer keys and for rows whose
  handler is still HARD (they are shown, greyed, with "fixed for now");
- `dev`: developer only; never shown, never saved.

New ids proposed for the HARD gestures:

| New id | Replaces | Layer |
|---|---|---|
| `grab_depth_in` `grab_depth_out` | wheel in `player_controller.gd:559` | grabbed |
| `grab_turn_hold` | right button in `constrained_grab.gd:34` | grabbed |
| `grab_axis_x` `grab_axis_y` `grab_axis_z` | X Y Z in `constrained_grab.gd:39` | grabbed |
| `grab_axis_cycle` | (controller only) none → X → Y → Z | grabbed |
| `inspect_cursor_*` | (controller only) right stick moves the close-look cursor | inspecting |
| `inspect_zoom_in` `inspect_zoom_out` | wheel in `player_controller.gd:564` | inspecting |
| `teletype_browse_modifier` | Shift test in the two carriers | reading |
| `case_turn` (keyboard) | R in `carried_case_view.gd:189` | panel |
| `choice_1` … `choice_9`, `choice_silence` | 1–9, 0 in `case_dialogue_panel.gd:400` | panel |
| `type_strike` `type_backspace` `type_space` `type_return` `type_close` | (controller only) | typing |

The pointer stays the pointer. Mouse motion is not an action; it feeds look, grab motion and the
close-look cursor directly, as now. The controller's right stick is the equivalent and already feeds
look and grab motion through `look_*`.

## 5. Default bindings

Keyboard/mouse defaults are today's, so nothing a player has learned moves. The controller column
keeps every existing button and fills the gaps from section 3.2. Additions are marked +.

| Action | Keyboard / mouse | Controller |
|---|---|---|
| move | W A S D | Left stick |
| look | Mouse | Right stick |
| run | Shift | LT |
| crouch | C | L3 |
| jump / close look | Space | Y |
| interact (grab, release, use) | Left click; a key only if the player binds one (ruling **input_interact_key_20261129**) | A |
| door_key | K | D-pad up |
| lamp_toggle | L, until the lamp is always on (section 10) | LB, X, until then |
| radio_toggle | R | RB |
| teletype_read | E | D-pad down |
| teletype_next / previous | ] [ | + D-pad right / left while reading |
| teletype_closer / farther | = - , wheel | + RS up / down while reading and not grabbing |
| teletype_service | Y | + X while reading |
| companion_type | Enter | A while reading |
| carried_case | Tab | + D-pad left (when not reading) |
| inspect_care | I | R3 |
| pocket_ledger | P | Back |
| street_rock_kick | G | B |
| music_player | M | + D-pad right (when not reading) |
| plate_camera / lower | O / X | + RT / B while raised |
| shot_capture / device toggle | F / H, developer only | — |
| release_mouse | ` | — |
| pause_services | Escape | Start |
| grab depth in / out | Wheel | + D-pad up / down while grabbed |
| grab turn (hold) | Right button | + LT held while grabbed in a close look |
| grab axis X / Y / Z | X Y Z | + D-pad left/right cycles none → X → Y → Z |
| close-look cursor | Mouse | + Right stick (virtual cursor) |
| close-look zoom | Wheel | + RT / LT |
| leave close look | Space, Escape, ` | Y, B |
| activity adjust / commit | A D ← → / E Space | D-pad left/right / A |
| case turn | R | Y |
| dialogue choice | 1–9, 0 | Focus, A |

## 6. Context layers

Today the context is implied by flags scattered across scripts (`call_locked`, `inspecting()`,
`text_input_owner`, `reading`, `seated_interaction`, `get_tree().paused`). Each handler checks a
different subset, which is why C1, C2 and C6 exist. The design names the layers and lets one owner
answer "which layer is on top":

| Layer | On when | Live beneath it |
|---|---|---|
| `menu` | Title, pause, remap screen | nothing |
| `typing` | A text lease is held (`text_input_owner`) | nothing; every key is text except close |
| `panel` | A modal reader or activity holds `call_locked` | `switch` only if the panel allows it |
| `inspecting` | Close look with the free cursor | `switch` |
| `grabbed` | A part is latched | `world` movement, `switch` |
| `reading` | The teletype paper is raised | `world`, `switch` |
| `world` | Walking, including dreams and the dream parkour | `switch` |
| `switch` | The carried lamp and radio: "physical switches in the hand" (`player_controller.gd:514`) | — |
| `dev` | Developer keys, gated by environment | separate |

The owner is a small node, `InputContext`, under GameBoot. Panels push and pop their layer instead of
setting flags privately (the flags stay as they are during migration). An action fires only when its
layer is the top layer or is live beneath it. A layer above may **shadow** a binding below on
purpose (grabbed D-pad up is depth, not the door key); shadowing is declared in the registry and is
not a conflict.

Lily ruled (**input_switch_in_panels_20261129**) that the lamp becomes always on and the radio gets
an interface of its own. So the `switch` layer shrinks to the radio, and the radio's keys move into
that interface's layer when it is designed; C1 and C2 close then. Until then the layer stays as it is.

Conflict rule for the remap menu: two actions conflict when they share a binding and their layers can
be live at the same moment (same layer, or one live beneath the other) and neither declares a shadow
of the other.

## 7. Controller direct manipulation and typing

### 7.1 Grab, move within constraints, release

The **RUL-013** gesture maps one to one:

1. **Point.** In walking and reading, the reticle is the cursor, as now. In a close look the right
   stick moves a virtual cursor (the stick's rate through the same deadzone and curve settings,
   written with `Input.warp_mouse` so every pointer consumer stays unchanged). The part outline
   (`part_outline.gd`) marks the operable part exactly as for the mouse.
2. **Grab.** A latches the part. One press, not a hold: the latch is the contract.
3. **Move.** The right stick feeds `ConstrainedGrab.move` as mouse motion does today
   (`player_controller.gd:501`). The mechanism still clamps travel, so the stick can never move a part
   past its stops. Free parts add D-pad up/down depth, D-pad left/right axis cycle and LT held to turn.
4. **Release.** A again. B also releases, so the pad's "back out" button is never a trap.

The prompt slip and the field-slip tutorials name the controller glyph when the last device was a
controller (`_prompt_input_family`), so the printed tutorials need a pad version of their ASCII
illustrations (Bible §VIII.5.l). That is authored text; nothing generates it.

### 7.2 Typing on the teletype

A controller has no letters. The recommended design is diegetic: the companion teletype's own
keyboard (`companion_mechanism.gd` already animates its keys) becomes the picker. The left stick or
D-pad moves a highlight across the physical keys, A strikes the highlighted key (the rig's
`pulse_key` already plays it), X is backspace, Y is space, RT is the carriage return (submit) and B
closes. The `LineEdit` stays the text authority, so saving, drafts and the companion's authored
replies are unchanged.

The alternative is the platform's on-screen keyboard (Steam Deck or Windows), which Godot can request
through `DisplayServer.virtual_keyboard_show`. It is less work but breaks the period frame. Her call
(ruling **input_pad_typing_20261129**).

## 8. The remap schema

- **Where.** `user://input_bindings.json`. `user://` is the per-user Godot data folder under the
  user profile (`%APPDATA%\Godot\app_userdata\<project>` on Windows), never the repository. It sits
  beside `orison_settings.cfg`, which keeps the look settings.
- **What.** Only overrides of the defaults, so a later change to a default reaches every player who
  never touched that action:

```json
{
  "schema": "orison.input-bindings.v1",
  "registry_revision": 1,
  "bindings": {
    "lamp_toggle": {"kbm": ["key:T"]},
    "interact": {"pad": ["pad:right_shoulder"]}
  }
}
```

- **Binding strings.** `key:<name>` by physical key (`OS.get_keycode_string`, so `key:W`,
  `key:Shift`, `key:BracketRight`); `mouse:left|right|middle|wheel_up|wheel_down|x1|x2`;
  `pad:<button>` (`a b x y back guide start left_stick right_stick left_shoulder right_shoulder
  dpad_up dpad_down dpad_left dpad_right misc1`); `pad_axis:<axis><sign>` (`left_x- left_y+
  right_x- trigger_left+` …). Text, not engine integers, so the file survives engine renumbering and
  can be read.
- **Versioning.** `schema` names the format. `registry_revision` names the defaults the file was
  written against. On load: a different `schema` is refused and the defaults are used (the file is
  kept, never deleted). An unknown action, a non-remappable action, an unparseable binding or a
  developer action is dropped with a warning. A future `registry_revision` loads what it can.
- **Conflicts.** Detected by the rule in section 6. The menu refuses to save a conflict the player
  made. Conflicts already present in the defaults (the known list in the registry, today C1 and C2
  pending migration) are shown but do not block.
- **Reset.** Per action ("default") and for all ("reset all"). Reset all writes an empty `bindings`
  object, which is the same as no file.
- **Apply.** At boot, after GameBoot registers the defaults, the store applies the overrides to
  `InputMap`: for each overridden action it erases that device family's events and adds the new ones.
  The other family is untouched.

## 9. The remap menu

A **CONTROLS** button in the title screen's services sheet, under CONTROLLER LOOK, and later in the
pause sheet, opens one screen:

- two columns, KEYBOARD & MOUSE and CONTROLLER, rows grouped by layer under plain headings
  (Walking, Holding a part, Looking closely, Reading the paper, Panels, Typing);
- each row: the label, a button per binding slot, and a DEFAULT button;
- choosing a slot prints "press a key…" (or "press a button…"); the next key, mouse button, pad
  button or stick/trigger push past half travel is taken. Escape or five seconds cancels;
- a row that now conflicts says what it shares a binding with, in the row, at once;
- fixed rows (still HARD, or not remappable) are drawn quieter and say "fixed for now";
- footer: RESET ALL, SAVE, BACK. BACK discards; SAVE refuses while a new conflict stands and says why;
- the whole screen is navigable by focus with a controller, so a pad-only player can remap the pad.
  Confirm uses the pause sheet's pattern: each button carries the `interact` pad button as a
  shortcut scoped to itself. A single `ui_accept` pad event for every menu belongs to M4.

Developer keys never appear.

## 10. Rulings

Filed and answered by Lily on 2026-11-29 (her words, from the rulings widget):

| Id | Question | Her answer |
|---|---|---|
| **input_interact_key_20261129** | A key for the primary verb? | "Click only by default; the controls screen lets a player bind a key" |
| **input_pad_typing_20261129** | How does a controller type on the teletype? | "Use the teletype's own keys as a picker" (section 7.2 as drafted) |
| **input_switch_in_panels_20261129** | Lamp and radio inside modal panels | "change the lamp to always on, we need to design a radio interface so we can use it like an mp3 player" |
| **input_capture_keys_20261129** | Are F (screenshot) and H (hide device) player features? | "Developer tools: only with the developer switch, hidden from the controls screen" |
| **input_controller_layout_20261129** | The controller additions in section 5 | "Accept the drafted controller layout" |

What follows from them:

- `interact` keeps its click; the M1 migration makes it bindable to a key in the controls screen.
- The carried lamp stops being a switch: it is always on. `lamp_toggle` retires with that change,
  which frees L, LB and X. C7 goes away with it. The lamp change touches the lamp's light and
  power authority, so it is its own work, not part of the input migration.
- The radio needs an interface of its own (play, stop, next, previous, volume, like a portable
  player). Its controls are designed with that interface; until then `radio_toggle` stays on R and
  RB. C1 and C2 close when the radio's keys move into that interface's own layer.
- F and H are developer keys. The prototype already hides them from the controls screen; their
  handler is gated behind the developer switch in M2.

## 11. Migration plan

Each step is one PR, keeps every default as it is today, and has its own test that drives real input
events through `Input.parse_input_event`, not direct calls (the interaction tests' rule).

| Step | Change | Files |
|---|---|---|
| M0 (this PR) | Registry, remap store, remap menu, title button. Bindings of already-named actions become remappable. No handler changes. | `game/scripts/input/*`, `game_boot.gd` (apply after register), `title_screen.gd` |
| M1 (built, section 13) | `interact` gets `mouse:left` in `InputMap`; the four HARD left-click paths in `player_controller.gd` read the action. Wheel and right button become `grab_*` and `inspect_zoom_*`. X Y Z become `grab_axis_*`. | `player_controller.gd`, `constrained_grab.gd` |
| M2 (built, section 14) | `InputContext` layers; panels push and pop. The three hand-written retire-press fixes (C6) go. F and H only with the developer switch. | `game_boot.gd`, the panels in 2.5, `companion_session.gd`, `pause_services.gd` |
| M3 (built, section 16) | Controller close-look cursor and the grab additions from 7.1. | `player_controller.gd`, `constrained_grab.gd` |
| M4 (built, section 17) | Panel keys: Escape checks to `ui_cancel`; case turn, dialogue choices, songbook, bookshelf, darts, phone and arcade to named actions with pad defaults. | the files in 3.4 |
| M5 (built, section 19) | Teletype controller typing: the teletype's keys as a picker (ruling **input_pad_typing_20261129**). | `companion_session.gd`, `companion_mechanism.gd` |
| M6 (built, section 20) | Field-slip tutorials and prompt slips with controller glyphs; CONTROLS in the pause sheet. | tutorials, `pause_services.gd` |

After M1 and M4 the registry's `remappable` flags flip for the migrated rows, and the menu stops
showing them as fixed. GameBoot's five tables become views of the registry in M2; until then a test
holds the two equal.

## 12. Prototype (M0)

Built with this document:

- `game/scripts/input/input_actions.gd`: the registry (every action in section 2 that has an id,
  with layer, label, defaults, remappable and dev flags, and the known default conflicts);
- `game/scripts/input/input_bindings.gd`: binding strings, the versioned store, conflict detection,
  reset and apply;
- `game/scripts/ui/controls_remap_panel.gd`: the menu screen;
- the CONTROLS button in the title services sheet and the boot-time apply in `GameBoot`;
- `game/tests/input_bindings_test.gd` (`InputBindingsTest.tscn`), which drives the menu with real
  input events and writes its own `runtime_contract` receipt. Its scope is the store and the menu, not
  any gameplay handler.

## 13. Migration step M1 as built

The inventory in section 2 still describes `f40591b9d`. Step M1 changes these rows:

- `GameBoot.MOUSE_ACTIONS` registers the left click as `interact`, the wheel as `grab_depth_in` /
  `grab_depth_out` and `inspect_zoom_in` / `inspect_zoom_out`, and the right button as
  `grab_turn_hold`. `GameBoot.ACTIONS` registers X Y Z as `grab_axis_x` / `grab_axis_y` / `grab_axis_z`.
  Every default is the old literal, so nothing a player presses changes.
- `player_controller.gd` reads the actions in the four places of 2.2 and 2.3 (the world click, the
  close-look click, depth and zoom). `constrained_grab.gd` reads `grab_turn_hold` and the three axis
  actions. Mouse motion stays the pointer; it is not an action.
- **One press, one path.** A mouse button bound to `interact` is handled as an event, under the
  pointer's own gates (pointer captured, not released, not touch), as the literal click was.
  `PlayerController._input` retires that press from the polled path, so a click is never also the
  polled press (it would grab and let go in one frame) and a click a GUI control takes is no world
  press. A key the player binds to `interact` takes the polled path, as pad A does.
- A touch-emulated click is not `interact`: the registered event belongs to the real mouse device,
  and the test holds that, so a tap neither grabs nor retires the touch HUD's own press.
- **Clock.** The clock winds while `interact` is held (`clock_prop.gd:355`). With the click now in
  `InputMap`, holding the mouse button winds it as section 2.1 intends; before M1 only pad A held
  could, because the literal click never set the action.
- The registry drops `fixed` from `interact`'s keyboard and mouse side and from the keyboard and
  mouse side of the eight `grab_*` and `inspect_zoom_*` rows. Their controller side stays fixed until
  M3 gives them pad defaults. `registry_revision` is 2; an older file still loads, and a revision-1
  build reading a revision-2 file drops what it cannot bind, with a warning.
- `InputBindingsTest` gains the contract `m1_handlers_read_actions`. Real clicks and keys go through
  `Input.parse_input_event` into a production `PlayerController`: a click grabs a cabinet leaf once
  and a second click lets go, and a bound Q does the same through the polled path. The axis, turn,
  depth and zoom routing runs with remapped and default bindings against a stand-in free part and
  reading owner. A real free stock part is exercised by the existing benches with the default
  bindings (`grab_transform_stock_programme.gd`, whose axis keys now carry a physical keycode as a
  real keyboard's do).

## 14. Migration step M2 as built

- **One registry.** GameBoot's six binding tables are gone. `GameBoot._ready` registers every
  default each registry row names for a family that is not `fixed`, then applies the player's saved
  overrides as before. The one non-registry binding, controller B on the engine's `ui_cancel`, is
  `GameBoot.ENGINE_UI_EXTRAS`. `InputBindingsTest` keeps the six tables as they stood at `586138a18`,
  frozen in the test, and holds InputMap to them, so moving the list changed nothing a player
  presses. `resident_keys_test.gd` reads the registry instead of the old tables.
- **`InputContext`** (`game/scripts/input/input_context.gd`, owned by GameBoot as
  `GameBoot.input_context`) names the layer on top. It reads the layers from the state that already
  owns them, so no flag can drift from its layer:

  | Layer | Read from |
  |---|---|
  | `menu` | a holder (the pause sheet holds it while open) or a paused tree |
  | `typing` | the player's text lease |
  | `panel` | the player's protected lock, which every modal reader, activity, call and seat already sets |
  | `inspecting` | the close look |
  | `grabbed` | a latched part (`PlayerController.holding_part`) |
  | `reading` | the carried device's raised paper |
  | `world` | always |

  The panels therefore declare their layer through the lock they already take; none needed a
  second call. `hold` and `release` are there for any owner without such a flag. `live_layers`
  follows the table in section 6, and the test holds every answer it saw to one of the registry's
  `STACKS`.
- **A press belongs to the layer it went down in.** The context records the top layer after every
  node's `_process`, which is the layer the next frame's presses arrive in. `fresh(action)` is a just
  pressed action whose layer has not changed since. When an editor or a menu takes a press and
  closes on it, the top layer changed under the press, and the world's poll refuses it. That rule
  replaces the hand-written fixes of C6: `PlayerController.retire_interact_press`, its call in
  `companion_session.gd` and its call in `pause_services.gd` are gone. The companion editor still
  releases the held action, so a held A does not wind a clock behind the console.
- M1's rule for a mouse-borne `interact` stays as the player's own (`_pointer_press_frame`): one
  device, one path. It is not a C6 fix.
- The carried lamp and radio poll `pressed(action, "switch")`, which is the old "not while typing"
  test written as a layer, plus press ownership.
- **C6 closes.** `companion_type` declares that it shadows `interact`; the registry no longer lists
  their shared A as a known conflict. Registry revision 3.
- **F and H** answer only with the developer switch, `GameBoot.developer_keys_enabled()`: a debug
  launch or `ORISON_DEVELOPER_OVERLAYS=1`, the F8 inspection camera's gate (ruling
  **input_capture_keys_20261129**). `ShotCapture.capture()` stays callable by tools.
- What M2 does not do: the gates in the player's poll (`call_locked`, `seated_interaction`,
  `inspecting()`) are unchanged, and the panels' own Escape and literal keys wait for M4. C1 and C2
  close with the radio's own interface.
- **Test.** `InputBindingsTest` gains the contract `m2_input_context`. Real events go through
  `Input.parse_input_event` into a production `PlayerController` in front of a cabinet leaf:
  - controller A grabs the leaf and lets go;
  - A that submits a stand-in editor, closing its lease in `_input` as the companion's does, does
    not also grab the leaf, and the next A does;
  - L does nothing while typing, and works beneath a panel and in the world;
  - A on the open pause sheet closes it and does not grab;
  - F and H do nothing in a player's run and answer in a debug launch.

## 15. The carried lamp, always on awake

Lily's rulings **input_switch_in_panels_20261129** ("change the lamp to always on") and
**lamp_always_on_dreams_20261129** ("Always on while awake; in dreams the flashlight keeps its switch
on the same key and buttons (Bible stands)"), work order w6214b29e9de6:

- `PlayerController.lamp_switch_live` is off for a waking body. While it is off, the poll ignores
  `lamp_toggle` and `set_lamp_enabled(false)` keeps the lamp lit, so no key, button, lever, script or
  saved dark lamp can put it out. The lamp's light, power, optical and shadow owners are unchanged.
- The dream maze turns the switch on for its own body, so the Bible's dream decision (light shows the
  route and gives the Tenant a target; darkness breaks its sight) keeps L, LB and X. Nothing else
  turns it on except the roof weather preview, a development view that keeps the beam out of frame,
  and the lamp diagnostics that measure the switch.
- The service set's lamp knob does not move while awake. The touch HUD loses its LAMP button; touch
  controls exist only in the waking world. The `lamp_toggle` row is relabelled "Flashlight (in
  dreams)" and stays remappable. Registry revision 4. Section 5's L, LB and X are free while awake
  only; a waking action bound there would share them with the dream's switch.
- The companion's authored line **m_sky_1** names a witness "on the roof with the lamp off", which can
  no longer happen while awake. Nothing reads that witness today (it has no owner in
  `companion_witness.gd`), so no live line is lost. The line is Lily's to re-word or retire.
- `InputBindingsTest` gains the contract `lamp_always_on_awake`, which uses real L, LB and X events:
  - awake, the lamp stays lit, and `set_lamp_enabled(false)` is refused;
  - on a dream body the three switch it;
  - the touch HUD has no lamp button.

  The M2 switch-layer checks now run on a dream body.

## 16. Migration step M3 as built

The controller now does in a close look and on a held part what the mouse does (section 7.1):

- **Cursor.** In a close look the right stick (the `look_*` actions) moves the cursor, through
  the controller look deadzone, curve and sensitivity settings, at 0.85 screen heights a second at
  full stick. The cursor is the player's own (`PlayerController.close_look_cursor()`), not only the
  OS pointer. It starts where the pointer last was: the centre the close look opened on, or the
  mouse's last position. A moved mouse takes it back.
  - **Deviation from section 7.1.** Section 7.1 proposed writing the stick into the OS pointer with
    `warp_mouse`. That pointer does not move headless or on the hidden desktop the windowed runs
    use, which is why the hand tests' mouse aims fail on this machine. So the five readers of the
    pointer now ask the player: the reticle mark, the zoom pivot, `ConstrainedGrab.find_target`,
    and the service set hand's two rays. The OS pointer is still warped to the cursor for the eye.
- **Zoom.** RT zooms the reading view in and LT zooms it out, by trigger strength, at 12 wheel
  notches a second.
- **A held part.**
  - The stick moves it, as it already did outside a close look.
  - D-pad up and down push it away and draw it near.
  - D-pad right and left cycle the axis lock: none, width, height, depth.
  - LT held turns it. It never zooms while a part is held.
  - B lets go of any held part.
  - With nothing held, B leaves the close look.
- **New actions** `grab_axis_next`, `grab_axis_previous`, `grab_release` and `inspect_leave` have
  controller defaults only. The eight grab and zoom rows lose `fixed` and gain controller defaults,
  so `fixed` is left only on the case's R and the companion's cancel key (M4). Registry revision 5.
- **Shadows.** A held part's buttons shadow what the same buttons mean beneath it, and the
  registry declares each shadow:
  - D-pad up shadows the key, and D-pad down shadows raising the paper;
  - LT shadows running;
  - B shadows the stone kick and leaving the close look.

  The code agrees. The key's poll and both carriers' paper raise stand aside for a press the grab
  took (`PlayerController.grab_gesture_owns`), and the stone kick is not available while a part is
  held.
- **Not in M3.** The prompt slip and the field-slip tutorials' controller glyphs belong to M6.
  Section 5's controller additions for the carried case, the record library, the plate camera, the
  paper's page turns and the service set function belong to M4.
- **Test.** `InputBindingsTest` gains the contract `m3_controller_close_look`. Real pad events go
  through `Input.parse_input_event` into a production `PlayerController` in a close look, against
  the stand-in free part and reading owner. It covers:
  - the stick moving the cursor, and the mouse taking it back;
  - RT and LT zoom;
  - the stick moving a held part;
  - D-pad depth, and the lock cycle;
  - LT turning without zooming;
  - B releasing the part, then B leaving the close look.

## 17. Migration step M4 as built

The panels' literal keys are now named actions, so a player can rebind them and a controller can
reach them:

- **Closing.** Every panel that checked Escape by key code now reads the engine's `ui_cancel`:
  the bookshelf, cookbook, dead letters, point ball, darts, songbook, arcade and phone. GameBoot
  already gives `ui_cancel` controller B, so B closes each of them. `ui_cancel` is not a registry
  row, so it is not remappable. Moving in a panel's list reads `ui_up`, `ui_down`, `ui_left` and
  `ui_right`, which carry the arrows, the D-pad and the left stick.
- **New panel rows** (registry revision 6):
  - `panel_confirm`: Enter and keypad Enter, controller A. Used by the songbook, darts, phone and
    case dialogue.
  - `choice_1` to `choice_9`: the number keys, for the case dialogue and the songbook's menus.
  - `choice_silence`: 0, the dialogue's reply with no words.
  - `songbook_recover`: R, controller Y.
  - `bookshelf_order`: Tab, controller Y.
  - `phone_erase`: Backspace, controller Y.
  - The arcade cabinet's own `arcade_forward`, `arcade_back`, `arcade_left`, `arcade_right`
    (W S A D and the left stick), `arcade_fire` (left click, RT), `arcade_jump` (Space, A),
    `arcade_run` (Shift, LT) and `arcade_use` (E, Y). The cabinet keeps its own rows because the
    player standing at it keeps Orison's walking bindings. The right stick looks, as the mouse does.
- **The case.** `case_turn` loses `fixed`; its R and its right button are both bindings now, and
  the controller's Y is unchanged. `fixed` is left only on the companion editor's Escape (M5).
- **Panel-scoped conflicts.** The panel layer holds every panel, but only one is open at a time.
  Each panel row now names its panels (`panels`), and two panel rows conflict only when they share
  one, or when either names none. So the arcade's W is no conflict with anything, but putting answer
  1 on A conflicts with Confirm in the dialogue. Controller X and the shoulders are kept off panel
  rows: the switches in the hand hear them beneath every panel.
- **Known conflict C2** (the songbook's R and the radio) is now listed beside C1. Both close with
  the radio's own interface (ruling **radio_player_form_20261129**, filed 2026-11-29).
- **Controller answers in the dialogue.** The pinned engine's `ui_accept` has no controller event,
  so the dialogue presses its focused reply on `panel_confirm` from a controller. Enter still reaches
  the focused button as `ui_accept` first, so a key press is not counted twice.
- **Physical keys.** The registry binds physical keys, as every other row does. Six tests that built
  key events with a logical key code alone now also set the physical one; a real keyboard sends both.
- **Left as they are.**
  - Pointer clicks on a panel's own surface (the newspaper, pocket paper, bookshelf, darts board,
    dead letters, point ball) are positions, not verbs.
  - The maintenance panel's wheel adjusts like its mouse motion.
  - The standalone 3D phone viewer (`phone_3d_viewer.gd`) is a development scene.
  - The phone still types any other key as its character.
- **Not in M4.**
  - The songbook's numbered menus have no controller default yet. A pad player can confirm, page,
    recover and go back, but not pick a numbered line.
  - The printed key names in panel hints ("TAB", "WASD", "ESC") belong to M6's prompts.
  - Section 5's controller additions outside panels belong to a step of their own, M4b, after this
    one: the carried case and record library on the D-pad, the plate camera on RT and B, and the
    paper's page turns, distance and service function. They declare shadows between the reading,
    grabbed and world layers that need their own test.
- **Test.** `InputBindingsTest` gains the contract `m4_panel_keys`:
  - a source scan finds no literal key in the ten migrated panel scripts;
  - the registry's only fixed row is the editor's Escape;
  - real key and pad events go through the production handlers of the bookshelf, darts, case
    dialogue, carried case, songbook, arcade and phone, with their effects stubbed. The events
    include a rebound key in three of them.

## 18. Migration step M4b as built

Section 5's controller additions outside the panels (registry revision 7):

- **Walking.** D-pad left opens the carried case and D-pad right the record library. RT raises
  the plate camera and takes the picture. B lowers a raised camera, so a stone cannot be kicked while
  the camera is up (`plate_camera_lower` shadows `street_rock_kick`). The camera now listens to
  controller events as well as keys, and stands aside in a close look or with a part held.
- **The raised paper.**
  - D-pad right and left turn its pages. While the paper is raised they shadow the library and
    the case, which stand aside for a controller press. A controller page turn needs the paper
    raised; the keyboard's `[` and `]` still turn pages with the paper down, as before.
  - The right stick's up and down bring the paper near and far, at 0.12 m a second at full stick
    (a wheel notch is 0.012 m). They do not tilt the view while the paper is up. Left and right
    still turn the head.
  - X works the service set. It shadows the dream flashlight's X, and the flashlight's switch
    stands aside for that press.
- **Shadows** added: `teletype_next` over `music_player`, `teletype_previous` over
  `carried_case`, `teletype_closer` and `teletype_farther` over `look_up` and `look_down`,
  `teletype_service` over `lamp_toggle`, `grab_axis_next` and `grab_axis_previous` over the same
  D-pad rows, and `grab_release` over `plate_camera_lower`.
- **Pins.** M4 changed seven panel scripts that the bass rig fixture pins
  (`bass_current_rig_sources.json`). It merged without a re-seal. This step re-seals those seven,
  and the two it changes itself, and nothing else.
- **Test.** `InputBindingsTest` gains the contract `m4b_world_controller`:
  - the defaults are registered;
  - a production `PlayerController` with a stand-in carried device moves the paper and not the
    view on the stick while reading, and the view again with the paper down;
  - RT, RT and B on the plate camera, with its effects stubbed;
  - D-pad left opening the case, standing aside under the raised paper, while Tab still opens it.

## 19. Migration step M5 as built

A controller types on the companion teletype's own keys (ruling **input_pad_typing_20261129**,
section 7.2), with the `LineEdit` still the text authority:

- **The picker.**
  - The D-pad or left stick moves a mark across the 43 physical keys. It moves to the nearest key in
    that direction on the real key plate, preferring keys straight along it, and stops at the edge.
  - The marked key's legend is lit amber.
  - The first press marks the home key G.
- **Striking.** A strikes the marked key: a letter types in lower case, a digit or mark as itself,
  and the plate's SPACE, BACKSPACE and ENTER keys space, erase and send.
  - X erases, Y spaces and RT sends.
  - B, or the keyboard's Escape, stops typing.
  - Each stroke goes through the same draft and key pulse as a typed key, so the rig's key
    goes down.
- **New rows** (typing layer, controller only; revision 8):
  - `type_pick_left`, `type_pick_right`, `type_pick_up` and `type_pick_down`: the D-pad and the left
    stick;
  - `type_strike`, `type_erase`, `type_space` and `type_send`.

  The keyboard types its letters directly, as before.
- **`companion_cancel`** gains its keyboard Escape and loses `fixed`. No row is fixed now. While
  typing, controller A no longer sends the line: it strikes, and RT sends.
- **Pins.** `companion_mechanism.gd` and `companion_session.gd` are re-sealed in the bass rig
  fixture.
- **Test.** `InputBindingsTest` gains the contract `m5_pad_typing`:
  - the production mechanism's key walk over the real key plate data (G to H, F, T and B; Q at the
    edge; 5 down to the space bar), and the lit legend;
  - real pad events through the production `CompanionSession` input against a stand-in rig carrier:
    the first A marks G, then D-pad and stick moves, A strikes, Y spaces, X erases and RT sends.
  - It does not drive the real carrier's opening keyboard; the companion benches cover that.
- **Benches.** `CompanionSessionBench` and `CompanionSessionWorldTest` sent the typed line with
  controller A; they now send with RT (`send_pad`). A still opens the keyboard from the raised paper.

## 20. Migration step M6 as built

- **Words from the bindings.** `InputContext.words(action, family)` gives the words a hint or
  prompt prints for a control.
  - While the action keeps its default binding, it prints what the game always printed: ESC,
    CLICK, A, K, ENTER, TAB and the like.
  - Once the player rebinds it, it prints the new key or button.
  - `InputContext.say(action)` uses the family the player last pressed: keyboard and mouse, or
    controller.
  - On the defaults every printed string is unchanged, byte for byte.
- **Where.**
  - The world prompt's carrier: interact, and the key's `[K]` / `[D-PAD UP]`.
  - The ESC, ENTER, TAB and arrow words in the bookshelf, darts, dead letters, point ball,
    songbook, Otis and newspaper panels.
  - The arcade and maintenance hints, which also gain a controller wording: the arcade's
    "left stick move · right stick look · RT fire · A jump · Y interact · B step away".
  - The typeset newspaper page's own "ESC closes the paper" is printed matter and is left as it is.
- **Field-slip tutorials.** The handheld field notes (`data/field_notes.json`, Bible §VIII.5.l)
  never explain how to operate anything; the cursor does that. They name no key, so they need no
  controller version. Section 7.1's note about pad illustrations has nothing to change.
- **CONTROLS in the pause sheet.** A CONTROLS button above APPLY AND RETURN opens the remap screen
  over the paused sheet. It takes the sheet's controller-A shortcut. While the screen is open, the
  sheet ignores Escape and B, so they reach the remap screen. Leaving it returns focus to CONTROLS.
- **Pins.** The eight changed panel scripts are re-sealed in the bass rig fixture.
- **Test.** `InputBindingsTest` gains the contract `m6_words_and_pause_controls`:
  - default words, prompts and hints are unchanged;
  - a rebound interact, Set it and arcade use print their new key and button;
  - hints say B after a controller press and ESC after a key;
  - controller A on the production pause sheet's CONTROLS opens the remap screen, and leaving it
    returns to the button.

## 21. The service set's wireless as built

Lily ruled (**radio_player_form_20261129**) for knobs on the service set itself: power, a selector
that steps through the records unlocked in the record library, play/stop and volume. The player
holds the set up and turns the knobs in the close look; on a controller the D-pad steps and A
plays. R still switches power. Work order **w34bf4c941b73**.

- **The knobs.** Three more of the companion's own phenolic feed knobs, at 0.55 scale (about 11 mm
  across), sit on the brow: RECORD at the port end beside the capacitor, PLAY between the capacitor
  and the date register, VOLUME at the starboard end beside the date. Lily placed them there
  (**radio_knob_placement_20261130**); they first sat on the starboard side. Label3D legends sit
  above them and a brass index turns with each. The stock is the feed knob's (its UVs, PBR and
  mipmaps are already accepted), so no new surface or generated texture is involved. The existing
  radio switch stays the power control.
- **Direct manipulation (RUL-013).** The knobs join `ServiceSetHand`, so the ordinary player hand
  grabs them: the cursor marks the knob, a primary click grabs it, mouse motion turns it, the next
  click releases it.
  - The selector has one detent per record, twelve to a turn, and stops at the first and last
    record. Released, it settles into the nearest detent.
  - The play knob has two stops: turned past halfway it plays, turned back it stops.
  - The volume knob turns through three quarters of a turn and stays where it is released.
- **What plays.** `service_set_wireless.gd` owns the knobs' state and the set's speaker. It is a
  preload, not a new global class.
  - Playing asks the record library for the selected record, exactly as the library's list does.
    The house broadcast (`OrisonV2Broadcast`) stays the one station: every switched-on set,
    including this one, plays the requested record from its first bar.
  - The set's speaker joins the station on the Broadcast bus. It counts as a listener, so
    residents talk about their favourite when the player plays it.
  - Stop takes the speaker off the air. Power off silences it. Power on with the knob at play
    rejoins the live station without a new request.
  - The paper's footer shows a WIRELESS line while the set is powered: the selector's position,
    the record's title, PLAYING or STOPPED, and the volume from 0 to 10.
  - On the brow the knobs face the reader in the close look. They are small, so the footer also
    shows each turn.
- **Controller.** Three rows in the `inspecting` layer, live only in the close look at the set:
  - `radio_select_next` on D-pad right and `radio_select_previous` on D-pad left step the selector,
    and the knob turns with them. In that close look the D-pad no longer turns the paper's page.
  - `radio_play` on A plays or stops when the cursor rests on no part. On a part, A grabs it as
    before, and B lets go.
  - A held part's D-pad lock cycle (`grab_axis_next` and `grab_axis_previous`) shadows the
    selector beneath it.
  - The rows have no keyboard default, because the mouse turns the knobs. The controls screen
    lists them under LOOKING CLOSELY, and they can be bound like any row. Registry revision 9.
- **R and the conflicts.** `radio_toggle` stays on R and RB in the `switch` layer by the ruling.
  C1 and C2 therefore remain. They were expected to close when the radio's keys moved into an
  interface of their own, but power stayed on R. Closing them now needs the switch to yield to an
  open panel that uses R. That is a separate change.
- **Test.** `ServiceSetWirelessTest` is a windowed run on a detached input viewport with the
  production companion carrier, hand, player, record library and broadcast.
  - Real clicks grab each knob, real mouse motion turns it, and the next click releases it: the
    selector through its detents to its last record and back, play to its stop, volume down.
  - Real pad D-pad, A and B events, and the real R key.
  - It writes `service_set_wireless_runtime_contract.json` (schema 2, runtime_contract).
  - Audio is checked as the speaker's stream and broadcast state, not heard.
- `InputBindingsTest` gains the contract `wireless_rows`: the rows, GameBoot registering them, the
  shadows, R kept and the revision.
