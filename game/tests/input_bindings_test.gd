extends Node
## The controls registry, the per-user remap file and the controls screen
## (design/INPUT_SYSTEM_2026-11-29.md, prototype M0). The screen is driven by
## real input events through Input.parse_input_event: focus, accept, the
## captured key or pad button, Escape, SAVE. It does not exercise any gameplay
## handler; the migrations of section 11 bring their own tests.

const Actions := preload("res://scripts/input/input_actions.gd")
const Bindings := preload("res://scripts/input/input_bindings.gd")
const RemapPanel := preload("res://scripts/ui/controls_remap_panel.gd")
const PlateCamera := preload("res://scripts/props/plate_camera.gd")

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
	await _screen()
	_restore()
	_write_receipt()
	get_tree().quit(0 if failures.is_empty() else 1)


# --- registry ---------------------------------------------------------------

func _registry_matches_boot() -> void:
	var c := "registry_matches_boot_tables"
	var mismatches: Array[String] = []
	var tables := [
		[GameBoot.ACTIONS, Actions.KBM, "key"],
		[GameBoot.JOYPAD_ACTIONS, Actions.PAD, "pad"],
		[PlateCamera.KEYS, Actions.KBM, "key"],
	]
	for table: Array in tables:
		for action: String in table[0]:
			var binding := _code_binding(table[2], table[0][action])
			if not binding in Actions.defaults(action, table[1]):
				mismatches.append("%s %s" % [action, binding])
	for action: String in GameBoot.ACTIVITY_KEY_ACTIONS:
		for code: int in GameBoot.ACTIVITY_KEY_ACTIONS[action]:
			if not _code_binding("key", code) in Actions.defaults(action, Actions.KBM):
				mismatches.append("%s key %d" % [action, code])
	for action: String in GameBoot.JOYPAD_AXES:
		var pair: Array = GameBoot.JOYPAD_AXES[action]
		var axis := InputEventJoypadMotion.new()
		axis.axis = pair[0]
		axis.axis_value = pair[1]
		if not Bindings.event_to_binding(axis) in Actions.defaults(action, Actions.PAD):
			mismatches.append("%s axis" % action)
	for action: String in GameBoot.JOYPAD_EXTRA_BUTTONS:
		if action.begins_with("ui_"):
			continue
		for button: int in GameBoot.JOYPAD_EXTRA_BUTTONS[action]:
			if not _code_binding("pad", button) in Actions.defaults(action, Actions.PAD):
				mismatches.append("%s pad %d" % [action, button])
	check(mismatches.is_empty(), "every GameBoot and plate camera binding is a registry default %s" % [mismatches], c)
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


func _boot_registers(action: String, binding: String) -> bool:
	for code: Variant in [GameBoot.ACTIONS.get(action), PlateCamera.KEYS.get(action)]:
		if code != null and _code_binding("key", code) == binding:
			return true
	for code: int in GameBoot.ACTIVITY_KEY_ACTIONS.get(action, []):
		if _code_binding("key", code) == binding:
			return true
	if GameBoot.JOYPAD_ACTIONS.has(action) and _code_binding("pad", GameBoot.JOYPAD_ACTIONS[action]) == binding:
		return true
	for button: int in GameBoot.JOYPAD_EXTRA_BUTTONS.get(action, []):
		if _code_binding("pad", button) == binding:
			return true
	if GameBoot.JOYPAD_AXES.has(action):
		var axis := InputEventJoypadMotion.new()
		axis.axis = GameBoot.JOYPAD_AXES[action][0]
		axis.axis_value = GameBoot.JOYPAD_AXES[action][1]
		return Bindings.event_to_binding(axis) == binding
	return false


func _code_binding(kind: String, code: int) -> String:
	if kind == "key":
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		return Bindings.event_to_binding(key)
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
	check(keys == known, "the defaults carry exactly the documented conflicts C1 C3 C4 C6", c)
	check(store.new_conflicts().is_empty(), "no player-made conflict in the defaults", c)
	check(store.set_slot("lamp_toggle", "kbm", 0, "key:W"), "the lamp can be put on W", c)
	var made := store.new_conflicts()
	check(made.size() == 1 and made[0].actions == ["lamp_toggle", "move_forward"],
			"lamp on W conflicts with walking forward (switch is live under walking)", c)
	store.reset_action("lamp_toggle")
	check(store.set_slot("activity_adjust_left", "kbm", 0, "key:W") and store.new_conflicts().is_empty(),
			"a panel key on W is no conflict: panels and walking are never live together", c)
	store.reset_all()
	check(store.set_slot("grab_depth_in", "kbm", 0, "key:Q") == false,
			"a fixed gesture cannot be rebound before its migration", c)


# --- the file ---------------------------------------------------------------

func _store_round_trip() -> void:
	var c := "versioned_user_file"
	var path := _temp("round_trip")
	var store := Bindings.new(path)
	check(store.load_file() and store.overrides.is_empty(), "no file reads as all defaults", c)
	check(store.set_slot("lamp_toggle", "kbm", 0, "key:T"), "lamp keyboard slot takes T", c)
	check(not store.set_slot("interact", "kbm", 0, "key:E"), "interact's literal click is refused until M1", c)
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
		"interact": {"kbm": ["key:E"], "pad": ["pad:b"]},
		"crouch": {"kbm": ["key:NoSuchKey", "key:Ctrl"]},
	}})
	var mixed := Bindings.new(path)
	check(mixed.load_file(), "a newer revision still loads", c)
	observations["refusal_warnings"] = mixed.warnings
	check(mixed.overrides == {"interact": {"pad": ["pad:b"]}, "crouch": {"kbm": ["key:Ctrl"]}},
			"unknown, developer, fixed and unreadable entries are dropped; the rest stand", c)
	check(mixed.warnings.size() == 5, "each dropped entry and the newer revision are warned (%d)" % mixed.warnings.size(), c)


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
	var fixed: Button = panel.rows["interact"].slots["kbm"][0]
	check(fixed.disabled and fixed.text == "LEFT CLICK", "interact's click is shown fixed", c)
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
	check(panel.store.effective("lamp_toggle", "pad") == ["pad:dpad_right", "pad:x"] and note.text.contains("ADJUST RIGHT"),
			"D-pad right is taken and the row names the conflict with Adjust right at once", c)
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
			"res://scripts/game_boot.gd"]:
		sources[path.replace("res://", "game/")] = FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text()
	var status := "PASS" if failures.is_empty() else "FAIL"
	for key: String in contracts:
		contracts[key]["status"] = "PASS" if int(contracts[key].failures) == 0 else "FAIL"
	var receipt := {
		"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2", "production_runtime": false,
		"scope": "Controls registry parity with GameBoot, binding strings, conflict detection, the versioned per-user remap file, apply to InputMap, reset, and the controls screen driven by real key and pad events. Does not exercise any gameplay handler, the title screen button, a physical controller, or human acceptance.",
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
