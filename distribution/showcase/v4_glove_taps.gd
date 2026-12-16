extends "v4_walk.gd"
## Isolated, staged targets. Test the tap response separately from player aim.


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 240.), "playbill")
	if not failures:
		await press(KEY_1)
		await create_timer(.7).timeout
		exercise(demo.gloves, demo.player.camera)
	_save_checks()
	quit(1 if failures else 0)


func exercise(gloves, eye):
	verify(not is_instance_valid(gloves.tap_sound), "untouched hands have no tap player")
	var saved = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mark = Node3D.new()
	demo.add_child(mark)
	mark.global_position = eye.to_global(Vector3.FORWARD)
	gloves.tap_actor = null
	gloves.tap_surface = mark
	gloves.tap_local = Vector3.ZERO
	gloves.tap_age = 0.
	verify(gloves._advance_tap(.20, eye) and not is_instance_valid(gloves.tap_sound),
		"anticipation stays silent")
	verify(gloves._advance_tap(.04, eye), "contact frame")
	var sound = gloves.tap_sound
	if is_instance_valid(sound):
		verify(sound.get_parent() == gloves and sound.stream.resource_path.ends_with("book_tap.ogg"),
			"first surface contact owns the book tap")
		gloves.tap_age = 0.
		gloves.tap_actor = mark
		verify(gloves._advance_tap(.24, eye) and sound == gloves.tap_sound
			and mark.has_meta("visit_tap") and sound.stream.resource_path.ends_with("toaster_pop.ogg"),
			"actor pop reuses the same attached player")
	else:
		verify(false, "tap player missing")
	gloves.tap_actor = null
	gloves.tap_surface = null
	gloves.tap_age = -1.
	mark.free()
	Input.mouse_mode = saved


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_glove_taps",
		"scope": "Solo packaged gloves, staged contacts, no audio capture or aiming test.",
		"source": {
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck"),
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"parent": FileAccess.get_sha256(folder + "/v4_walk.gd")
		},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
