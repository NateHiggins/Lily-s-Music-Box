extends "res://tests/companion_world_hand_bench.gd"
## The service set's wireless knobs (radio_player_form_20261129, work order
## w34bf4c941b73), worked by real input through the production player hand:
## a real primary click grabs each knob, real mouse motion turns it within its
## detents, the next click releases it. The controller's D-pad steps the
## selector and A plays when the cursor rests on no part; on a part A grabs it.
## R still switches power. Writes a schema-2 runtime_contract receipt.
## Stand-in world: a floor, the production companion carrier and the
## production record library; not a composed V2 building.

const Wireless := preload("res://scripts/device/service_set_wireless.gd")
const Broadcast := preload("res://scripts/audio/orison_v2_broadcast.gd")
var library: Node
var wireless: Node
var started_msec := 0
var contract_checks: Array[Dictionary] = []


func check(ok: bool, label: String) -> bool:
	contract_checks.append({"ok": ok, "label": label})
	return super.check(ok, label)


func _run() -> void:
	started_msec = Time.get_ticks_msec()
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	Broadcast.reset_for_test()
	directory = OS.get_environment("SHOT_DIR")
	if directory.is_empty(): get_tree().quit(1); return
	DirAccess.make_dir_recursive_absolute(directory)
	if not check(get_viewport() is SubViewport, "detached input viewport owns the pointer"):
		finish(); return
	old_cap = Engine.max_fps
	Engine.max_fps = 120
	var floor_body := StaticBody3D.new()
	add_child(floor_body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(12, .2, 12)
	shape.shape = box; shape.position.y = -.1
	floor_body.add_child(shape)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -25, 0)
	add_child(light)
	library = preload("res://scripts/audio/orison_v2_music_library.gd").new()
	add_child(library)
	# Two residents share their records, so the selector has detents to step.
	var shared := 0
	for resident: String in library.catalog.get("residents", {}):
		shared += library.unlock_resident_music(resident)
		if library.library().size() >= 4: break
	player = PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	carrier = preload("res://scripts/device/companion_world_carrier.gd").new()
	await carrier.setup(player, player.camera, null)
	player.carried_device = carrier
	if not check(bool(carrier.get("world_ready")), "the production companion carrier binds"):
		finish(); return
	wireless = carrier.wireless
	var rig: Node = carrier.get("rig")
	if not check(wireless != null and rig.wireless_knobs.size() == 3, "the set seats three wireless knobs"):
		finish(); return
	for key: String in Wireless.KEYS:
		check(carrier._hand.controls.get(key) == rig.wireless_knobs[key], "the player's hand owns the " + key + " knob")
	var records: Array = wireless.records()
	observations.append({"records": records})
	check(records.size() >= 3, "the selector steps through the library's records (%d held)" % records.size())
	carrier.set_radio_powered(true)
	await key(KEY_E)
	await key(KEY_SPACE)
	if not check(player.inspecting() and player.inspect_owner == carrier, "Space takes the close look at the set"):
		finish(); return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("wireless_close_look.png"))

	# --- the selector: grab, turn two detents, release ---------------------
	var select: Node3D = rig.wireless_knobs.wireless_select
	if check(await aim(select), "the cursor finds the record selector"):
		await click()
		check(player._grab.active() and player._grab.target.part == select, "a primary click grabs the selector")
		check(wireless.held == "wireless_select", "the wireless knows its selector is held")
		for step in 30:
			if wireless.selected >= 2: break
			await drag(Vector2(0, -6))
		var turned: float = select.rotation.x
		check(wireless.selected == 2, "real motion turns the selector two detents")
		check(not is_equal_approx(turned, 0.0), "the selector knob turns with the hand")
		for step in 80: await drag(Vector2(0, -12))
		check(wireless.selected == records.size() - 1 and is_equal_approx(select.rotation.x, wireless.limits("wireless_select").y),
				"the selector stops at its last record")
		for step in 40:
			if wireless.selected <= 1: break
			await drag(Vector2(0, 6))
		var settled_index: int = wireless.selected
		await click()
		check(not player._grab.active() and wireless.held == "", "the next click releases the selector")
		check(is_equal_approx(select.rotation.x, Wireless.SELECT_STEP * settled_index),
				"released, the selector settles into its detent")
		observations.append({"selector_released_at": settled_index, "angle": select.rotation.x})

	# --- play: grab, turn to its stop, release -----------------------------
	var play: Node3D = rig.wireless_knobs.wireless_play
	if check(await aim(play), "the cursor finds the play knob"):
		await click()
		check(player._grab.active() and player._grab.target.part == play, "a primary click grabs the play knob")
		for step in 20: await drag(Vector2(0, -12))
		await click()
		check(not player._grab.active(), "the next click releases the play knob")
		check(wireless.playing and is_equal_approx(play.rotation.x, Wireless.PLAY_ANGLE), "turned to its stop, the knob plays")
		var record: String = wireless.selected_record()
		check(wireless.heard() and str(wireless.speaker.get_meta("broadcast_record", "")) == record,
				"the set's speaker is on the air with the selected record")
		check(str(Broadcast.now_playing().get("id", "")) == record, "the station plays the record the selector is on")
		check(wireless.speaker.playing, "the speaker sounds")
		check(library.on_air_track() == record, "the library hears it, so residents can talk about it")
		check(device_footer().contains(wireless.record_title(record).to_upper()) and device_footer().contains("PLAYING"),
				"the paper's footer names the record and says it is playing")

	# --- volume: grab, turn down, release -----------------------------------
	var volume: Node3D = rig.wireless_knobs.wireless_volume
	if check(await aim(volume), "the cursor finds the volume knob"):
		var before: float = wireless.volume
		var db_before: float = wireless.speaker.volume_db
		await click()
		check(player._grab.active() and player._grab.target.part == volume, "a primary click grabs the volume knob")
		for step in 8: await drag(Vector2(0, 10))
		var partial: float = volume.rotation.x
		await click()
		check(not player._grab.active(), "the next click releases the volume knob")
		check(wireless.volume < before and wireless.speaker.volume_db < db_before, "turned down, the set is quieter")
		check(is_equal_approx(volume.rotation.x, partial), "released, the volume knob stays where the hand left it")
		await get_tree().process_frame
		check(device_footer().contains("VOL %d" % roundi(wireless.volume * 10.0)) and roundi(wireless.volume * 10.0) < roundi(before * 10.0),
				"the paper's footer shows the lower volume")
		observations.append({"volume_before": before, "volume_after": wireless.volume, "db_before": db_before, "db_after": wireless.speaker.volume_db})

	# --- stop: grab the play knob and turn it back ---------------------------
	if check(await aim(play), "the cursor finds the play knob again"):
		await click()
		for step in 20: await drag(Vector2(0, 12))
		await click()
		check(not wireless.playing and not wireless.heard() and is_equal_approx(play.rotation.x, 0.0), "turned back, the knob stops the set")

	# --- the controller: D-pad steps, A plays on no part, A grabs a part -----
	await rest_cursor()
	check(carrier.find_manipulation_target().is_empty(), "the cursor rests on no part")
	var page: int = carrier.device.teletype.page
	var at: int = wireless.selected
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(wireless.selected == mini(at + 1, records.size() - 1) and is_equal_approx(select.rotation.x, Wireless.SELECT_STEP * wireless.selected),
			"D-pad right steps the selector and turns its knob")
	await pad(JOY_BUTTON_DPAD_LEFT)
	check(wireless.selected == at, "D-pad left steps it back")
	check(carrier.device.teletype.page == page, "in the close look the D-pad does not turn the paper's page")
	await pad(JOY_BUTTON_A)
	check(wireless.playing and wireless.heard() and is_equal_approx(play.rotation.x, Wireless.PLAY_ANGLE), "A on no part plays")
	check(not player._grab.active(), "A on no part grabs nothing")
	if check(await aim(volume), "the cursor finds the volume knob for the controller"):
		await pad(JOY_BUTTON_A)
		check(player._grab.active() and player._grab.target.part == volume and wireless.playing, "A on a part grabs it and does not stop the set")
		await pad(JOY_BUTTON_B)
		check(not player._grab.active(), "B lets go of the knob")

	# --- R still switches power ---------------------------------------------
	await _tap_switch(KEY_R)
	check(not carrier.radio_is_powered() and not wireless.heard() and wireless.playing, "R switches power off; the set falls silent with play still down")
	check(not device_footer().contains("WIRELESS"), "unpowered, the footer carries no wireless line")
	await _tap_switch(KEY_R)
	check(carrier.radio_is_powered() and wireless.heard(), "R switches power on and the set rejoins the station")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("wireless_after.png"))
	finish()


func device_footer() -> String:
	return str(carrier.device.teletype.footer.text)


## Moves the free cursor to a corner of the view where no part is.
func rest_cursor() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(24, 24); motion.global_position = motion.position
	get_viewport().push_input(motion, true)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame


## A controller button, pressed and released. The press reaches the
## viewport's event handlers and the polled action state, as a pad does.
func pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		await get_tree().process_frame
		var event := InputEventJoypadButton.new()
		event.button_index = button; event.pressed = pressed; event.device = 0
		get_viewport().push_input(event, true)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await RenderingServer.frame_post_draw
	await get_tree().physics_frame
	await get_tree().process_frame


func finish() -> void:
	if done: return
	var failed: Array[String] = []
	for entry: Dictionary in contract_checks:
		if not bool(entry.ok): failed.append(str(entry.label))
	var sources := {}
	for path: String in ["res://tests/service_set_wireless_test.gd", "res://tests/companion_world_hand_bench.gd",
			"res://tests/service_set_hand_test.gd", "res://scripts/device/service_set_wireless.gd",
			"res://scripts/device/service_set_hand.gd", "res://scripts/device/companion_world_carrier.gd",
			"res://scripts/device/companion_mechanism.gd", "res://scripts/device/service_set_carrier.gd",
			"res://scripts/input/input_actions.gd", "res://scripts/player/player_controller.gd",
			"res://scripts/player/constrained_grab.gd", "res://scripts/audio/orison_v2_music_library.gd",
			"res://scripts/audio/orison_v2_broadcast.gd"]:
		sources[path.replace("res://", "game/")] = FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text()
	var status := "PASS" if failed.is_empty() else "FAIL"
	var receipt := {
		"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2", "production_runtime": false,
		"scope": "The service set's wireless knobs (radio_player_form_20261129): the production companion carrier, ServiceSetHand, PlayerController and ConstrainedGrab with the production record library and house broadcast. Real primary clicks grab the selector, play and volume knobs, real mouse motion turns them within their detents and limits, and the next click releases them; real controller D-pad, A and B events; the real R key on power. Stand-in floor world, not a composed V2 building; audio is checked as the speaker's stream and broadcast state, not heard; no physical controller; no human acceptance.",
		"execution": {"completed": true, "exit_code": 0 if failed.is_empty() else 1, "timed_out": false,
			"elapsed_s": (Time.get_ticks_msec() - started_msec) / 1000.0},
		"source": {"test_path": "game/tests/service_set_wireless_test.gd",
			"test_sha256": sources["game/tests/service_set_wireless_test.gd"], "test_sources": sources},
		"status": status, "contracts": {"wireless_knobs": {"executed": true, "checks": contract_checks.size(),
			"failures": failed.size(), "status": status}},
		"checks": contract_checks, "failures": failed, "observations": observations,
	}
	var file := FileAccess.open(directory.path_join("service_set_wireless_runtime_contract.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(receipt, "\t"))
		file.close()
	print("SERVICE SET WIRELESS: ", status, " ", contract_checks.size(), " checks, ", failed.size(), " failures")
	super.finish()
