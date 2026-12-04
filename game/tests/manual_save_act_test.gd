extends Node
## The manual save as an act in 4B (order w1f8b8a77ed18): the real hand turns
## the bedside alarm's winding key one full turn and presses the desk dater's
## plunger home, through the player controller's own grab, motion and release.
## Each keeps the day through RealityState.save_game() and prints its slip; the
## clock's alarm hand goes to morning and the day-book shows the stamped date,
## reading the right way from the desk. Then the save is reloaded from disk and
## the rebuilt world must show the same state. A blocked save takes no grip.
const Selector := preload("res://scripts/building/building_root_selector.gd")
const SAVE_PATH := "user://manual_save_act_test.json"
var checks := 0
var failures: Array[String] = []
var world: Node
var player: PlayerController
var prior: Dictionary = {}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("MANUAL SAVE ACT: " + label)


func _ready() -> void:
	call_deferred("run")


func _world() -> bool:
	Selector.reset_for_tests("v2")
	world = (load(Selector.scene_path()) as PackedScene).instantiate()
	add_child(world)
	while world.startup_ms <= 0.0 and not world.startup_failed:
		await get_tree().process_frame
	check(not world.startup_failed and world.player != null, "composed V2 starts")
	if world.startup_failed or world.player == null:
		return false
	player = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	for i in 10: await get_tree().process_frame
	return true


func _prop(kind: String) -> ManualSaveProp:
	return world.find_child("ManualSave_" + kind, true, false) as ManualSaveProp


func _capture(name: String) -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


## A review-only close-up from its own camera (the player's view keeps its hand).
func _closeup(name: String, eye: Vector3, target: Vector3) -> void:
	if OS.get_environment("SHOT_DIR").is_empty():
		return
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.global_position = eye
	cam.look_at(target)
	cam.make_current()
	await _capture(name)
	cam.queue_free()
	player.camera.make_current()


func _click() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	player._unhandled_input(click)


## The next click lets go of a held part. With nothing held, a click at the desk
## would sit the player down, so a lost grip is reported and nothing is clicked.
func _let_go() -> void:
	var held: bool = player._grab.active()
	check(held, "the part is still in the hand when let go")
	if held:
		_click()


## Stands the player on a layout stance, eyes on the target, as a player would.
func _aim(target: Vector3, stance_id: String) -> void:
	var stance := world.adapter.root.get_node_or_null(stance_id) as Node3D
	check(stance != null, "layout stance " + stance_id)
	if stance == null:
		return
	player.global_position = stance.global_position
	await get_tree().physics_frame
	player.camera.look_at(target)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Drags along the reticle's own guide until `done` or the step budget runs out.
func _drag(done: Callable, steps: int, px: float) -> int:
	var used := 0
	for i in steps:
		if bool(done.call()):
			break
		var guide: Dictionary = player._grab.guide(player._grab.target)
		var direction: Vector2 = guide.get("direction", Vector2.DOWN)
		var motion := InputEventMouseMotion.new()
		motion.relative = direction * px
		player._unhandled_input(motion)
		await get_tree().process_frame
		used += 1
	return used


## The save and every artifact the storage keeps beside it. A primary removed
## without its backup and journal is, correctly, a save needing recovery.
func _clear_save() -> void:
	for suffix: String in ["", ".bak", ".txn", ".tmp"]:
		if FileAccess.file_exists(SAVE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH + suffix))


func run() -> void:
	prior = {"path": RealityState.save_path, "persistent": RealityState.persistence_enabled,
		"frozen": CampaignTime._frozen_for_tests, "mode": GameBoot.launch_mode}
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	RealityState.save_path = SAVE_PATH
	_clear_save()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	GameBoot.settings.weather_network_enabled = false
	CampaignTime.set_frozen_for_tests(true)
	check(CampaignClock.new().configure_date(1928, 11, 10, 20 * 60), "seeded campaign evening")
	if not await _world():
		_finish(); return
	var alarm := _prop("bedside_alarm")
	var ledger := _prop("day_ledger")
	check(alarm != null and alarm.ready_ok, "the alarm clock stands on the 4B nightstand")
	check(ledger != null and ledger.ready_ok, "the day-book and dater stand on the 4B desk")
	if alarm == null or ledger == null or not alarm.ready_ok or not ledger.ready_ok:
		_finish(); return
	check(absf(alarm.alarm_hand_minutes()) < 1.0 or absf(alarm.alarm_hand_minutes() - 720.0) < 1.0, "an unset alarm hand stands at twelve")
	check(ledger.impression_text().is_empty(), "the page carries no stamp before one is pressed")
	# At rest the clock keeps campaign time: eight in the evening.
	check(absf(alarm.hand_minutes("HourHand") - 480.0) < 2.0, "the hour hand reads eight: %.1f" % alarm.hand_minutes("HourHand"))
	check(alarm.hand_minutes("MinuteHand") < 2.0 or alarm.hand_minutes("MinuteHand") > 718.0, "the minute hand reads the hour: %.1f" % alarm.hand_minutes("MinuteHand"))

	# A blocked save takes no grip: nothing is half done.
	RealityState.save_write_blocked = true
	check(not bool(alarm.key_grip().begin.call()) and not bool(ledger.plunger_grip().begin.call()),
			"with the save latched shut the key and the plunger refuse the hand")
	RealityState.save_write_blocked = false

	# The bedside: turn the winding key one full turn by hand.
	var key: Node3D = alarm.pivots.WindKey
	await _aim(key.global_position, "F04_B_BEDSIDE_RETURN")
	var aimed: Dictionary = player._grab.find_target()
	check(aimed.get("owner") == alarm and aimed.get("part") == key, "the reticle resolves the winding key itself")
	_click()
	check(player._grab.active() and alarm._hand, "primary click takes the key without turning it")
	var saves_before := FileAccess.file_exists(SAVE_PATH)
	var used := await _drag(func(): return bool(ManualSaveProp.saved_state().alarm_set), 900, 6.0)
	print("MANUAL SAVE ACT: key turned in %d motion events" % used)
	check(alarm.last_save_ok, "a full turn keeps the day through RealityState.save_game()")
	if not alarm.last_save_ok:
		print("MANUAL SAVE ACT: save refused: ", JSON.stringify(RealityState.last_save_result()), " blocked=", RealityState.save_write_blocked,
			" path=", RealityState.save_path, " notice=", JSON.stringify(RealityState.get("_player_notice")))
	check(not saves_before and FileAccess.file_exists(SAVE_PATH), "the save is written to disk by the act")
	check(alarm.last_slip_printed, "the bed slip comes out of the field-slip printer")
	if not alarm.last_slip_printed:
		var dev: Variant = player.carried_device
		var device: Variant = dev.get("device") if is_instance_valid(dev) else null
		var teletype: Variant = device.get("teletype") if device is Node else null
		print("MANUAL SAVE ACT: printer call_locked=%s device=%s has_print=%s teletype=%s accepts=%s direct=%s" % [player.call_locked,
			dev, is_instance_valid(dev) and dev.has_method("print_telegram_card"), teletype,
			teletype.call("accepts_low_priority_copy") if teletype is Node and teletype.has_method("accepts_low_priority_copy") else "n/a",
			dev.call("print_telegram_card", ManualSaveProp.BED_SLIP.duplicate(true)) if is_instance_valid(dev) else "n/a"])
	check(absf(alarm.alarm_hand_minutes() - ManualSaveProp.MORNING_MINUTE) < 1.0, "the alarm hand stands at half past six")
	check(bool(ManualSaveProp.saved_state().alarm_set), "the set alarm is kept")
	_click()
	check(not player._grab.active() and not alarm._hand, "the next click lets go of the key")
	player.camera.look_at(alarm.global_position + Vector3.UP * 0.08)
	await _capture("bedside_alarm_after_turn")
	var dial := alarm.to_global(Vector3(0.0, 0.074, 0.02))
	await _closeup("bedside_alarm_closeup", dial + alarm.global_basis.z * 0.32 + Vector3.UP * 0.12, dial)

	# The desk: press the dater's plunger home onto the page.
	var plunger: Node3D = ledger.pivots.Plunger
	var stance: Node3D = world.adapter.root.get_node_or_null("F04_B_MONITOR_STANCE")
	var knob := plunger.global_position + Vector3.UP * 0.105
	await _aim(knob, "F04_B_MONITOR_STANCE")
	aimed = player._grab.find_target()
	check(aimed.get("owner") == ledger and aimed.get("part") == plunger, "the reticle resolves the dater's plunger")
	if aimed.get("owner") != ledger:
		var cam := player.camera
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + (knob - cam.global_position) * 2.0)
		q.collide_with_areas = true
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		print("MANUAL SAVE ACT: plunger aim from %s to %s hits %s; target %s; areas under plunger %d" % [cam.global_position, knob,
			str(world.get_path_to(hit.collider)) if hit.has("collider") else "nothing", aimed.get("owner"),
			plunger.find_children("*", "Area3D", true, false).size()])
		for a in plunger.find_children("*", "CollisionShape3D", true, false):
			print("MANUAL SAVE ACT:   plunger shape at ", (a as Node3D).global_position, " size ", (a as CollisionShape3D).shape.size)
	_click()
	check(player._grab.active() and ledger._hand, "primary click takes the plunger")
	used = await _drag(func(): return not str(ManualSaveProp.saved_state().stamped_day).is_empty(), 200, 4.0)
	print("MANUAL SAVE ACT: plunger pressed in %d motion events" % used)
	check(ledger.last_save_ok, "pressing home keeps the day through RealityState.save_game()")
	check(ledger.last_slip_printed, "the desk slip comes out of the field-slip printer")
	check(ledger.impression_text() == "10 NOV 1928", "the page shows the campaign date: " + ledger.impression_text())
	_click()
	for i in 30: await get_tree().process_frame
	check(ledger._plunger_travel < 0.0005, "released, the plunger springs back")
	player.camera.look_at(ledger.global_position + Vector3.UP * 0.03)
	await _capture("desk_ledger_after_stamp")
	if ledger._impression != null:
		var page := ledger._impression.global_position
		var toward := (stance.global_position - page).slide(Vector3.UP).normalized() if stance != null else ledger.global_basis.z
		await _closeup("desk_stamp_closeup", page + toward * 0.16 + Vector3.UP * 0.22, page)
	var label: Label3D = ledger._impression
	if label != null and stance != null:
		var away := (label.global_position - stance.global_position).slide(Vector3.UP).normalized()
		check(label.global_basis.y.normalized().dot(away) > 0.95 and label.global_basis.z.normalized().dot(Vector3.UP) > 0.99,
				"the stamped date lies on the page and reads the right way from the desk")
	await _inkstand()

	# Save, reload from disk, and compare what was kept.
	var kept: Dictionary = (RealityState.data.get("manual_save", {}) as Dictionary).duplicate(true)
	check(kept == {"alarm_set": true, "stamped_day": "1928-11-10"}, "the kept state: " + JSON.stringify(kept))
	var saved_text := JSON.stringify(RealityState.data)
	world.shutdown_for_tests()
	world.free()
	world = null
	await get_tree().process_frame
	RealityState.load_game()
	check(str(RealityState.load_status().status) == "loaded" and not RealityState.save_write_blocked, "the disk loader accepts the manual save")
	check(RealityState.data.get("manual_save") == kept, "the reloaded campaign carries the same manual save state")
	var saved_data: Dictionary = {}
	var on_file: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if on_file is Dictionary:
		saved_data = on_file.get("data", on_file) if on_file.get("data") is Dictionary else on_file
	var differing: Array = []
	for k in saved_data.keys() + RealityState.data.keys():
		if not differing.has(k) and JSON.stringify(saved_data.get(k)) != JSON.stringify(RealityState.data.get(k)):
			differing.append(k)
	print("MANUAL SAVE ACT: keys differing after reload: ", differing)
	for k in differing:
		print("MANUAL SAVE ACT:   ", k, " saved=", JSON.stringify(saved_data.get(k)).left(240), " loaded=", JSON.stringify(RealityState.data.get(k)).left(240))
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if on_disk is Dictionary:
		print("MANUAL SAVE ACT: save file top-level keys: ", (on_disk as Dictionary).keys().slice(0, 40))
	check(differing.is_empty(), "the reloaded campaign data matches what the act saved")
	if await _world():
		alarm = _prop("bedside_alarm")
		ledger = _prop("day_ledger")
		check(alarm != null and absf(alarm.alarm_hand_minutes() - ManualSaveProp.MORNING_MINUTE) < 1.0, "rebuilt, the alarm hand still stands at morning")
		check(ledger != null and ledger.impression_text() == "10 NOV 1928", "rebuilt, the page still shows the stamped date")
	_finish()


## The inkstand beside the day-book (p4b_desk_after_terminal_20261203): the same
## hand lifts the inkwell's lid, rolls the rocker blotter and lifts the pen, each
## through grab, motion and release, and each settles as it physically would.
func _inkstand() -> void:
	var stand := world.find_child("DeskInkstand", true, false) as DeskInkstandProp
	check(stand != null and stand.ready_ok, "the inkstand stands on the 4B desk")
	if stand == null or not stand.ready_ok:
		return
	var desk := stand.get_parent() as Node3D
	var local: Vector3 = desk.to_local(stand.global_position)
	check(local.x > 0.06 and local.z > 0.15, "the inkstand is at the back of the desk, clear of the day-book")
	var lid: Node3D = stand.pivots.Lid
	# The lid's front edge, away from its knuckle, where a thumb lifts it.
	await _aim(lid.to_global(Vector3(0, 0.004, 0.030)), "F04_B_MONITOR_STANCE")
	var aimed: Dictionary = player._grab.find_target()
	check(aimed.get("owner") == stand and aimed.get("part") == lid, "the reticle resolves the inkwell's lid")
	_click()
	check(player._grab.active() and stand._hand == "Lid", "primary click takes the lid")
	var used := await _drag(func(): return stand.lid_angle > DeskInkstandProp.LID_UPRIGHT + 0.15, 200, 4.0)
	print("MANUAL SAVE ACT: inkwell lid lifted to %.2f rad in %d motion events" % [stand.lid_angle, used])
	_let_go()
	for i in 40: await get_tree().process_frame
	check(is_equal_approx(stand.lid_angle, DeskInkstandProp.LID_OPEN), "let go past upright, the lid rests open on its stop")
	await _closeup("inkstand_lid_open", stand.global_position + (player.global_position - stand.global_position).slide(Vector3.UP).normalized() * 0.32 + Vector3.UP * 0.2, stand.global_position + Vector3.UP * 0.05)
	await _aim(lid.to_global(Vector3(0, 0.004, 0.030)), "F04_B_MONITOR_STANCE")
	_click()
	check(player._grab.active() and stand._hand == "Lid", "the open lid is taken again")
	used = await _drag(func(): return stand.lid_angle < 1.0, 200, -4.0)
	print("MANUAL SAVE ACT: inkwell lid lowered to %.2f rad in %d motion events" % [stand.lid_angle, used])
	_let_go()
	for i in 40: await get_tree().process_frame
	check(stand.lid_angle < 0.0001, "let go short of upright, the lid drops shut")
	var rocker: Node3D = stand.pivots.Rocker
	await _aim(rocker.global_position + Vector3.UP * 0.03, "F04_B_MONITOR_STANCE")
	aimed = player._grab.find_target()
	check(aimed.get("owner") == stand and aimed.get("part") == rocker, "the reticle resolves the rocker blotter")
	_click()
	check(player._grab.active() and stand._hand == "Rocker", "primary click takes the blotter")
	used = await _drag(func(): return absf(stand.rock_angle) > 0.15, 200, 4.0)
	print("MANUAL SAVE ACT: blotter rocked to %.2f rad in %d motion events" % [stand.rock_angle, used])
	check(absf(stand.rock_angle) > 0.15, "the blotter rocks on its foot")
	# The rocker's own vertices, not its bounding box: a turned box dips below the arc it bounds.
	var foot_low := INF
	for draw: MeshInstance3D in rocker.find_children("*", "MeshInstance3D", true, false):
		var to_stand: Transform3D = stand.global_transform.affine_inverse() * draw.global_transform
		for vertex: Vector3 in draw.mesh.get_faces():
			foot_low = minf(foot_low, (to_stand * vertex).y)
	var rocker_rest: Transform3D = rocker.get_meta("rest")
	check(foot_low > rocker_rest.origin.y - 0.0005, "rolling, the blotter's foot stays on the tray (lowest %.4f m)" % foot_low)
	_let_go()
	for i in 90: await get_tree().process_frame
	check(absf(stand.rock_angle) < 0.01, "let go, the blotter settles level")
	var pen: Node3D = stand.pivots.Pen
	await _aim(pen.global_position, "F04_B_MONITOR_STANCE")
	aimed = player._grab.find_target()
	check(aimed.get("owner") == stand and aimed.get("part") == pen, "the reticle resolves the dip pen")
	_click()
	check(player._grab.active() and stand._hand == "Pen" and not player._grab.holding_pickup(),
			"primary click takes the pen in the hand without carrying it off")
	for i in 30:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(0, -6)
		player._unhandled_input(motion)
		await get_tree().process_frame
	print("MANUAL SAVE ACT: pen lifted to %s" % stand.pen_offset)
	check(stand.pen_offset.y > 0.02, "the pen lifts out of its trough")
	check(stand.pen_offset.y <= DeskInkstandProp.PEN_LIFT + 0.0001 and stand.pen_offset.z >= -DeskInkstandProp.PEN_BACK - 0.0001,
			"the pen stays within reach of its tray")
	_let_go()
	for i in 60: await get_tree().process_frame
	check(stand.pen_offset.length() < 0.0001, "let go, the pen drops back into its trough")


func _finish() -> void:
	if world != null and is_instance_valid(world) and world.has_method("shutdown_for_tests"):
		world.shutdown_for_tests()
	_clear_save()
	RealityState.save_path = prior.get("path", RealityState.save_path)
	RealityState.persistence_enabled = prior.get("persistent", false)
	print("MANUAL SAVE ACT: %d checks, %d failed" % [checks, failures.size()])
	for f in failures: print("  FAIL ", f)
	if failures.is_empty(): print("MANUAL SAVE ACT TEST PASS")
	get_tree().quit(0 if failures.is_empty() else 1)
