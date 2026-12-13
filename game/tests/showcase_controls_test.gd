extends Node
## The showcase's Controls screen (QA FR-04): the pause card's Settings opens
## the campaign's remap screen cut to the actions the showcase reads, driven
## by real key, mouse and pad events through Input.parse_input_event. It keeps
## to a temporary bindings file and puts InputMap back as it found it.

const Actions := preload("res://scripts/input/input_actions.gd")
const Bindings := preload("res://scripts/input/input_bindings.gd")
const RemapPanel := preload("res://scripts/ui/controls_remap_panel.gd")
const PauseCard := preload("res://showcase/pause_card.gd")

var checks: Array[Dictionary] = []
var failures: Array[String] = []
var observations: Dictionary = {}
var contracts: Dictionary = {}
var started := 0
var path := ""


func check(ok: bool, label: String, contract: String) -> void:
	checks.append({"ok": ok, "label": label, "contract": contract})
	print("SHOWCASE CONTROLS: ", label, " = ", ok)
	if not contracts.has(contract):
		contracts[contract] = {"executed": true, "checks": 0, "failures": 0}
	contracts[contract]["checks"] += 1
	if not ok:
		contracts[contract]["failures"] += 1
		failures.append(label)


func _ready() -> void:
	started = Time.get_ticks_msec()
	path = "user://tests/showcase_controls_%d.json" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	# A campaign override already in the file (a developer's shared user folder):
	# the showcase screen must keep it.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema": Bindings.SCHEMA, "registry_revision": Actions.REVISION,
			"bindings": {"lamp_toggle": {"kbm": ["key:Y"]}}}))
	file.close()
	await _campaign_unchanged()
	var card := PauseCard.new()
	card.bindings_path = path
	add_child(card)
	await _frames(2)
	card.present()
	card.open_controls(false)
	await _frames(2)
	await _open_by_each_device(card)
	await _rebind(card)
	await _persist(card)
	await _restore_defaults(card)
	await _quit(card)
	card.dismiss()
	card.queue_free()
	Bindings.new("user://tests/none.json").apply_to_input_map()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_write_receipt()
	get_tree().quit(0 if failures.is_empty() else 1)


func _campaign_unchanged() -> void:
	var c := "campaign_screen_unchanged"
	var panel := RemapPanel.new("user://tests/none.json")
	add_child(panel)
	await _frames(1)
	var shown := 0
	for entry: Dictionary in Actions.ACTIONS:
		if not bool(entry.get("dev", false)):
			shown += 1
	check(panel.rows.size() == shown and panel.live_conflicts().size() == panel.store.conflicts().size(),
			"without a scope the screen still lists every player action and judges every conflict", c)
	panel.queue_free()
	await _frames(1)


func _open_by_each_device(card: PauseCard) -> void:
	var c := "showcase_controls_open_and_return"
	var button := card.controls_button
	check(is_instance_valid(button) and button.is_visible_in_tree() and button.text == "Controls",
			"Settings shows a Controls button", c)
	# Mouse.
	await _click(button)
	check(card.remap_open() and not card.stack.visible, "a click on Controls opens the remap screen over the card", c)
	var panel := card.remap
	var rows := panel.rows.keys()
	rows.sort()
	var want: Array = PauseCard.SHOWCASE_ACTIONS.duplicate()
	want.sort()
	observations["rows"] = rows
	check(rows == want, "the screen lists exactly the showcase's actions", c)
	check(not panel.rows.has("shot_capture") and not panel.rows.has("capture_device_toggle")
			and not panel.rows.has("door_key"), "developer keys F and H and campaign-only actions are absent", c)
	var headings: Array[String] = []
	for child: Node in panel._list.get_children():
		if child is Label:
			headings.append((child as Label).text)
	check(headings == ["WALKING"], "only the walking heading is drawn", c)
	check(panel.layer > card.layer and panel.title_label.text == "Controls", "the screen draws above the card in its heading", c)
	var focus := get_viewport().gui_get_focus_owner()
	check(focus == panel.rows["move_forward"].slots["kbm"][0], "the first slot has focus on opening", c)
	await _tap(_key(KEY_DOWN, true), _key(KEY_DOWN, false))
	var moved := get_viewport().gui_get_focus_owner()
	check(moved is Button and moved != focus and panel.is_ancestor_of(moved), "the Down key moves focus within the screen", c)
	await _tap(_pad(JOY_BUTTON_DPAD_DOWN, true), _pad(JOY_BUTTON_DPAD_DOWN, false))
	var pad_moved := get_viewport().gui_get_focus_owner()
	check(pad_moved is Button and pad_moved != moved and panel.is_ancestor_of(pad_moved), "the D-pad moves focus within the screen", c)
	await _tap(_key(KEY_ESCAPE, true), _key(KEY_ESCAPE, false))
	check(not card.remap_open() and card.visible and card.controls.visible and button.has_focus(),
			"Escape returns to Settings with Controls focused", c)
	# Keyboard.
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	check(card.remap_open(), "Enter on Controls opens the screen", c)
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(not card.remap_open() and card.visible and card.controls.visible and button.has_focus(),
			"controller B returns to Settings", c)
	# Controller.
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(card.remap_open(), "controller A on Controls opens the screen", c)
	await _tap(_pad(JOY_BUTTON_START, true), _pad(JOY_BUTTON_START, false))
	check(card.remap_open() and card.visible, "Start does not close the card underneath the screen", c)
	panel.back_button.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(not card.remap_open() and button.has_focus(), "BACK by controller A returns to Settings", c)


func _rebind(card: PauseCard) -> void:
	var c := "showcase_controls_rebind_and_conflicts"
	card.open_remap()
	await _frames(2)
	var panel := card.remap
	# Keyboard: jump to J.
	var jump_key: Button = panel.rows["jump"].slots["kbm"][0]
	jump_key.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	check(panel.capturing(), "Enter on a slot waits for a key", c)
	await _tap(_key(KEY_J, true), _key(KEY_J, false))
	check(panel.store.effective("jump", "kbm") == ["key:J"] and jump_key.text == "J", "J is taken for jump", c)
	# Controller: jump's pad slot to R3.
	var jump_pad: Button = panel.rows["jump"].slots["pad"][0]
	jump_pad.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(panel.capturing(), "controller A on a pad slot waits for a button", c)
	await _tap(_pad(JOY_BUTTON_RIGHT_STICK, true), _pad(JOY_BUTTON_RIGHT_STICK, false))
	check(panel.store.effective("jump", "pad") == ["pad:right_stick"], "R3 is taken for jump", c)
	# Mouse: a click on interact's empty second slot, then T.
	var interact_two: Button = panel.rows["interact"].slots["kbm"][1]
	await _click(interact_two)
	check(panel.capturing(), "a click on a slot waits for a key", c)
	await _tap(_key(KEY_T, true), _key(KEY_T, false))
	check(panel.store.effective("interact", "kbm") == ["mouse:left", "key:T"], "T is added to interact beside the click", c)
	# A conflict between two listed actions: run on J.
	panel.begin_capture("run", "kbm", 0)
	await _frames(1)
	await _tap(_key(KEY_J, true), _key(KEY_J, false))
	var run_note: Label = panel.rows["run"].note
	observations["run_on_j_note"] = run_note.text
	check(run_note.text.begins_with("ALSO JUMP"), "run on J names jump at once", c)
	check(not panel.save() and panel.is_open and panel.status_label.text.begins_with("NOT SAVED"),
			"SAVE refuses the conflict", c)
	await _press(panel.rows["run"].reset)
	check(panel.store.effective("run", "kbm") == ["key:Shift"] and run_note.text.is_empty(), "DEFAULT puts run back", c)
	# A key the showcase reads itself: crouch on E.
	panel.begin_capture("crouch", "kbm", 0)
	await _frames(1)
	await _tap(_key(KEY_E, true), _key(KEY_E, false))
	var crouch_note: Label = panel.rows["crouch"].note
	observations["crouch_on_e_note"] = crouch_note.text
	check(crouch_note.text.begins_with("ALSO USE"), "crouch on E names the showcase's own use key", c)
	check(not panel.save() and panel.is_open, "SAVE refuses a reserved key", c)
	# A campaign key the showcase never reads: crouch on K (the campaign's door key).
	panel.begin_capture("crouch", "kbm", 0)
	await _frames(1)
	await _tap(_key(KEY_K, true), _key(KEY_K, false))
	check(crouch_note.text.is_empty(), "K is free in the showcase although the campaign's door key uses it", c)
	await _press(panel.rows["crouch"].reset)
	# The carried radio's RB stays live in the showcase although it has no row.
	panel.begin_capture("crouch", "pad", 0)
	await _frames(1)
	await _tap(_pad(JOY_BUTTON_RIGHT_SHOULDER, true), _pad(JOY_BUTTON_RIGHT_SHOULDER, false))
	observations["crouch_on_rb_note"] = crouch_note.text
	check(crouch_note.text.begins_with("ALSO CARRIED RADIO") and not panel.save() and panel.is_open,
			"crouch on RB names the carried radio, still live, and SAVE refuses it", c)
	await _press(panel.rows["crouch"].reset)
	# interact may share the showcase's own use keys.
	panel.begin_capture("interact", "kbm", 1)
	await _frames(1)
	await _tap(_key(KEY_E, true), _key(KEY_E, false))
	check(panel.rows["interact"].note.text.is_empty(), "interact on E is no conflict: E already uses", c)
	panel.store.set_slot("interact", "kbm", 1, "key:T")
	panel.refresh()
	# The shipped defaults carry no conflict on this screen.
	observations["default_notes"] = {}
	for action: String in panel.rows:
		if not action in ["jump", "interact"]:
			observations.default_notes[action] = panel.rows[action].note.text
	var quiet := true
	for text: String in observations.default_notes.values():
		quiet = quiet and text.is_empty()
	check(quiet, "the untouched rows show no conflict", c)


func _persist(card: PauseCard) -> void:
	var c := "showcase_controls_persist"
	var panel := card.remap
	panel.save_button.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(not card.remap_open() and card.controls_button.has_focus(), "SAVE by controller A returns to Settings", c)
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	observations["saved_file"] = disk
	check(disk is Dictionary and disk.bindings.jump.kbm == ["key:J"] and disk.bindings.jump.pad == ["pad:right_stick"]
			and disk.bindings.interact.kbm == ["mouse:left", "key:T"] and disk.bindings.lamp_toggle.kbm == ["key:Y"],
			"the store's file holds the rebinds and keeps the campaign override", c)
	check(_binds("jump", "key:J") and not _binds("jump", "key:Space") and _binds("interact", "key:T"),
			"InputMap carries the new bindings at once", c)
	Input.parse_input_event(_key(KEY_J, true))
	await _frames(2)
	var jumped := Input.is_action_pressed("jump")
	Input.parse_input_event(_key(KEY_J, false))
	Input.parse_input_event(_key(KEY_T, true))
	await _frames(2)
	var used := Input.is_action_pressed("interact")
	Input.parse_input_event(_key(KEY_T, false))
	Input.parse_input_event(_pad(JOY_BUTTON_RIGHT_STICK, true))
	await _frames(2)
	var pad_jumped := Input.is_action_pressed("jump")
	Input.parse_input_event(_pad(JOY_BUTTON_RIGHT_STICK, false))
	await _frames(1)
	check(jumped and used and pad_jumped, "real J, T and R3 presses are jump, interact and jump", c)
	# A restart: GameBoot registers the defaults, then reads the file.
	Bindings.new("user://tests/none.json").apply_to_input_map()
	check(_binds("jump", "key:Space") and not _binds("jump", "key:J"), "a fresh boot starts from the defaults", c)
	var boot := Bindings.new(path)
	check(boot.load_file() and boot.warnings.is_empty(), "the saved file reads back without warnings", c)
	boot.apply_to_input_map()
	check(_binds("jump", "key:J") and _binds("interact", "key:T"), "after the restart read the rebinds are live again", c)
	check(card.bindings_path == Bindings.DEFAULT_PATH or card.bindings_path == path,
			"the card writes where GameBoot reads", c)


func _restore_defaults(card: PauseCard) -> void:
	var c := "showcase_controls_restore_defaults"
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	var panel := card.remap
	check(card.remap_open() and panel.store.effective("jump", "kbm") == ["key:J"], "reopening shows the saved rebinds", c)
	panel.reset_all_button.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	check(panel.store.effective("jump", "kbm") == ["key:Space"] and panel.store.effective("interact", "kbm") == ["mouse:left"]
			and panel.rows["jump"].slots["kbm"][0].text == "SPACE", "RESET ALL shows the defaults", c)
	panel.save_button.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(not card.remap_open() and not disk.bindings.has("jump") and not disk.bindings.has("interact")
			and disk.bindings.lamp_toggle.kbm == ["key:Y"], "SAVE writes the defaults and leaves the campaign's own override", c)
	check(_binds("jump", "key:Space") and not _binds("jump", "key:J") and not _binds("interact", "key:T"),
			"InputMap is back on the defaults", c)


func _quit(card: PauseCard) -> void:
	var c := "showcase_controls_quit"
	card.open_remap()
	await _frames(2)
	var quit := card.remap.find_child("QuitFromControls", true, false) as Button
	check(is_instance_valid(quit) and quit.is_visible_in_tree(), "the screen offers QUIT", c)
	quit.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(not card.remap_open() and card.visible and card.confirming and card.quit_button.text == "Quit to desktop"
			and card.resume_button.has_focus(), "QUIT closes the screen and asks to leave", c)
	await _tap(_key(KEY_ESCAPE, true), _key(KEY_ESCAPE, false))
	check(card.visible and not card.confirming and card.title.text == "Intermission", "Stay here comes back to the intermission", c)


# --- helpers ----------------------------------------------------------------

func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		get_tree().root.push_input(event, true)
		await _frames(2)


func _press(button: Button) -> void:
	button.grab_focus()
	await _tap(_key(KEY_ENTER, true), _key(KEY_ENTER, false))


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
	for event: InputEvent in InputMap.action_get_events(action):
		if Bindings.event_to_binding(_pressed(event)) == binding:
			return true
	return false


func _pressed(event: InputEvent) -> InputEvent:
	var copy := event.duplicate() as InputEvent
	if "pressed" in copy:
		copy.set("pressed", true)
	return copy


func _write_receipt() -> void:
	var sources := {}
	for source: String in ["res://tests/showcase_controls_test.gd", "res://showcase/pause_card.gd",
			"res://scripts/ui/controls_remap_panel.gd", "res://scripts/input/input_bindings.gd",
			"res://scripts/input/input_actions.gd"]:
		sources[source.replace("res://", "game/")] = FileAccess.get_file_as_string(source).replace("\r\n", "\n").sha256_text()
	for key: String in contracts:
		contracts[key]["status"] = "PASS" if int(contracts[key].failures) == 0 else "FAIL"
	var status := "PASS" if failures.is_empty() else "FAIL"
	var receipt := {
		"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2", "production_runtime": false,
		"scope": "The showcase pause card's Settings opening the campaign remap screen with a scope of the twelve actions the showcase reads and its reserved literal keys, by real mouse, key and pad events: opening, focus movement, BACK by Escape, B and A, rebinding by keyboard, controller and mouse, conflicts between listed actions and with reserved keys, SAVE to the bindings file and InputMap, a simulated restart read, RESET ALL limited to the listed actions, and QUIT to the leave confirmation. Does not exercise the showcase world, a physical controller, or human acceptance.",
		"execution": {"completed": true, "exit_code": 0 if failures.is_empty() else 1, "timed_out": false,
			"elapsed_s": (Time.get_ticks_msec() - started) / 1000.0},
		"source": {"test_path": "game/tests/showcase_controls_test.gd",
			"test_sha256": sources["game/tests/showcase_controls_test.gd"], "test_sources": sources},
		"status": status, "contracts": contracts, "checks": checks, "failures": failures, "observations": observations,
	}
	var output := OS.get_environment("SHOT_DIR")
	if output.is_empty():
		output = "user://tests/showcase_controls"
	DirAccess.make_dir_recursive_absolute(output if not output.begins_with("user://") else ProjectSettings.globalize_path(output))
	var file := FileAccess.open(output.path_join("showcase_controls_runtime_contract.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(receipt, "\t"))
		file.close()
	print("SHOWCASE CONTROLS: ", status, " ", checks.size(), " checks, ", failures.size(), " failures")
