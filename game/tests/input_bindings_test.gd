extends Node
## The controls registry, the per-user remap file and the controls screen
## (design/INPUT_SYSTEM_2026-11-29.md, prototype M0), and migration step M1:
## the player's click, wheel, right button and X Y Z read named actions. The
## screen and the M1 handlers are driven by real input events through
## Input.parse_input_event: focus, accept, the captured key or pad button,
## Escape, SAVE; a click on a cabinet leaf, a remapped interact key, remapped
## axis, turn, depth and zoom bindings on the production PlayerController.

const Actions := preload("res://scripts/input/input_actions.gd")
const Bindings := preload("res://scripts/input/input_bindings.gd")
const RemapPanel := preload("res://scripts/ui/controls_remap_panel.gd")
const PlateCamera := preload("res://scripts/props/plate_camera.gd")

## The real grab, with depth recorded instead of moved and no validation of
## the stand-in target: transform_input and the player's routing are real.
class RecordingGrab extends "res://scripts/player/constrained_grab.gd":
	var depths: Array[float] = []
	var moves: Array[Vector2] = []
	var releases := 0
	func move_depth(distance: float) -> bool:
		depths.append(distance)
		return true
	func move(relative: Vector2) -> void:
		moves.append(relative)
	func release(notify_change := true, by_primary := false) -> void:
		releases += 1
		target = {}
		transform_axis = -1
		transform_rotating = false
	func validate() -> void:
		pass

## A close-look owner that reports a reading view, so the zoom branch is live.
## A stand-in for the companion's editor: it holds the player's text lease and
## lets go of it on the Interact press that submits it, before the player's
## poll, as companion_session.gd does with controller A.
class ClosingEditor extends Node:
	var player: Node
	var closed_on_press := 0
	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("interact") and player.get("text_input_owner") == self:
			player.call("release_text_input", self)
			closed_on_press += 1


## ShotCapture with its two developer actions recorded instead of performed.
class RecordingShot extends ShotCapture:
	var shots := 0
	var hides := 0
	func capture() -> void:
		shots += 1
	func toggle_device_visibility() -> void:
		hides += 1


class ReadingOwner extends Node3D:
	func reading_view_active() -> bool:
		return true

## The bindings GameBoot's own tables registered before M2 (at 586138a18),
## frozen here so the registry view can be held to them.
const PRE_M2_KEYS := {
	"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"run": KEY_SHIFT, "crouch": KEY_C, "jump": KEY_SPACE,
	"shot_capture": KEY_F, "capture_device_toggle": KEY_H, "door_key": KEY_K,
	"street_rock_kick": KEY_G, "lamp_toggle": KEY_L, "radio_toggle": KEY_R,
	"music_player": KEY_M, "pause_services": KEY_ESCAPE,
	"noclip": KEY_V, "debug_panel": KEY_F1, "intro": KEY_F2, "release_mouse": KEY_QUOTELEFT,
	"teletype_read": KEY_E, "teletype_next": KEY_BRACKETRIGHT, "teletype_previous": KEY_BRACKETLEFT,
	"companion_type": KEY_ENTER, "teletype_closer": KEY_EQUAL, "teletype_farther": KEY_MINUS,
	"teletype_service": KEY_Y, "inspect_care": KEY_I, "pocket_ledger": KEY_P, "carried_case": KEY_TAB,
	"grab_axis_x": KEY_X, "grab_axis_y": KEY_Y, "grab_axis_z": KEY_Z,
}
const PRE_M2_MOUSE := {
	"interact": [MOUSE_BUTTON_LEFT],
	"grab_depth_in": [MOUSE_BUTTON_WHEEL_UP], "grab_depth_out": [MOUSE_BUTTON_WHEEL_DOWN],
	"grab_turn_hold": [MOUSE_BUTTON_RIGHT],
	"inspect_zoom_in": [MOUSE_BUTTON_WHEEL_UP], "inspect_zoom_out": [MOUSE_BUTTON_WHEEL_DOWN],
}
const PRE_M2_PAD := {
	"interact": JOY_BUTTON_A, "door_key": JOY_BUTTON_DPAD_UP, "street_rock_kick": JOY_BUTTON_B,
	"jump": JOY_BUTTON_Y, "crouch": JOY_BUTTON_LEFT_STICK, "lamp_toggle": JOY_BUTTON_LEFT_SHOULDER,
	"radio_toggle": JOY_BUTTON_RIGHT_SHOULDER, "teletype_read": JOY_BUTTON_DPAD_DOWN,
	"companion_type": JOY_BUTTON_A, "companion_cancel": JOY_BUTTON_B,
	"activity_adjust_left": JOY_BUTTON_DPAD_LEFT, "activity_adjust_right": JOY_BUTTON_DPAD_RIGHT,
	"activity_commit": JOY_BUTTON_A, "pause_services": JOY_BUTTON_START, "case_turn": JOY_BUTTON_Y,
	"inspect_care": JOY_BUTTON_RIGHT_STICK, "pocket_ledger": JOY_BUTTON_BACK,
}
const PRE_M2_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"run": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const PRE_M2_ACTIVITY_KEYS := {
	"activity_adjust_left": [KEY_A, KEY_LEFT], "activity_adjust_right": [KEY_D, KEY_RIGHT],
	"activity_commit": [KEY_E, KEY_SPACE],
}

var checks: Array[Dictionary] = []
var failures: Array[String] = []
var observations: Dictionary = {}
var contracts: Dictionary = {}
var started := 0
var _snapshot: Dictionary = {}
var _paths: Array[String] = []


func check(ok: bool, label: String, contract: String) -> void:
	checks.append({"ok": ok, "label": label, "contract": contract})
	print("INPUT BINDINGS: ", label, " = ", ok)
	if not contracts.has(contract):
		contracts[contract] = {"executed": true, "checks": 0, "failures": 0}
	contracts[contract]["checks"] += 1
	if not ok:
		contracts[contract]["failures"] += 1
		failures.append(label)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	started = Time.get_ticks_msec()
	_snapshot = _input_map_snapshot()
	_registry_matches_boot()
	_binding_strings()
	_default_conflicts()
	await _store_round_trip()
	_refusals()
	await _m1_handlers()
	await _m2_context()
	await _lamp_always_on()
	await _m3_controller()
	await _m4_panels()
	await _m4b_world_pad()
	await _m5_pad_typing()
	await _m6_words()
	_wireless_rows()
	await _screen()
	_restore()
	_write_receipt()
	get_tree().quit(0 if failures.is_empty() else 1)


# --- registry ---------------------------------------------------------------

func _registry_matches_boot() -> void:
	var c := "registry_matches_boot_tables"
	var mismatches: Array[String] = []
	# Since M2 GameBoot registers the registry itself. What it must still equal
	# is the set of bindings the game shipped with before: those tables, frozen.
	var tables := [
		[PRE_M2_KEYS, Actions.KBM, "key"],
		[PRE_M2_PAD, Actions.PAD, "pad"],
		[PlateCamera.KEYS, Actions.KBM, "key"],
	]
	for table: Array in tables:
		for action: String in table[0]:
			var binding := _code_binding(table[2], table[0][action])
			if not binding in Actions.defaults(action, table[1]) or not _boot_registers(action, binding):
				mismatches.append("%s %s" % [action, binding])
	for action: String in PRE_M2_MOUSE:
		for button: int in PRE_M2_MOUSE[action]:
			var binding := _code_binding("mouse", button)
			if not binding in Actions.defaults(action, Actions.KBM) or not _boot_registers(action, binding):
				mismatches.append("%s mouse %d" % [action, button])
	for action: String in PRE_M2_ACTIVITY_KEYS:
		for code: int in PRE_M2_ACTIVITY_KEYS[action]:
			var binding := _code_binding("key", code)
			if not binding in Actions.defaults(action, Actions.KBM) or not _boot_registers(action, binding):
				mismatches.append("%s key %d" % [action, code])
	for action: String in PRE_M2_AXES:
		var pair: Array = PRE_M2_AXES[action]
		var axis := InputEventJoypadMotion.new()
		axis.axis = pair[0]
		axis.axis_value = pair[1]
		var binding := Bindings.event_to_binding(axis)
		if not binding in Actions.defaults(action, Actions.PAD) or not _boot_registers(action, binding):
			mismatches.append("%s axis" % action)
	for button: int in [JOY_BUTTON_X]:
		var binding := _code_binding("pad", button)
		if not binding in Actions.defaults("lamp_toggle", Actions.PAD) or not _boot_registers("lamp_toggle", binding):
			mismatches.append("lamp_toggle pad %d" % button)
	var back := _pad(JOY_BUTTON_B, true)
	if not InputMap.event_is_action(back, "ui_cancel"):
		mismatches.append("ui_cancel pad B")
	check(mismatches.is_empty(), "every binding shipped before M2 is a registry default and registered %s" % [mismatches], c)
	# And the other way: each remappable default is something boot registers today.
	var extra: Array[String] = []
	for entry: Dictionary in Actions.ACTIONS:
		for family: String in Actions.FAMILIES:
			if not Actions.is_remappable(entry.id, family) and not bool(entry.get("dev", false)):
				continue
			for binding: String in entry.get(family, []):
				if not _boot_registers(entry.id, binding):
					extra.append("%s %s" % [entry.id, binding])
	check(extra.is_empty(), "no registry default that boot does not register %s" % [extra], c)
	# Fixed families never reach InputMap: their handlers read literals.
	var leaked: Array[String] = []
	for entry: Dictionary in Actions.ACTIONS:
		for family: String in entry.get("fixed", []):
			if InputMap.has_action(entry.id):
				for event: InputEvent in InputMap.action_get_events(entry.id):
					if Bindings._event_family(event) == family:
						leaked.append(entry.id)
	check(leaked.is_empty(), "fixed families hold no InputMap events %s" % [leaked], c)
	# Applying an empty store rewrites today's map to itself.
	var user_file := FileAccess.file_exists(Bindings.DEFAULT_PATH)
	observations["user_file_present"] = user_file
	if not user_file:
		Bindings.new(_temp("noop")).apply_to_input_map()
		var after := _input_map_snapshot()
		var changed: Array[String] = []
		for action: String in _snapshot:
			if not _same_events(_snapshot[action], after.get(action, [])):
				changed.append(action)
		check(changed.is_empty(), "applying the defaults leaves the boot InputMap unchanged %s" % [changed], c)


## Whether InputMap, as GameBoot left it, holds this binding for the action.
func _boot_registers(action: String, binding: String) -> bool:
	return _binds(action, binding)


func _code_binding(kind: String, code: int) -> String:
	if kind == "key":
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		return Bindings.event_to_binding(key)
	if kind == "mouse":
		var mouse := InputEventMouseButton.new()
		mouse.button_index = code
		mouse.pressed = true
		return Bindings.event_to_binding(mouse)
	var button := InputEventJoypadButton.new()
	button.button_index = code
	button.pressed = true
	return Bindings.event_to_binding(button)


# --- binding strings --------------------------------------------------------

func _binding_strings() -> void:
	var c := "binding_strings_round_trip"
	var bad: Array[String] = []
	for entry: Dictionary in Actions.ACTIONS:
		for family: String in Actions.FAMILIES:
			for binding: String in entry.get(family, []):
				var event := Bindings.binding_to_event(binding)
				if event == null or Bindings.family_of(binding) != family:
					bad.append(binding)
					continue
				if "pressed" in event:
					event.set("pressed", true)
				if Bindings.event_to_binding(event) != binding:
					bad.append(binding)
	check(bad.is_empty(), "every default binding string parses and prints back %s" % [bad], c)
	check(Bindings.binding_to_event("key:NoSuchKey") == null and Bindings.binding_to_event("pad:z") == null
			and Bindings.binding_to_event("pad_axis:left_x") == null and Bindings.binding_to_event("mouse:") == null,
			"malformed binding strings parse to nothing", c)
	var small := InputEventJoypadMotion.new()
	small.axis = JOY_AXIS_RIGHT_X
	small.axis_value = 0.3
	check(Bindings.event_to_binding(small) == "", "a stick inside half travel names no binding", c)


# --- conflicts --------------------------------------------------------------

func _default_conflicts() -> void:
	var c := "conflict_detection"
	var store := Bindings.new(_temp("conflicts"))
	var keys: Array = []
	for conflict: Dictionary in store.conflicts():
		keys.append(conflict.key)
	keys.sort()
	var known: Array = Actions.KNOWN_DEFAULT_CONFLICTS.keys()
	known.sort()
	observations["default_conflicts"] = keys
	check(keys == known, "the defaults carry exactly the documented conflicts C1 C2 C3 C4 (C6 is a declared shadow since M2)", c)
	check(store.new_conflicts().is_empty(), "no player-made conflict in the defaults", c)
	check(store.set_slot("lamp_toggle", "kbm", 0, "key:W"), "the lamp can be put on W", c)
	var made := store.new_conflicts()
	var lamp_pairs: Array = []
	for conflict: Dictionary in made:
		lamp_pairs.append(conflict.actions)
	lamp_pairs.sort()
	check(lamp_pairs == [["arcade_forward", "lamp_toggle"], ["lamp_toggle", "move_forward"]],
			"lamp on W conflicts with walking forward and the arcade's forward (the switch is live under walking and every panel)", c)
	store.reset_action("lamp_toggle")
	check(store.set_slot("activity_adjust_left", "kbm", 0, "key:W") and store.new_conflicts().is_empty(),
			"a panel key on W is no conflict: panels and walking are never live together", c)
	store.reset_all()
	check(store.set_slot("companion_cancel", "kbm", 0, "key:T"),
			"since M5 the editor's Escape can be rebound", c)
	store.reset_all()
	check(store.set_slot("case_turn", "kbm", 0, "key:T"), "since M4 a panel key can be rebound", c)
	store.reset_all()
	check(store.set_slot("activity_commit", "kbm", 0, "key:W") and store.new_conflicts().is_empty(),
			"two panels' keys never conflict: Set it on W meets the arcade's forward only in panels never open together (M4)", c)
	store.reset_all()
	check(store.set_slot("choice_1", "pad", 0, "pad:a") and store.new_conflicts().size() == 1
			and store.new_conflicts()[0].actions == ["choice_1", "panel_confirm"],
			"two keys of one panel do conflict: answer 1 on A meets Confirm in the dialogue (M4)", c)
	store.reset_all()
	check(store.set_slot("grab_depth_in", "pad", 0, "pad:right_shoulder"),
			"since M3 the controller side of a grab gesture can be rebound", c)
	check(store.set_slot("grab_depth_in", "kbm", 0, "key:Q"),
			"since M1 the keyboard and mouse side of a grab gesture can be rebound", c)


# --- the file ---------------------------------------------------------------

func _store_round_trip() -> void:
	var c := "versioned_user_file"
	var path := _temp("round_trip")
	var store := Bindings.new(path)
	check(store.load_file() and store.overrides.is_empty(), "no file reads as all defaults", c)
	check(store.set_slot("lamp_toggle", "kbm", 0, "key:T"), "lamp keyboard slot takes T", c)
	var interact_store := Bindings.new(_temp("interact_key"))
	check(interact_store.set_slot("interact", "kbm", 1, "key:Q")
			and interact_store.effective("interact", "kbm") == ["mouse:left", "key:Q"],
			"since M1 interact keeps its click and takes a key beside it", c)
	check(not store.set_slot("debug_panel", "kbm", 0, "key:F3"), "developer keys are refused", c)
	check(not store.set_slot("lamp_toggle", "kbm", 0, "pad:a"), "a pad button never lands in a keyboard slot", c)
	check(store.set_slot("radio_toggle", "pad", 1, "pad:guide"), "radio takes a second pad slot", c)
	check(store.save_file(), "the file is written under user://", c)
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	observations["saved_document"] = disk
	check(disk is Dictionary and disk.schema == Bindings.SCHEMA and int(disk.registry_revision) == Actions.REVISION
			and disk.bindings == {"lamp_toggle": {"kbm": ["key:T"]},
				"radio_toggle": {"pad": ["pad:right_shoulder", "pad:guide"]}},
			"the file names its schema and revision and holds only the overrides", c)
	check(ProjectSettings.globalize_path(path).begins_with(OS.get_user_data_dir()),
			"the file lives in the per-user data folder, not the project", c)
	var reread := Bindings.new(path)
	check(reread.load_file() and reread.overrides == store.overrides and reread.warnings.is_empty(),
			"a fresh store reads back the same overrides", c)
	reread.apply_to_input_map()
	var c2 := "apply_to_input_map"
	check(_binds("lamp_toggle", "key:T") and not _binds("lamp_toggle", "key:L"),
			"InputMap: lamp keyboard is T and no longer L", c2)
	check(_binds("lamp_toggle", "pad:left_shoulder") and _binds("lamp_toggle", "pad:x"),
			"InputMap: the lamp's controller buttons are untouched", c2)
	check(_binds("radio_toggle", "pad:guide") and _binds("radio_toggle", "key:R"),
			"InputMap: radio gains GUIDE and keeps R", c2)
	Input.parse_input_event(_key(KEY_T, true))
	await _frames(2)
	var pressed := Input.is_action_pressed("lamp_toggle")
	observations["round_trip_t_press"] = {"action": pressed, "physical_key": Input.is_physical_key_pressed(KEY_T),
			"event_matches": InputMap.event_is_action(_key(KEY_T, true), "lamp_toggle"),
			"events": InputMap.action_get_events("lamp_toggle").map(func(e: InputEvent): return e.as_text())}
	Input.parse_input_event(_key(KEY_T, false))
	await _frames(1)
	check(pressed, "a real T press reaches the lamp action through Input", c2)
	var c3 := "reset_to_defaults"
	reread.reset_action("radio_toggle")
	check(not reread.overrides.has("radio_toggle") and reread.overrides.has("lamp_toggle"), "DEFAULT resets one action", c3)
	reread.reset_all()
	check(reread.save_file() and Bindings.new(path).document().bindings.is_empty(), "RESET ALL saves an empty table", c3)
	reread.apply_to_input_map()
	check(_binds("lamp_toggle", "key:L") and not _binds("lamp_toggle", "key:T") and not _binds("radio_toggle", "pad:guide"),
			"InputMap is back on the defaults after reset", c3)


func _refusals() -> void:
	var c := "versioned_user_file"
	var path := _temp("refusals")
	_write(path, {"schema": "orison.input-bindings.v0", "bindings": {"lamp_toggle": {"kbm": ["key:T"]}}})
	var old := Bindings.new(path)
	check(not old.load_file() and old.overrides.is_empty() and FileAccess.file_exists(path),
			"another schema is refused, defaults stand and the file is kept", c)
	_write(path, {"schema": Bindings.SCHEMA, "registry_revision": Actions.REVISION + 1, "bindings": {
		"no_such_action": {"kbm": ["key:T"]},
		"noclip": {"kbm": ["key:N"]},
		"interact": {"pad": ["pad:b"]},
		"debug_panel": {"kbm": ["key:T"]},
		"crouch": {"kbm": ["key:NoSuchKey", "key:Ctrl"]},
	}})
	var mixed := Bindings.new(path)
	check(mixed.load_file(), "a newer revision still loads", c)
	observations["refusal_warnings"] = mixed.warnings
	check(mixed.overrides == {"interact": {"pad": ["pad:b"]}, "crouch": {"kbm": ["key:Ctrl"]}},
			"unknown, developer, fixed and unreadable entries are dropped; the rest stand", c)
	check(mixed.warnings.size() == 5, "each dropped entry and the newer revision are warned (%d)" % mixed.warnings.size(), c)


# --- M1: the player's handlers read actions ---------------------------------

func _m1_handlers() -> void:
	var c := "m1_handlers_read_actions"
	check(_binds("interact", "mouse:left") and _binds("grab_depth_in", "mouse:wheel_up")
			and _binds("grab_depth_out", "mouse:wheel_down") and _binds("grab_turn_hold", "mouse:right")
			and _binds("grab_axis_x", "key:X") and _binds("grab_axis_y", "key:Y") and _binds("grab_axis_z", "key:Z")
			and _binds("inspect_zoom_in", "mouse:wheel_up") and _binds("inspect_zoom_out", "mouse:wheel_down"),
			"GameBoot registers the old literal click, wheel, right button and X Y Z as actions", c)
	# A tap on a touch screen arrives as an emulated left click as well. It
	# must not be interact, or every tap would grab and the touch HUD's own
	# interact press would be retired as a mouse click.
	var emulated := _mouse(MOUSE_BUTTON_LEFT, true)
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	observations["emulated_click_is_interact"] = InputMap.event_is_action(emulated, "interact")
	check(not InputMap.event_is_action(emulated, "interact"), "a touch-emulated click is not interact", c)

	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(.4, 0, -1.7)
	player.camera.current = true
	player.set_beam_mask_enabled(false)
	player.set_lamp_enabled(false)
	var door := DoorProp.new()
	door.door_kind = "cabinet"
	door.width = .55
	door.height = .72
	door.position.y = .74
	add_child(door)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var leaf := door._body.to_global(Vector3(door.width * .5, door.height * .5, 0))
	player.camera.look_at(leaf)
	await _frames(1)
	# A world click reaches interact only once the pointer is captured; a click on
	# a free pointer captures it first (PlayerController._unhandled_input). A
	# headless run always reads as captured, so these grabs used to pass there
	# and fail in a window. Hold the contract in both: in a window, show that the
	# first click only captures, then grab with the pointer captured. The pointer
	# stays captured for the world checks that follow, as a played session would.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await _frames(1)
		await _tap(_mouse(MOUSE_BUTTON_LEFT, true), _mouse(MOUSE_BUTTON_LEFT, false))
		await _frames(2)
		observations["free_pointer_click"] = {"captured": player.pointer_captured(), "grabbed": player._grab.active()}
		check(not player._grab.active(), "a click on a free pointer grabs nothing", c)
		if not player.pointer_captured():
			# A window without focus may refuse the capture; the click still
			# asked for it. Hold the pointer captured for the grabs that follow.
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			await _frames(2)
	check(player.pointer_captured(), "the pointer is captured before the world click", c)
	# One real click: the event path acquires, the polled path must not also
	# fire and release in the same press.
	await _tap(_mouse(MOUSE_BUTTON_LEFT, true), _mouse(MOUSE_BUTTON_LEFT, false))
	await _frames(2)
	var held: bool = player._grab.active() and player._grab.target.get("part") == door._body
	observations["click_acquires"] = held
	check(held, "a real left click grabs the cabinet leaf once and keeps it", c)
	await _tap(_mouse(MOUSE_BUTTON_LEFT, true), _mouse(MOUSE_BUTTON_LEFT, false))
	await _frames(2)
	check(not player._grab.active(), "a second real click lets go", c)
	# A key the player binds to interact: the polled path, as pad A.
	var store := Bindings.new(_temp("m1"))
	store.set_slot("interact", "kbm", 1, "key:Q")
	store.apply_to_input_map()
	check(_binds("interact", "key:Q") and _binds("interact", "mouse:left") and _binds("interact", "pad:a"),
			"InputMap: interact keeps its click and pad A and gains Q", c)
	player.camera.look_at(leaf)
	await _frames(1)
	await _tap(_key(KEY_Q, true), _key(KEY_Q, false))
	await _frames(1)
	check(player._grab.active() and player._grab.target.get("part") == door._body, "a bound Q grabs the leaf", c)
	await _tap(_key(KEY_Q, true), _key(KEY_Q, false))
	await _frames(1)
	check(not player._grab.active(), "the bound Q lets go again", c)
	store.reset_all()

	# The grab and close-look gestures, with remapped and default bindings.
	# The player's process is held so only its input routing runs; the grab is
	# the real ConstrainedGrab with depth recorded and a stand-in free target.
	player.set_process(false)
	var real_grab: RefCounted = player._grab
	var grab := RecordingGrab.new(player)
	var owner := ReadingOwner.new()
	add_child(owner)
	var turned: Array[Basis] = []
	grab.target = {"kind": "free", "owner": owner, "part": owner, "frame": owner,
		"read_basis": func() -> Basis: return owner.basis,
		"write_basis": func(basis: Basis) -> void: turned.append(basis)}
	player._grab = grab
	player.inspect_owner = owner
	player._inspection_active = true
	store.set_slot("grab_axis_x", "kbm", 0, "key:J")
	store.set_slot("grab_turn_hold", "kbm", 0, "key:U")
	store.set_slot("grab_depth_in", "kbm", 0, "key:PageUp")
	store.set_slot("inspect_zoom_in", "kbm", 0, "key:Home")
	store.apply_to_input_map()
	await _tap(_key(KEY_X, true), _key(KEY_X, false))
	var x_after_move := grab.transform_axis
	await _tap(_key(KEY_J, true), _key(KEY_J, false))
	var j_axis := grab.transform_axis
	await _tap(_key(KEY_J, true), _key(KEY_J, false))
	observations["axis_lock"] = {"x_after_moving_to_j": x_after_move, "j": j_axis, "j_again": grab.transform_axis}
	check(x_after_move == -1 and j_axis == 0 and grab.transform_axis == -1,
			"the width lock follows its binding to J and leaves X", c)
	await _tap(_key(KEY_Z, true), _key(KEY_Z, false))
	check(grab.transform_axis == 2, "Z, still the default, locks the depth axis", c)
	await _tap(_key(KEY_Z, true), _key(KEY_Z, false))
	Input.parse_input_event(_key(KEY_U, true))
	await _frames(2)
	var turning := grab.transform_rotating
	Input.parse_input_event(_key(KEY_U, false))
	await _frames(2)
	check(turning and not grab.transform_rotating, "turn-the-part follows its binding to U, held and let go", c)
	Input.parse_input_event(_mouse(MOUSE_BUTTON_RIGHT, true))
	await _frames(2)
	var right_turns := grab.transform_rotating
	Input.parse_input_event(_mouse(MOUSE_BUTTON_RIGHT, false))
	await _frames(1)
	check(not right_turns, "the right button no longer turns once turning moved to U", c)
	await _tap(_key(KEY_PAGEUP, true), _key(KEY_PAGEUP, false))
	var wheel_down := _mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
	wheel_down.factor = 0.5
	await _tap(wheel_down, _mouse(MOUSE_BUTTON_WHEEL_DOWN, false))
	await _tap(_mouse(MOUSE_BUTTON_WHEEL_UP, true), _mouse(MOUSE_BUTTON_WHEEL_UP, false))
	observations["depths"] = grab.depths
	check(grab.depths.size() == 2 and is_equal_approx(grab.depths[0], -.025) and is_equal_approx(grab.depths[1], .0125),
			"PageUp pushes the part, the default wheel-down draws it near by its factor, wheel-up no longer pushes", c)
	# The close look without a held part zooms the reading view.
	grab.target = {}
	player.camera.fov = 40.0
	await _tap(_key(KEY_HOME, true), _key(KEY_HOME, false))
	var nearer := player.camera.fov
	await _tap(_mouse(MOUSE_BUTTON_WHEEL_DOWN, true), _mouse(MOUSE_BUTTON_WHEEL_DOWN, false))
	observations["zoom_fov"] = [40.0, nearer, player.camera.fov]
	check(is_equal_approx(nearer, 38.0) and is_equal_approx(player.camera.fov, 40.0),
			"Home zooms the reading view in and the default wheel-down zooms it out", c)
	player._inspection_active = false
	player.inspect_owner = null
	player._grab = real_grab
	store.reset_all()
	store.apply_to_input_map()
	check(_binds("grab_axis_x", "key:X") and _binds("grab_turn_hold", "mouse:right") and not _binds("interact", "key:Q"),
			"reset puts the M1 gestures back on their defaults", c)
	owner.queue_free()
	door.queue_free()
	player.queue_free()
	await _frames(2)


# --- M2: the input context ---------------------------------------------------

func _m2_context() -> void:
	var c := "m2_input_context"
	var ctx := GameBoot.input_context
	check(ctx is InputContext and ctx.get_parent() == GameBoot, "GameBoot owns the input context", c)
	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(.4, 0, -1.7)
	player.camera.current = true
	player.set_beam_mask_enabled(false)
	# The switch layer is tested on a dream body: awake the lamp has no off.
	player.lamp_switch_live = true
	player.set_lamp_enabled(false)
	var door := DoorProp.new()
	door.door_kind = "cabinet"
	door.width = .55
	door.height = .72
	door.position.y = .74
	add_child(door)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var leaf := door._body.to_global(Vector3(door.width * .5, door.height * .5, 0))
	player.camera.look_at(leaf)
	await _frames(2)
	var stacks: Array[String] = []
	for stack: Array in Actions.STACKS:
		stacks.append(",".join(stack))
	var seen := {}
	seen["world"] = _live(ctx)
	check(ctx.top() == InputContext.WORLD and seen.world == "world,switch", "the bound player stands in the world layer", c)

	# Controller A reaches the world: it grabs the leaf, and lets go.
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	var pad_grabs: bool = player._grab.active() and player._grab.target.get("part") == door._body
	seen["grabbed"] = _live(ctx)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(pad_grabs and not player._grab.active(), "controller A grabs the leaf in the world and lets go", c)

	# C6, the editor: A submits it and its lease closes before the poll. The
	# press went down in the typing layer, so the world must not take it.
	var editor := ClosingEditor.new()
	editor.player = player
	add_child(editor)
	check(player.acquire_text_input(editor), "the stand-in editor takes the text lease", c)
	await _frames(2)
	seen["typing"] = _live(ctx)
	Input.parse_input_event(_key(KEY_L, true))
	await _frames(2)
	Input.parse_input_event(_key(KEY_L, false))
	await _frames(1)
	check(not player.lamp_is_enabled(), "the lamp switch is not live while typing", c)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	var typed_grab: bool = player._grab.active()
	observations["editor_press_reaches_world"] = typed_grab
	check(editor.closed_on_press == 1 and player.text_input_owner == null and not typed_grab,
			"A that closes the editor does not also grab the leaf behind it", c)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(player._grab.active(), "the next A is the world's again", c)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	editor.queue_free()

	# A panel: the hand's switches stay live beneath it.
	player.call_locked = true
	await _frames(2)
	seen["panel"] = _live(ctx)
	await _tap(_key(KEY_L, true), _key(KEY_L, false))
	var lamp_in_panel := player.lamp_is_enabled()
	player.call_locked = false
	await _tap(_key(KEY_L, true), _key(KEY_L, false))
	check(lamp_in_panel and not player.lamp_is_enabled(), "the lamp switch is live beneath a panel and in the world", c)

	# C6, the pause sheet: A on its button closes it; the world must not take it.
	var menu: Node = player.pause_services
	var opened: bool = menu.call("open")
	await _frames(2)
	seen["menu"] = _live(ctx)
	check(opened and ctx.top() == InputContext.MENU and not ctx.is_live(InputContext.SWITCH),
			"the open pause sheet is a menu layer with nothing live beneath", c)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	var menu_closed := not bool(menu.get("is_open")) and not get_tree().paused
	var menu_grab: bool = player._grab.active()
	observations["pause_press_reaches_world"] = menu_grab
	check(menu_closed and not menu_grab, "A that closes the pause sheet does not also grab the leaf", c)
	if menu_grab:
		await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	if bool(menu.get("is_open")):
		menu.call("close")
	await _frames(2)
	check(ctx.top() == InputContext.WORLD, "closing the sheet gives the world back", c)

	observations["live_layers"] = seen
	var strays: Array[String] = []
	for state: String in seen:
		if state != "menu" and not seen[state] in stacks:
			strays.append("%s=%s" % [state, seen[state]])
	check(strays.is_empty() and seen.typing == "typing" and seen.panel == "panel,switch"
			and seen.grabbed == "grabbed,world,switch" and seen.menu == "menu",
			"each live set is one of the registry's stacks %s" % [strays], c)
	door.queue_free()
	player.queue_free()
	await _frames(2)

	# F and H, developer keys: live only with the developer switch.
	var shot := RecordingShot.new()
	add_child(shot)
	var mode := GameBoot.launch_mode
	var overlays := GameBoot.developer_overlays_enabled()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	await _tap(_key(KEY_F, true), _key(KEY_F, false))
	await _tap(_key(KEY_H, true), _key(KEY_H, false))
	var player_run := [shot.shots, shot.hides]
	GameBoot.launch_mode = GameBoot.LaunchMode.DEBUG
	await _tap(_key(KEY_F, true), _key(KEY_F, false))
	await _tap(_key(KEY_H, true), _key(KEY_H, false))
	GameBoot.launch_mode = mode
	observations["developer_keys"] = {"overlays_env": overlays, "player_run": player_run,
		"debug_run": [shot.shots, shot.hides]}
	if overlays:
		check(shot.shots >= 1 and shot.hides >= 1, "F and H answer with the overlay switch on", c)
	else:
		check(player_run == [0, 0], "F and H do nothing in a player's run", c)
	check(shot.shots - player_run[0] == 1 and shot.hides - player_run[1] == 1,
			"F and H answer in a debug launch", c)
	shot.queue_free()
	await _frames(1)


func _live(ctx: InputContext) -> String:
	var names := PackedStringArray()
	for layer: StringName in ctx.live_layers():
		names.append(String(layer))
	return ",".join(names)


# --- the carried lamp: always on awake, a switch in dreams -------------------

func _lamp_always_on() -> void:
	var c := "lamp_always_on_awake"
	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await _frames(2)
	check(not player.lamp_switch_live and player.lamp_is_enabled(), "a waking body starts with the lamp on and no switch", c)
	await _tap(_key(KEY_L, true), _key(KEY_L, false))
	var after_l := player.lamp_is_enabled()
	await _tap(_pad(JOY_BUTTON_LEFT_SHOULDER, true), _pad(JOY_BUTTON_LEFT_SHOULDER, false))
	var after_lb := player.lamp_is_enabled()
	await _tap(_pad(JOY_BUTTON_X, true), _pad(JOY_BUTTON_X, false))
	var after_x := player.lamp_is_enabled()
	observations["awake_lamp_after_l_lb_x"] = [after_l, after_lb, after_x]
	check(after_l and after_lb and after_x, "awake, real L, LB and X leave the lamp on", c)
	player.set_lamp_enabled(false)
	check(player.lamp_is_enabled(), "awake, no caller can switch the lamp off (a saved dark lamp loads lit)", c)
	# The dream's body: the same keys work the flashlight's switch (Bible).
	player.lamp_switch_live = true
	await _tap(_key(KEY_L, true), _key(KEY_L, false))
	var dream_off := not player.lamp_is_enabled()
	await _tap(_pad(JOY_BUTTON_LEFT_SHOULDER, true), _pad(JOY_BUTTON_LEFT_SHOULDER, false))
	var dream_on := player.lamp_is_enabled()
	await _tap(_pad(JOY_BUTTON_X, true), _pad(JOY_BUTTON_X, false))
	observations["dream_lamp_l_lb_x"] = [not dream_off, dream_on, player.lamp_is_enabled()]
	check(dream_off and dream_on and not player.lamp_is_enabled(), "in a dream, L, LB and X switch the flashlight", c)
	player.queue_free()
	var touch := TouchControls.new()
	add_child(touch)
	var touch_actions: Array[String] = []
	for button: Dictionary in touch._buttons:
		touch_actions.append(str(button.action))
	observations["touch_actions"] = touch_actions
	check(not "lamp_toggle" in touch_actions and "radio_toggle" in touch_actions, "the touch HUD has no lamp button", c)
	touch.queue_free()
	await _frames(2)


# --- M3: the controller in a close look and on a held part -------------------

func _m3_controller() -> void:
	var c := "m3_controller_close_look"
	check(_binds("grab_depth_in", "pad:dpad_up") and _binds("grab_depth_out", "pad:dpad_down")
			and _binds("grab_turn_hold", "pad_axis:trigger_left+") and _binds("grab_axis_next", "pad:dpad_right")
			and _binds("grab_axis_previous", "pad:dpad_left") and _binds("grab_release", "pad:b")
			and _binds("inspect_zoom_in", "pad_axis:trigger_right+") and _binds("inspect_zoom_out", "pad_axis:trigger_left+")
			and _binds("inspect_leave", "pad:b"),
			"GameBoot registers the controller's grab and close-look defaults (design section 5)", c)
	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await _frames(2)
	var real_grab: RefCounted = player._grab
	var grab := RecordingGrab.new(player)
	var owner := ReadingOwner.new()
	add_child(owner)
	player._grab = grab
	player.inspect_owner = owner
	player._inspection_active = true
	var rect := get_viewport().get_visible_rect()
	player._pad_cursor = rect.size * .5
	player._pad_cursor_live = false

	# The right stick drives the close-look cursor; the mouse takes it back.
	var start := rect.size * .5
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 1.0))
	await _hold(0.3)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 0.0))
	await _frames(2)
	var moved := player.close_look_cursor()
	observations["pad_cursor"] = {"start": [start.x, start.y], "after_right": [moved.x, moved.y]}
	check(player._pad_cursor_live and moved.x > start.x + rect.size.y * .1 and absf(moved.y - start.y) < 1.0,
			"the right stick moves the close-look cursor right and not down", c)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, 1.0))
	await _hold(0.2)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, 0.0))
	await _frames(2)
	check(player.close_look_cursor().y > moved.y + rect.size.y * .05, "and down when pushed down", c)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(3, 0)
	motion.screen_relative = motion.relative
	Input.parse_input_event(motion)
	await _frames(2)
	check(not player._pad_cursor_live, "moving the mouse gives the cursor back to it", c)

	# The triggers zoom the reading view.
	player.camera.fov = 40.0
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _hold(0.25)
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _frames(2)
	var nearer := player.camera.fov
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	await _hold(0.25)
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_LEFT, 0.0))
	await _frames(2)
	observations["pad_zoom_fov"] = [40.0, nearer, player.camera.fov]
	check(nearer < 39.0 and player.camera.fov > nearer + 1.0, "RT zooms the reading view in and LT out", c)

	# A held free part: the stick moves it, the D-pad pushes, draws and cycles
	# the lock, LT turns it, B lets go.
	grab.target = {"kind": "free", "owner": owner, "part": owner, "frame": owner,
		"read_basis": func() -> Basis: return owner.basis,
		"write_basis": func(_basis: Basis) -> void: pass}
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 1.0))
	await _frames(4)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 0.0))
	await _frames(2)
	check(not grab.moves.is_empty() and grab.moves[0].x > 0.0, "with a part held the right stick moves the part", c)
	var fov_held := player.camera.fov
	await _tap(_pad(JOY_BUTTON_DPAD_UP, true), _pad(JOY_BUTTON_DPAD_UP, false))
	await _tap(_pad(JOY_BUTTON_DPAD_DOWN, true), _pad(JOY_BUTTON_DPAD_DOWN, false))
	observations["pad_depths"] = grab.depths
	check(grab.depths.size() == 2 and grab.depths[0] < 0.0 and grab.depths[1] > 0.0,
			"D-pad up pushes the part and D-pad down draws it near", c)
	var cycle: Array[int] = []
	for i in 4:
		await _tap(_pad(JOY_BUTTON_DPAD_RIGHT, true), _pad(JOY_BUTTON_DPAD_RIGHT, false))
		cycle.append(grab.transform_axis)
	await _tap(_pad(JOY_BUTTON_DPAD_LEFT, true), _pad(JOY_BUTTON_DPAD_LEFT, false))
	cycle.append(grab.transform_axis)
	observations["pad_axis_cycle"] = cycle
	check(cycle == [0, 1, 2, -1, 2], "D-pad right cycles none, width, height, depth; left goes back", c)
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	await _frames(2)
	var turning := grab.transform_rotating
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_LEFT, 0.0))
	await _frames(2)
	check(turning and not grab.transform_rotating and is_equal_approx(player.camera.fov, fov_held),
			"LT held turns the part, and does not zoom while a part is held", c)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(grab.releases == 1 and player.inspecting(), "B lets go of the part and stays in the close look", c)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(not player.inspecting(), "B with nothing held leaves the close look", c)

	player._grab = real_grab
	owner.queue_free()
	player.queue_free()
	await _frames(2)


# --- M4: panel keys ----------------------------------------------------------

class StubBookshelf extends "res://scripts/ui/bookshelf_panel.gd":
	var closes := 0
	func _refresh() -> void:
		pass
	func close() -> void:
		closes += 1


class StubDarts extends "res://scripts/ui/darts_panel.gd":
	var closes := 0
	func _process(_delta: float) -> void:
		pass
	func close() -> void:
		closes += 1


class StubDialogue extends "res://scripts/ui/case_dialogue_panel.gd":
	var chosen: Array[int] = []
	var silences := 0
	func _ready() -> void:
		pass
	func attention_active() -> bool:
		return true
	func choose(index: int) -> void:
		chosen.append(index)
	func choose_silence() -> void:
		silences += 1


class StubCase extends "res://scripts/ui/carried_case_view.gd":
	var turns := 0
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _turn() -> void:
		turns += 1
	func _hide_pad_cursor() -> void:
		pass
	func _point(_position: Vector2) -> void:
		pass


class StubSongbook extends "res://scripts/ui/songbook_panel.gd":
	var calls: Array[String] = []
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _show_edit() -> void:
		calls.append("edit")
	func _show_originals() -> void:
		calls.append("originals")
	func _open_recovery(_page := 0) -> void:
		calls.append("recover")
	func _show_menu() -> void:
		calls.append("menu")
	func close() -> void:
		calls.append("close")


class RecordingMachine extends ArcadeMachine:
	var last_move := Vector2.ZERO
	var last_look := Vector2.ZERO
	var fired := false
	var jumped := false
	var ran := false
	var uses := 0
	func drive(move: Vector2, look: Vector2, fire: bool, jump: bool, sprint: bool) -> void:
		last_move = move
		last_look = look
		fired = fire
		jumped = jump
		ran = sprint
	func try_interact() -> void:
		uses += 1
	func end_play() -> void:
		pass


class StubArcade extends "res://scripts/ui/arcade_panel.gd":
	var closes := 0
	func _ready() -> void:
		set_process(true)
	func close() -> void:
		closes += 1


class RecordingPhoneOS extends PhoneOS:
	var keys: Array[String] = []
	func key(action: String, typed := "") -> void:
		keys.append(action if typed.is_empty() else "type:" + typed)


class StubPhone extends "res://scripts/phoneos/phone_device.gd":
	func _ready() -> void:
		pass
	func _draw() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


## Files whose keys moved to named actions in M4. None may read a literal key.
const M4_FILES := ["res://scripts/ui/carried_case_view.gd", "res://scripts/ui/case_dialogue_panel.gd",
	"res://scripts/ui/songbook_panel.gd", "res://scripts/ui/bookshelf_panel.gd",
	"res://scripts/ui/cookbook_panel.gd", "res://scripts/ui/dead_letters_panel.gd",
	"res://scripts/ui/point_ball_panel.gd", "res://scripts/ui/darts_panel.gd",
	"res://scripts/phoneos/phone_device.gd", "res://scripts/ui/arcade_panel.gd"]


func _m4_panels() -> void:
	var c := "m4_panel_keys"
	var literal: Array[String] = []
	var key_literal := RegEx.create_from_string("\\bKEY_[A-Z0-9_]+|MOUSE_BUTTON_(RIGHT|WHEEL_UP|WHEEL_DOWN|MIDDLE)|is_physical_key_pressed")
	for path: String in M4_FILES:
		for found: RegExMatch in key_literal.search_all(FileAccess.get_file_as_string(path)):
			literal.append("%s %s" % [path.get_file(), found.get_string()])
	observations["m4_literals"] = literal
	check(literal.is_empty(), "no migrated panel reads a literal key %s" % [literal], c)
	var fixed: Array[String] = []
	for entry: Dictionary in Actions.ACTIONS:
		if not (entry.get("fixed", []) as Array).is_empty():
			fixed.append(entry.id)
	check(fixed.is_empty(), "no row is fixed since M5 %s" % [fixed], c)
	check(_binds("panel_confirm", "pad:a") and _binds("choice_1", "key:1") and _binds("choice_silence", "key:0")
			and _binds("case_turn", "key:R") and _binds("case_turn", "mouse:right")
			and _binds("arcade_forward", "key:W") and _binds("arcade_fire", "mouse:left")
			and _binds("phone_erase", "key:Backspace") and _binds("bookshelf_order", "key:Tab"),
			"GameBoot registers the panel actions' defaults", c)
	var store := Bindings.new(_temp("m4"))

	# Bookshelf: B closes it (ui_cancel); a rebound key asks the order.
	var shelf := StubBookshelf.new()
	add_child(shelf)
	await _frames(1)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	await _tap(_key(KEY_ESCAPE, true), _key(KEY_ESCAPE, false))
	store.set_slot("bookshelf_order", "kbm", 0, "key:G")
	store.apply_to_input_map()
	await _tap(_key(KEY_TAB, true), _key(KEY_TAB, false))
	var tab_after_rebind := shelf.guessed
	await _tap(_key(KEY_G, true), _key(KEY_G, false))
	check(shelf.closes == 2 and not tab_after_rebind and shelf.guessed,
			"bookshelf: controller B and Escape close it; the order key follows its binding from Tab to G", c)
	shelf.queue_free()

	# Darts: B closes.
	var darts := StubDarts.new()
	add_child(darts)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(darts.closes == 1, "darts: controller B closes the board", c)
	darts.queue_free()

	# Case dialogue: number keys, a rebound answer, 0, and the controller's A.
	var talk := StubDialogue.new()
	talk._actions = [{}, {}, {}]
	talk._silence_index = 2
	talk._choices = VBoxContainer.new()
	add_child(talk)
	var reply := Button.new()
	talk._choices.add_child(reply)
	talk.add_child(talk._choices)
	var pressed := [0]
	reply.pressed.connect(func() -> void: pressed[0] += 1)
	await _frames(1)
	await _tap(_key(KEY_2, true), _key(KEY_2, false))
	await _tap(_key(KEY_9, true), _key(KEY_9, false))
	await _tap(_key(KEY_0, true), _key(KEY_0, false))
	store.set_slot("choice_1", "kbm", 0, "key:J")
	store.apply_to_input_map()
	await _tap(_key(KEY_1, true), _key(KEY_1, false))
	await _tap(_key(KEY_J, true), _key(KEY_J, false))
	reply.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	observations["m4_dialogue"] = {"chosen": talk.chosen, "silences": talk.silences, "pad_presses": pressed[0]}
	check(talk.chosen == [1, 0] and talk.silences == 1,
			"dialogue: 2 answers the second reply, 9 past the last does nothing, 0 says nothing, answer 1 follows its binding from 1 to J", c)
	check(pressed[0] == 1, "dialogue: the controller's A presses the focused reply", c)
	talk.queue_free()
	store.reset_all()
	store.apply_to_input_map()

	# Carried case: R turns it, the right button turns it, and both follow a rebind.
	var case_view := StubCase.new()
	case_view.opened = true
	case_view.settled = true
	add_child(case_view)
	await _frames(1)
	await _tap(_key(KEY_R, true), _key(KEY_R, false))
	await _tap(_pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false))
	store.set_slot("case_turn", "kbm", 0, "key:U")
	store.apply_to_input_map()
	await _tap(_key(KEY_R, true), _key(KEY_R, false))
	await _tap(_key(KEY_U, true), _key(KEY_U, false))
	await _tap(_mouse(MOUSE_BUTTON_RIGHT, true), _mouse(MOUSE_BUTTON_RIGHT, false))
	check(case_view.turns == 4, "case: R, Y and the right button turn it; the turn key follows its binding from R to U (%d)" % case_view.turns, c)
	case_view.opened = false
	case_view.queue_free()
	store.reset_all()
	store.apply_to_input_map()

	# Songbook: answers pick from its menu; Recover opens old takes; B goes back.
	var book := StubSongbook.new()
	add_child(book)
	await _frames(1)
	book.mode = StubSongbook.Mode.MENU
	await _tap(_key(KEY_1, true), _key(KEY_1, false))
	await _tap(_key(KEY_3, true), _key(KEY_3, false))
	book.mode = StubSongbook.Mode.ORIGINALS
	await _tap(_pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false))
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	observations["m4_songbook"] = book.calls
	check(book.calls == ["edit", "originals", "recover", "menu"],
			"songbook: 1 edits, 3 opens the originals, Y recovers old takes, B goes back to the menu", c)
	book.queue_free()

	# Arcade: the cabinet's own actions, on keys and on the controller.
	var arcade := StubArcade.new()
	var machine := RecordingMachine.new()
	arcade._machine = machine
	add_child(arcade)
	Input.parse_input_event(_key(KEY_W, true))
	Input.parse_input_event(_key(KEY_SPACE, true))
	await _frames(3)
	var key_move := machine.last_move
	var key_jump := machine.jumped
	Input.parse_input_event(_key(KEY_W, false))
	Input.parse_input_event(_key(KEY_SPACE, false))
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, 1.0))
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 1.0))
	await _frames(3)
	var pad_move := machine.last_move
	var pad_fire := machine.fired
	var pad_look := machine.last_look
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, 0.0))
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_X, 0.0))
	await _tap(_key(KEY_E, true), _key(KEY_E, false))
	await _tap(_pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false))
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	observations["m4_arcade"] = {"key_move": [key_move.x, key_move.y], "pad_move": [pad_move.x, pad_move.y],
		"pad_look": [pad_look.x, pad_look.y], "uses": machine.uses, "closes": arcade.closes}
	check(key_move.y < -0.5 and key_jump, "arcade: W drives forward and Space jumps", c)
	check(pad_move.x > 0.5 and pad_fire and pad_look.x > 0.0,
			"arcade: the left stick drives, RT fires and the right stick looks", c)
	check(machine.uses == 2 and arcade.closes == 1, "arcade: E and Y use, B steps away", c)
	arcade._machine = null
	arcade.queue_free()
	machine.free()

	# Phone: arrows and the D-pad move, Enter and A open, Backspace and Y erase,
	# B backs out, and any other key types its character.
	var phone := StubPhone.new()
	var os_record := RecordingPhoneOS.new()
	phone.os_sim = os_record
	add_child(phone)
	await _frames(1)
	await _tap(_key(KEY_LEFT, true), _key(KEY_LEFT, false))
	await _tap(_pad(JOY_BUTTON_DPAD_DOWN, true), _pad(JOY_BUTTON_DPAD_DOWN, false))
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	await _tap(_pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false))
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	var letter := _key(KEY_Q, true)
	letter.unicode = "q".unicode_at(0)
	await _tap(letter, _key(KEY_Q, false))
	observations["m4_phone"] = os_record.keys
	check(os_record.keys == ["left", "down", "ok", "ok", "backspace", "back", "type:q"],
			"phone: the arrows, Confirm, Erase and ui_cancel reach PhoneOS from keys and the controller %s" % [os_record.keys], c)
	phone.queue_free()

	store.reset_all()
	store.apply_to_input_map()
	await _frames(2)


# --- M4b: the controller outside panels ----------------------------------------

class StubPaper extends Node3D:
	var reading := false
	var beam_valid := false
	var steps: Array[float] = []
	func adjust_reading_distance(step: float) -> void:
		steps.append(step)


class StubPlateCamera extends "res://scripts/props/plate_camera.gd":
	var calls: Array[String] = []
	func _ready() -> void:
		add_to_group(&"plate_camera")
	func raise_camera() -> bool:
		calls.append("raise")
		raised = true
		return true
	func take_picture() -> int:
		calls.append("take")
		return 0
	func lower_camera() -> void:
		calls.append("lower")
		raised = false


class StubCaseOpen extends "res://scripts/ui/carried_case_view.gd":
	var opens := 0
	var paper := false
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _available() -> bool:
		return true
	func _paper_raised() -> bool:
		return paper
	func open_case(_holder: String = PersonInventory.PLAYER) -> void:
		opens += 1


func _m4b_world_pad() -> void:
	var c := "m4b_world_controller"
	check(_binds("carried_case", "pad:dpad_left") and _binds("music_player", "pad:dpad_right")
			and _binds("plate_camera", "pad_axis:trigger_right+") and _binds("plate_camera_lower", "pad:b")
			and _binds("teletype_next", "pad:dpad_right") and _binds("teletype_previous", "pad:dpad_left")
			and _binds("teletype_closer", "pad_axis:right_y-") and _binds("teletype_farther", "pad_axis:right_y+")
			and _binds("teletype_service", "pad:x"),
			"GameBoot registers section 5's controller defaults outside panels", c)

	# The raised paper: the right stick's up and down move it, not the view.
	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	var paper := StubPaper.new()
	add_child(paper)
	player.carried_device = paper
	await _frames(2)
	paper.reading = true
	var pitch_before := player.camera.rotation.x
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, -1.0))
	await _hold(0.25)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, 0.0))
	await _frames(2)
	var nearer := 0.0
	for step: float in paper.steps:
		nearer += step
	var reading_pitch := player.camera.rotation.x - pitch_before
	paper.reading = false
	paper.steps.clear()
	pitch_before = player.camera.rotation.x
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, -1.0))
	await _hold(0.25)
	Input.parse_input_event(_axis(JOY_AXIS_RIGHT_Y, 0.0))
	await _frames(2)
	var walking_pitch := player.camera.rotation.x - pitch_before
	observations["m4b_paper"] = {"nearer_m": nearer, "reading_pitch": reading_pitch, "walking_pitch": walking_pitch}
	check(nearer < -0.005 and is_zero_approx(reading_pitch),
			"with the paper raised, right stick up brings it nearer and does not tilt the view", c)
	check(paper.steps.is_empty() and absf(walking_pitch) > 0.001,
			"with the paper down, the same stick tilts the view again", c)
	player.carried_device = null
	paper.queue_free()
	player.queue_free()
	await _frames(2)

	# The plate camera: RT raises it and takes the picture, B lowers it.
	var plate := StubPlateCamera.new()
	add_child(plate)
	await _frames(1)
	for i in 2:
		Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
		await _frames(2)
		Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
		await _frames(2)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	observations["m4b_plate"] = plate.calls
	check(plate.calls == ["raise", "take", "lower"], "plate camera: RT raises it, RT takes the picture, B lowers it %s" % [plate.calls], c)
	plate.queue_free()

	# The case: D-pad left opens it, unless the paper is raised (then it turns a page).
	var case_view := StubCaseOpen.new()
	add_child(case_view)
	await _frames(1)
	await _tap(_pad(JOY_BUTTON_DPAD_LEFT, true), _pad(JOY_BUTTON_DPAD_LEFT, false))
	case_view.paper = true
	await _tap(_pad(JOY_BUTTON_DPAD_LEFT, true), _pad(JOY_BUTTON_DPAD_LEFT, false))
	await _tap(_key(KEY_TAB, true), _key(KEY_TAB, false))
	check(case_view.opens == 2, "case: D-pad left opens it; with the paper raised D-pad left leaves it to the page and Tab still opens it (%d)" % case_view.opens, c)
	case_view.queue_free()
	await _frames(2)


# --- M5: typing on the teletype's own keys ---------------------------------------

## The production mechanism's picker, on its real key layout (from
## data/device/service_companion_v2.json) without building the model.
const M5_KEY_NAMES := ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "SPACE", "ENTER", "BACKSPACE"]
const M5_KEY_POINTS := [Vector2(-0.06004000276327133, -0.028999999165534973), Vector2(-0.046740004122257234, -0.028999999165534973), Vector2(-0.033440002650022504, -0.028999999165534973), Vector2(-0.020140004009008408, -0.028999999165534973), Vector2(-0.0068400025367736815, -0.028999999165534973), Vector2(0.0064599961042404175, -0.028999999165534973), Vector2(0.019759994745254517, -0.028999999165534973), Vector2(0.03305999904870987, -0.028999999165534973), Vector2(0.04635999768972397, -0.028999999165534973), Vector2(0.05965999633073807, -0.028999999165534973), Vector2(-0.06004000276327133, -0.045499999076128006), Vector2(-0.046740004122257234, -0.045499999076128006), Vector2(-0.033440002650022504, -0.045499999076128006), Vector2(-0.020140004009008408, -0.045499999076128006), Vector2(-0.0068400025367736815, -0.045499999076128006), Vector2(0.0064599961042404175, -0.045499999076128006), Vector2(0.019759994745254517, -0.045499999076128006), Vector2(0.03305999904870987, -0.045499999076128006), Vector2(0.04635999768972397, -0.045499999076128006), Vector2(0.05965999633073807, -0.045499999076128006), Vector2(-0.06004000276327133, -0.06199999898672104), Vector2(-0.046740004122257234, -0.06199999898672104), Vector2(-0.033440002650022504, -0.06199999898672104), Vector2(-0.020140004009008408, -0.06199999898672104), Vector2(-0.0068400025367736815, -0.06199999898672104), Vector2(0.0064599961042404175, -0.06199999898672104), Vector2(0.019759994745254517, -0.06199999898672104), Vector2(0.03305999904870987, -0.06199999898672104), Vector2(0.04635999768972397, -0.06199999898672104), Vector2(0.05965999633073807, -0.06199999898672104), Vector2(-0.06004000276327133, -0.07850000262260437), Vector2(-0.046740004122257234, -0.07850000262260437), Vector2(-0.033440002650022504, -0.07850000262260437), Vector2(-0.020140004009008408, -0.07850000262260437), Vector2(-0.0068400025367736815, -0.07850000262260437), Vector2(0.0064599961042404175, -0.07850000262260437), Vector2(0.019759994745254517, -0.07850000262260437), Vector2(0.03305999904870987, -0.07850000262260437), Vector2(0.04635999768972397, -0.07850000262260437), Vector2(0.05965999633073807, -0.07850000262260437), Vector2(0.0, -0.092), Vector2(0.06004, -0.092), Vector2(-0.06004, -0.092)]


class StubTypingSession extends "res://scripts/device/companion_session.gd":
	var sent: Array[String] = []
	func _process(_delta: float) -> void:
		_move_pick()
	func submit(value: String) -> void:
		sent.append(value)


class StubTypingCarrier extends Node:
	var rig: Node3D


func _m5_pad_typing() -> void:
	var c := "m5_pad_typing"
	check(_binds("type_pick_left", "pad:dpad_left") and _binds("type_pick_down", "pad_axis:left_y+")
			and _binds("type_strike", "pad:a") and _binds("type_erase", "pad:x") and _binds("type_space", "pad:y")
			and _binds("type_send", "pad_axis:trigger_right+") and _binds("companion_cancel", "key:Escape"),
			"GameBoot registers the typing picker's controller defaults and the editor's Escape", c)
	var rig = load("res://scripts/device/companion_mechanism.gd").new()
	for index in M5_KEY_NAMES.size():
		rig._key_names.append(M5_KEY_NAMES[index])
		rig._key_points.append(M5_KEY_POINTS[index])
		rig._key_labels.append(Label3D.new())
		rig._depressions.append(0.0)
	var g: int = rig.key_index("G")
	var walk := {
		"right": rig.key_name(rig.step_picked_key(g, Vector2.RIGHT)),
		"left": rig.key_name(rig.step_picked_key(g, Vector2.LEFT)),
		"up": rig.key_name(rig.step_picked_key(g, Vector2.UP)),
		"down": rig.key_name(rig.step_picked_key(g, Vector2.DOWN)),
		"q_left": rig.key_name(rig.step_picked_key(rig.key_index("Q"), Vector2.LEFT)),
		"5_down": rig.key_name(rig.step_picked_key(rig.key_index("5"), Vector2.DOWN)),
	}
	observations["m5_walk"] = walk
	check(walk == {"right": "H", "left": "F", "up": "T", "down": "B", "q_left": "Q", "5_down": "SPACE"},
			"the picker walks the real key plate: G's neighbours are H, F, T and B; Q stops at the edge; 5 drops to the space bar %s" % [walk], c)
	rig.set_picked_key(g)
	check(rig._key_labels[g].modulate == rig.PICKED_LEGEND_COLOR, "the marked key's legend is lit", c)
	rig.set_picked_key(-1)
	check(rig._key_labels[g].modulate == rig.KEY_LEGEND_COLOR, "and goes back when the mark is cleared", c)

	# The session: real pad events through its _input, the LineEdit the text authority.
	var carrier := StubTypingCarrier.new()
	carrier.rig = rig
	add_child(carrier)
	var session := StubTypingSession.new()
	session._carrier = carrier
	session._edit = LineEdit.new()
	add_child(session._edit)
	add_child(session)
	session.typing = true
	await _frames(1)
	# First A marks G without typing; right, A types h; down-left twice, A.
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	var marked_first: String = rig.key_name(session._pick)
	var typed_first := session._edit.text
	await _tap(_pad(JOY_BUTTON_DPAD_RIGHT, true), _pad(JOY_BUTTON_DPAD_RIGHT, false))
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_Y, -1.0))
	await _frames(3)
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_Y, 0.0))
	await _frames(2)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	await _tap(_pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false))
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	await _tap(_pad(JOY_BUTTON_X, true), _pad(JOY_BUTTON_X, false))
	var before_send := session._edit.text
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _frames(2)
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _frames(2)
	observations["m5_session"] = {"first_mark": marked_first, "typed": before_send, "draft": session.draft, "sent": session.sent}
	check(marked_first == "G" and typed_first.is_empty(), "the first A marks the home key G and types nothing", c)
	check(before_send == "hy " and session.draft == "hy ",
			"D-pad right and A type h, the stick up and A type y, Y spaces, A and X type and erase (%s)" % before_send, c)
	check(session.sent == ["hy "], "RT sends the line", c)
	session.typing = false
	session._mark(-1)
	session.queue_free()
	session._edit.queue_free()
	carrier.queue_free()
	for label: Label3D in rig._key_labels:
		label.free()
	rig.free()
	await _frames(2)


# --- M6: prompts and hints name the bound control; CONTROLS in the pause sheet --

## The service set's wireless (radio_player_form_20261129): its controller
## rows live in the close look, R keeps power, and a held part's D-pad shadows
## the selector. ServiceSetWirelessTest works the knobs and buttons for real.
func _wireless_rows() -> void:
	var c := "wireless_rows"
	var rows := {}
	for entry: Dictionary in Actions.ACTIONS:
		rows[str(entry.id)] = entry
	var expected := {"radio_select_next": "pad:dpad_right", "radio_select_previous": "pad:dpad_left", "radio_play": "pad:a"}
	for id: String in expected:
		var row: Dictionary = rows.get(id, {})
		check(str(row.get("layer", "")) == "inspecting" and row.get("pad", []) == [expected[id]] and row.get("kbm", ["x"]).is_empty(),
			"%s is the close look's, on %s, with the mouse turning the knob itself" % [id, expected[id]], c)
		check(_binds(id, expected[id]), "GameBoot registers %s on %s" % [id, expected[id]], c)
	check("radio_select_next" in rows.grab_axis_next.get("shadows", []) and "radio_select_previous" in rows.grab_axis_previous.get("shadows", []),
		"a held part's D-pad lock cycle shadows the selector beneath it", c)
	check(rows.radio_toggle.kbm == ["key:R"] and rows.radio_toggle.layer == "switch", "R still switches the set's power", c)
	check(Actions.REVISION == 9, "the registry revision moves to 9 with the wireless rows", c)
	check(InputContext.words(&"radio_select_next", "pad") == "D-PAD RIGHT" and InputContext.words(&"radio_play", "pad") == "A",
		"the controls screen names the wireless buttons", c)


func _m6_words() -> void:
	var c := "m6_words_and_pause_controls"
	var defaults := {
		"esc": InputContext.words(&"ui_cancel", "kbm"), "b": InputContext.words(&"ui_cancel", "pad"),
		"click": InputContext.words(&"interact", "kbm"), "a": InputContext.words(&"interact", "pad"),
		"k": InputContext.words(&"door_key", "kbm"), "dpad": InputContext.words(&"door_key", "pad"),
	}
	observations["m6_defaults"] = defaults
	check(defaults == {"esc": "ESC", "b": "B", "click": "CLICK", "a": "A", "k": "K", "dpad": "D-PAD UP"},
			"on the defaults every hint keeps the words it always printed %s" % [defaults], c)
	check(PlayerController.format_interaction_prompt("[E] Open the door", &"keyboard") == "[CLICK]  Open the door"
			and PlayerController.format_interaction_prompt("Open the door", &"controller") == "[A]  Open the door",
			"the world prompt is unchanged on the defaults", c)
	var arcade_default := ArcadePanel.arcade_hint("kbm")
	var maintenance_default: String = load("res://scripts/ui/maintenance_activity_panel.gd").control_hint(&"keyboard")
	check(arcade_default == "WASD move · mouse look · click fire · E interact · ESC step away"
			and maintenance_default == "A/D, arrows or mouse to work it  ·  E/Space to commit  ·  ESC to leave",
			"the arcade and maintenance hints are unchanged on the defaults", c)

	var store := Bindings.new(_temp("m6"))
	store.set_slot("interact", "kbm", 0, "key:Q")
	store.set_slot("interact", "pad", 0, "pad:right_shoulder")
	store.set_slot("activity_commit", "kbm", 0, "key:J")
	store.set_slot("arcade_use", "kbm", 0, "key:F")
	store.apply_to_input_map()
	var rebound := {
		"prompt_kbm": PlayerController.format_interaction_prompt("Open the door", &"keyboard"),
		"prompt_pad": PlayerController.format_interaction_prompt("Open the door", &"controller"),
		"maintenance": load("res://scripts/ui/maintenance_activity_panel.gd").control_hint(&"keyboard"),
		"arcade": ArcadePanel.arcade_hint("kbm"),
	}
	observations["m6_rebound"] = rebound
	check(rebound.prompt_kbm == "[Q]  Open the door" and rebound.prompt_pad == "[RB]  Open the door",
			"a rebound interact names its new key and button in the world prompt", c)
	check((rebound.maintenance as String).contains("J to commit") and (rebound.arcade as String).contains("F interact"),
			"panel hints name a rebound key", c)
	store.reset_all()
	store.apply_to_input_map()

	# The hint follows the device last used.
	await _tap(_pad(JOY_BUTTON_X, true), _pad(JOY_BUTTON_X, false))
	var on_pad := InputContext.say(&"ui_cancel")
	var arcade_pad := ArcadePanel.arcade_hint(GameBoot.input_context.family)
	await _tap(_key(KEY_N, true), _key(KEY_N, false))
	var on_keys := InputContext.say(&"ui_cancel")
	observations["m6_family"] = {"pad": on_pad, "keys": on_keys, "arcade_pad": arcade_pad}
	check(on_pad == "B" and on_keys == "ESC" and arcade_pad.contains("RT fire") and arcade_pad.contains("B step away"),
			"hints say B after a controller press and ESC after a key", c)

	# CONTROLS in the pause sheet opens the remap screen over it.
	RealityState.persistence_enabled = false
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await _frames(2)
	var menu: Node = player.pause_services
	menu.open()
	await _frames(2)
	var button: Button = menu.controls_button
	check(is_instance_valid(button) and button.is_visible_in_tree() and button.text == "CONTROLS",
			"the pause sheet shows a CONTROLS button", c)
	button.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	var remap_open: bool = is_instance_valid(menu.controls) and menu.controls.is_open
	check(remap_open and menu.is_open, "controller A on CONTROLS opens the remap screen over the open sheet", c)
	if remap_open:
		menu.controls.close(false)
	await _frames(2)
	check(menu.is_open and button.has_focus(), "leaving the remap screen returns to the sheet's CONTROLS button", c)
	menu.close(false)
	await _frames(2)
	player.queue_free()
	await _frames(2)


func _hold(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await _frames(1)


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


# --- the screen -------------------------------------------------------------

func _screen() -> void:
	var c := "remap_screen_real_input"
	var path := _temp("screen")
	var panel := RemapPanel.new(path)
	add_child(panel)
	var saved_flags: Array = []
	panel.connect(&"closed", func(saved: bool): saved_flags.append(saved))
	panel.call(&"open")
	await _frames(2)
	var shown := 0
	for entry: Dictionary in Actions.ACTIONS:
		if not bool(entry.get("dev", false)):
			shown += 1
	check(panel.rows.size() == shown and not panel.rows.has("noclip"), "every player action has a row and no developer key does", c)
	var click_slot: Button = panel.rows["interact"].slots["kbm"][0]
	check(not click_slot.disabled and click_slot.text == "LEFT CLICK", "interact's click is shown and can be changed (M1)", c)
	var cancel_key: Button = panel.rows["companion_cancel"].slots["kbm"][0]
	var grab_pad: Button = panel.rows["grab_depth_in"].slots["pad"][0]
	var case_key: Button = panel.rows["case_turn"].slots["kbm"][0]
	check(not cancel_key.disabled and cancel_key.text == "ESCAPE" and not grab_pad.disabled
			and grab_pad.text == "D-PAD UP" and not case_key.disabled,
			"no row is fixed since M5: the editor's Escape, grab gestures (M3) and panel keys (M4) are live", c)
	# Keyboard: focus the lamp's first slot, accept with Enter, press T.
	var lamp_key: Button = panel.rows["lamp_toggle"].slots["kbm"][0]
	lamp_key.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	check(panel.capturing() and lamp_key.text.begins_with("PRESS"), "Enter on a slot waits for a key", c)
	await _tap(_key(KEY_T, true), _key(KEY_T, false))
	check(not panel.capturing() and lamp_key.text == "T" and panel.store.effective("lamp_toggle", "kbm") == ["key:T"],
			"the next key pressed is taken", c)
	# Escape gives up without changing anything.
	lamp_key.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	await _tap(_key(KEY_ESCAPE, true), _key(KEY_ESCAPE, false))
	check(not panel.capturing() and panel.is_open and panel.store.effective("lamp_toggle", "kbm") == ["key:T"],
			"Escape gives up the capture and keeps the screen open", c)
	# Controller: focus the lamp's pad slot, accept with A, press D-pad right.
	var lamp_pad: Button = panel.rows["lamp_toggle"].slots["pad"][0]
	lamp_pad.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(panel.capturing(), "A on a pad slot waits for a button", c)
	await _tap(_pad(JOY_BUTTON_DPAD_RIGHT, true), _pad(JOY_BUTTON_DPAD_RIGHT, false))
	var note: Label = panel.rows["lamp_toggle"].note
	# Since M3 D-pad right is also the held part's next lock, and since M4b the
	# record library and the paper's next page, all live beside the switch
	# layer; the row names whichever conflict it lists first.
	observations["lamp_dpad_right_note"] = note.text
	check(panel.store.effective("lamp_toggle", "pad") == ["pad:dpad_right", "pad:x"]
			and (note.text.contains("ADJUST RIGHT") or note.text.contains("NEXT LOCK")
				or note.text.contains("RECORD LIBRARY") or note.text.contains("NEXT PAGE")),
			"D-pad right is taken and the row names its conflict at once", c)
	check(not panel.save() and panel.is_open and panel.status_label.text.begins_with("NOT SAVED")
			and not FileAccess.file_exists(path), "SAVE refuses a conflict the player made and writes nothing", c)
	lamp_pad.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	await _tap(_pad(JOY_BUTTON_LEFT_SHOULDER, true), _pad(JOY_BUTTON_LEFT_SHOULDER, false))
	check(panel.store.effective("lamp_toggle", "pad") == ["pad:left_shoulder", "pad:x"] and not panel.store.overrides.lamp_toggle.has("pad"),
			"putting LB back clears the pad override", c)
	var shipped: Label = panel.rows["radio_toggle"].note
	check(shipped.text.contains("AS SHIPPED"), "a conflict the defaults already carry is marked as shipped, not blocking", c)
	# SAVE through the button, by keyboard.
	var save_button: Button = panel.save_button
	save_button.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	check(saved_flags == [true] and not panel.is_open and FileAccess.file_exists(path), "SAVE closes the screen and writes the file", c)
	check(_binds("lamp_toggle", "key:T") and not _binds("lamp_toggle", "key:L"), "the saved binding is live in InputMap", c)
	Input.parse_input_event(_key(KEY_T, true))
	await _frames(2)
	var live := Input.is_action_pressed("lamp_toggle")
	Input.parse_input_event(_key(KEY_T, false))
	await _frames(1)
	check(live, "after SAVE a real T press is the lamp", c)
	# BACK discards: reopen, rebind, leave by Escape.
	panel.call(&"open")
	await _frames(1)
	check(panel.store.effective("lamp_toggle", "kbm") == ["key:T"], "reopening reads the saved file", c)
	panel.store.set_slot("lamp_toggle", "kbm", 0, "key:U")
	await _tap(_key(KEY_ESCAPE, true), _key(KEY_ESCAPE, false))
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(saved_flags == [true, false] and disk.bindings.lamp_toggle.kbm == ["key:T"] and not _binds("lamp_toggle", "key:U"),
			"Escape leaves without saving: file and InputMap unchanged", c)
	panel.queue_free()


# --- helpers ----------------------------------------------------------------

func _tap(down: InputEvent, up: InputEvent) -> void:
	Input.parse_input_event(down)
	await _frames(2)
	Input.parse_input_event(up)
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event


func _mouse(button: MouseButton, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _pad(button: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _binds(action: String, binding: String) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		var copy := event.duplicate() as InputEvent
		if "pressed" in copy:
			copy.set("pressed", true)
		if Bindings.event_to_binding(copy) == binding:
			return true
	return false


func _input_map_snapshot() -> Dictionary:
	var shot := {}
	for entry: Dictionary in Actions.ACTIONS:
		if InputMap.has_action(entry.id):
			shot[entry.id] = InputMap.action_get_events(entry.id).duplicate()
	return shot


func _same_events(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for event: InputEvent in a:
		var found := false
		for other: InputEvent in b:
			if event.is_match(other, true) and event.get_class() == other.get_class():
				found = true
		if not found:
			return false
	return true


func _restore() -> void:
	for entry: Dictionary in Actions.ACTIONS:
		if not _snapshot.has(entry.id):
			if InputMap.has_action(entry.id):
				InputMap.erase_action(entry.id)
			continue
		InputMap.action_erase_events(entry.id)
		for event: InputEvent in _snapshot[entry.id]:
			InputMap.action_add_event(entry.id, event)
	for path in _paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _temp(tag: String) -> String:
	var path := "user://tests/input_bindings_%s_%d.json" % [tag, Time.get_ticks_usec()]
	_paths.append(path)
	return path


func _write(path: String, document: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(document))
	file.close()


func _write_receipt() -> void:
	var sources := {}
	for path: String in ["res://tests/input_bindings_test.gd", "res://scripts/input/input_actions.gd",
			"res://scripts/input/input_bindings.gd", "res://scripts/ui/controls_remap_panel.gd",
			"res://scripts/game_boot.gd", "res://scripts/player/player_controller.gd",
			"res://scripts/player/constrained_grab.gd", "res://scripts/input/input_context.gd",
			"res://scripts/ui/pause_services.gd", "res://scripts/ui/shot_capture.gd",
			"res://scripts/ui/touch_controls.gd"]:
		sources[path.replace("res://", "game/")] = FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text()
	var status := "PASS" if failures.is_empty() else "FAIL"
	for key: String in contracts:
		contracts[key]["status"] = "PASS" if int(contracts[key].failures) == 0 else "FAIL"
	var receipt := {
		"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2", "production_runtime": false,
		"scope": "Controls registry parity with GameBoot, binding strings, conflict detection, the versioned per-user remap file, apply to InputMap, reset, the controls screen driven by real key and pad events, and migration M1: real clicks, keys, wheel and right-button events through the production PlayerController and ConstrainedGrab routing, with default and remapped bindings (a cabinet leaf for interact; a stand-in free part and reading owner for axis, turn, depth and zoom), and migration M2: GameBoot registering the registry (held to the frozen pre-M2 tables), the input context's layers and press ownership with real controller A against a stand-in editor and the production pause sheet, the lamp switch by layer, and F/H behind the developer switch; the carried lamp always on awake (real L, LB, X and set_lamp_enabled(false) refused) and switchable on a dream body, and no touch lamp button; migration M3: the controller close-look cursor, trigger zoom, D-pad depth and lock cycle, LT turn, B release and B leave, through real pad events against a stand-in free part and reading owner; migration M6: hint and prompt words from the live bindings (unchanged on the defaults, the new key or button after a rebind, the last device used), and the pause sheet's CONTROLS button opening the remap screen by controller A; migration M5: the typing picker's defaults, the production mechanism's key walk over the real key plate, and real pad events through the production CompanionSession input (marking, striking, the stick, space, erase and send) against a stand-in rig carrier; migration M4b: section 5's controller defaults registered, the right stick moving the raised paper instead of the view against a stand-in carried device, RT and B on the plate camera, D-pad left opening the case except under the raised paper; the service set's wireless rows (radio_player_form_20261129: close-look D-pad and A, R power kept, shadowed under a held part); migration M4: no literal key left in ten panel scripts, panel-scoped conflicts, and real key and pad events through the production handlers of the bookshelf, darts, case dialogue, carried case, songbook, arcade and phone, each with its effects stubbed (close, choose, turn, the songbook's screens, the arcade machine and PhoneOS). Does not exercise the companion's own editor, a real free stock part, the panels opened in the world, the cookbook, dead letters and point ball handlers beyond the literal scan, the title screen button, a physical controller, or human acceptance.",
		"execution": {"completed": true, "exit_code": 0 if failures.is_empty() else 1, "timed_out": false,
			"elapsed_s": (Time.get_ticks_msec() - started) / 1000.0},
		"source": {"test_path": "game/tests/input_bindings_test.gd",
			"test_sha256": sources["game/tests/input_bindings_test.gd"], "test_sources": sources},
		"status": status, "contracts": contracts, "checks": checks, "failures": failures, "observations": observations,
	}
	var output := OS.get_environment("SHOT_DIR")
	if output.is_empty():
		output = "user://tests/input_bindings"
	DirAccess.make_dir_recursive_absolute(output if output.is_absolute_path() and not output.begins_with("user://") else ProjectSettings.globalize_path(output))
	var file := FileAccess.open(output.path_join("input_bindings_runtime_contract.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(receipt, "\t"))
		file.close()
	print("INPUT BINDINGS: ", status, " ", checks.size(), " checks, ", failures.size(), " failures")
