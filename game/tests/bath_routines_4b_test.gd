extends Node
## 4B's bathroom routines (order w08ad0bec7a55, slice B): the real hand, through the
## player controller's own grab, motion and release, takes the toothbrush and the
## tube of dental cream from the tumbler, lifts the soap with and without the tap
## running, takes a sleeping pill from the open mirror cabinet, draws a sheet of
## paper, and sits on the toilet only with its lid up. The pill count is kept in the
## validated save and makes Lily drowsy for the sleep warning. Other flats keep
## their fixed bathrooms. SHOT_DIR, if set, receives review frames.
const Selector := preload("res://scripts/building/building_root_selector.gd")
const Routines := preload("res://scripts/props/bath_routines_4b.gd")
const SeatGestures := preload("res://scripts/player/seat_gestures.gd")
var checks := 0
var failures: Array[String] = []
var world: Node
var player: PlayerController
var routines: Node
var prior: Dictionary = {}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("BATH ROUTINES 4B: " + label)


func _ready() -> void:
	call_deferred("run")


func _capture(name: String) -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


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


## Where a player aims: the brush and tube stand in the tumbler, so their exposed tops,
## not their hidden middles; every other piece at its centre.
func _visible_point(piece: Node3D, kind: String) -> Vector3:
	if kind not in ["toothbrush", "tooth_tube"]:
		return piece.global_position
	var box := AABB()
	var first := true
	for draw: Node in piece.find_children("*", "MeshInstance3D", true, false):
		var world_box: AABB = (draw as MeshInstance3D).global_transform * (draw as MeshInstance3D).get_aabb()
		box = world_box if first else box.merge(world_box)
		first = false
	var centre := box.get_center()
	return Vector3(centre.x, box.end.y - 0.02, centre.z)


## Stands the player a step back from `target` along `away` (flat), eyes on it.
func _stand(target: Vector3, away: Vector3, distance := 0.62) -> void:
	var flat := Vector3(away.x, 0.0, away.z).normalized()
	var floor_y := (routines.adapter.resolve("F04_4B_SINK_01") as Node3D).global_position.y
	player.global_position = Vector3(target.x, floor_y, target.z) + flat * distance
	await get_tree().physics_frame
	player.camera.look_at(target)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Field-slip copies carrying Lily's drowsy line (p4b_pill_drowsy_line_20261204).
func _drowsy_slips() -> int:
	var device: Variant = player.carried_device.get("device") if is_instance_valid(player.carried_device) else null
	var teletype: Variant = device.get("teletype") if device is Node else null
	if teletype is not Node:
		return -1
	var found := 0
	for record: Dictionary in teletype.reports:
		var text := " ".join(record.get("pages", [])).replace("\n", " ")
		while text.contains("  "):
			text = text.replace("  ", " ")
		if text.to_lower().contains("heavy now. better be near the bed."):
			found += 1
	return found


func _drag(done: Callable, steps: int, px: float) -> int:
	var used := 0
	for i in steps:
		if bool(done.call()):
			break
		var guide: Dictionary = player._grab.guide(player._grab.target)
		var direction: Vector2 = guide.get("direction", Vector2.UP)
		var motion := InputEventMouseMotion.new()
		motion.relative = direction * px
		var was_held: bool = player._grab.active()
		player._unhandled_input(motion)
		await get_tree().process_frame
		used += 1
		if was_held and not player._grab.active():
			print("BATH ROUTINES 4B: hand dropped at step %d (hand '%s', travel %s, guide %s, last hit %s)" % [
				used, routines.get("_hand"), routines.get("_travel"), guide, player._grab.get("last_hit")])
	if not bool(done.call()):
		print("BATH ROUTINES 4B: drag ended short (held %s, hand '%s', travel %s, gesture '%s')" % [
			player._grab.active(), routines.get("_hand"), routines.get("_travel"), routines.get("_gesture")])
	return used


func _wait_gesture(seconds := 3.0) -> void:
	var left := seconds
	while left > 0.0 and not str(routines.get("_gesture")).is_empty():
		await get_tree().process_frame
		left -= get_process_delta_time()


## Aim at a routine piece, take it, drag to the end of its travel, let go.
func _routine(kind: String, label: String, capture_mid := "") -> Dictionary:
	var piece: Node3D = routines.pieces.get(kind)
	check(piece != null, label + ": the piece exists")
	if piece == null:
		return {}
	var room := (routines.adapter.resolve("F04_4B_SINK_01") as Node3D).global_basis.z
	if kind == "paper":
		room = (routines.adapter.resolve("4B_wc") as Node3D).global_basis.x
	var point := _visible_point(piece, kind)
	await _stand(point, -room if kind != "paper" else room)
	var aimed: Dictionary = player._grab.find_target()
	if aimed.get("owner") != routines:
		# Try the other side of the fixture before calling it a miss.
		await _stand(point, room if kind != "paper" else -room)
		aimed = player._grab.find_target()
	check(aimed.get("owner") == routines and aimed.get("part") == piece, label + ": the reticle resolves the piece itself")
	if aimed.get("owner") != routines:
		var hit: Dictionary = player._grab.call("_ray_hit") if player._grab.has_method("_ray_hit") else {}
		var seen: Dictionary = player._grab.last_hit
		print("BATH ROUTINES 4B: aim at %s from %s found %s; ray hit %s at %s; device raised %s, card printing %s" % [
			point, player.camera.global_position, aimed.get("owner"),
			str(seen.get("collider", "nothing")) + " (" + (str((seen.collider as Node).get_path()) if seen.get("collider") is Node else "") + ")",
			seen.get("position", "-"), player.get("_device_raised"), player.telegram_hud.get("_presenting") if player.telegram_hud != null else "-"])
		return {}
	_click()
	check(player._grab.active() and routines.get("_hand") == kind, label + ": primary click takes it")
	var used := await _drag(func(): return routines.get("_gesture_done").has(kind), 400, 5.0)
	print("BATH ROUTINES 4B: %s reached its end in %d motion events" % [kind, used])
	if not capture_mid.is_empty() and str(routines.get("_gesture")) == kind:
		for i in 20: await get_tree().process_frame
		await _capture(capture_mid)
	await _wait_gesture()
	_click()
	check(not player._grab.active() and routines.get("_hand") == "", label + ": the next click lets go")
	for i in 4: await get_tree().process_frame
	return routines.counts.duplicate()


func run() -> void:
	prior = {"path": RealityState.save_path, "persistent": RealityState.persistence_enabled,
		"frozen": CampaignTime._frozen_for_tests, "mode": GameBoot.launch_mode}
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	GameBoot.settings.weather_network_enabled = false
	CampaignTime.set_frozen_for_tests(true)
	check(CampaignClock.new().configure_date(1928, 11, 10, 8 * 60), "seeded campaign morning")
	Selector.reset_for_tests("v2")
	world = (load(Selector.scene_path()) as PackedScene).instantiate()
	add_child(world)
	while world.startup_ms <= 0.0 and not world.startup_failed:
		await get_tree().process_frame
	check(not world.startup_failed and world.player != null, "composed V2 starts")
	if world.startup_failed or world.player == null:
		_finish(); return
	player = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	routines = world.find_child("BathRoutines4B", true, false)
	check(routines != null, "4B's bath routines are mounted")
	if routines == null:
		_finish(); return
	for i in 240:
		if routines.ready_ok: break
		await get_tree().process_frame
	check(routines.ready_ok, "every routine piece is bound: %s" % [routines.errors])
	if not routines.ready_ok:
		_finish(); return
	check(world.find_children("BathRoutines4B", "", true, false).size() == 1, "one routines owner in the building")
	for kind: String in ["toothbrush", "tooth_tube", "soap", "pills", "paper"]:
		check(routines.pieces.has(kind), "piece bound: " + kind)

	# The shelf as the player first finds it.
	var shelf := routines.adapter.resolve("4B_bath_shelf") as Node3D
	var tumbler: Vector3 = shelf.to_global(Routines.TUMBLER)
	await _closeup("shelf_at_rest", tumbler + shelf.global_basis.z * -0.45 + Vector3.UP * 0.16, tumbler + Vector3.UP * 0.05)

	# Brushing: the brush to the mouth, and the paste.
	var counts := await _routine("toothbrush", "toothbrush", "brushing")
	check(int(counts.get("brushed", 0)) == 1, "lifting the brush out brushes once")
	check((routines.pieces.toothbrush as Node3D).transform.is_equal_approx(routines._rest.toothbrush), "the brush goes back in the tumbler")
	counts = await _routine("tooth_tube", "tooth tube")
	check(int(counts.get("pasted", 0)) == 1, "lifting the tube squeezes it once")

	# Washing: no lather without water.
	var sink := routines.adapter.resolve("F04_4B_SINK_01") as Node3D
	sink.call("set_valve_opening", 0, 0.0)
	sink.call("set_valve_opening", 1, 0.0)
	counts = await _routine("soap", "soap, dry basin")
	check(int(counts.get("washed", 0)) == 0, "the soap lathers nothing with the taps shut")
	sink.call("set_valve_opening", 1, 0.7)
	for i in 10: await get_tree().process_frame
	counts = await _routine("soap", "soap, tap running", "washing")
	check(int(counts.get("washed", 0)) == 1, "with the cold tap running the hands are washed")
	sink.call("set_valve_opening", 1, 0.0)

	# The pills: the cabinet must be open; one pill, kept, and drowsy.
	var cabinet := routines.adapter.resolve("F04_4B_MIRROR_01") as Node3D
	check(cabinet.inventory_names().has("sleeping pills"), "4B's cabinet holds the sleeping pills")
	cabinet.call("set_door_open", false, 0.0)
	for i in 30: await get_tree().process_frame
	check(routines.grip("pills").begin.call() == false, "the bottle cannot be taken through a shut door")
	cabinet.call("set_door_open", true, 0.0)
	for i in 30: await get_tree().process_frame
	check(Routines.state().pills == Routines.FULL_PILLS and not Routines.drowsy(), "a full bottle and no drowsiness before")
	check(_drowsy_slips() == 0 and int(routines.counts.drowsy_slips) == 0,
		"no drowsy slip prints before a pill (brushing, washing and the rest print none)")
	counts = await _routine("pills", "sleeping pills", "pill")
	check(int(counts.get("pills_taken", 0)) == 1, "one pill is taken")
	for i in 300:
		if _drowsy_slips() > 0: break
		await get_tree().process_frame
	for i in 120: await get_tree().process_frame
	check(_drowsy_slips() == 1 and int(routines.counts.drowsy_slips) == 1,
		"the pill prints Lily's line once on the field slip: %d" % _drowsy_slips())
	check(int(Routines.state().pills) == Routines.FULL_PILLS - 1, "the bottle holds one fewer: %s" % [Routines.state()])
	check(Routines.drowsy(), "Lily is drowsy after the pill")
	check(Routines.valid(RealityState.data.get("bath_routines")), "the kept pills pass the save document's shape")
	check(Routines.valid(JSON.parse_string(JSON.stringify(RealityState.data.get("bath_routines")))),
		"the kept pills still pass after the save file's JSON round trip")
	RealityState.data.bath_routines = {"pills": 0, "drowsy": false}
	routines._gesture_done.erase("pills")
	counts = await _routine("pills", "empty bottle")
	check(int(counts.get("pills_taken", 0)) == 1 and not Routines.drowsy(), "an empty bottle gives no pill")
	for i in 120: await get_tree().process_frame
	check(_drowsy_slips() == 1, "an empty bottle prints no second slip")
	cabinet.call("set_door_open", false, 0.0)

	# The paper.
	counts = await _routine("paper", "toilet paper", "")
	check(int(counts.get("sheets", 0)) == 1, "a sheet is drawn and torn off")

	# The toilet: a seat only with its lid up and its seat down, and only in 4B.
	var seats: Node = world.seat_gestures
	check(seats.seats.has(SeatGestures.TOILET_SEAT), "4B's toilet is registered as a seat")
	var other_toilets := 0
	for identity: String in seats.seats:
		if identity.ends_with("_wc_seat") and identity != SeatGestures.TOILET_SEAT:
			other_toilets += 1
	check(other_toilets == 0, "no other flat's toilet became a seat")
	var toilet := routines.adapter.resolve("4B_wc") as Node3D
	var sit_point: Vector3 = (seats.seats[SeatGestures.TOILET_SEAT].area as Node3D).global_position
	player.global_position = Vector3(sit_point.x, toilet.global_position.y, sit_point.z) + toilet.global_basis.z * -0.55
	await get_tree().physics_frame
	var snapshot: Dictionary = toilet.call("mechanism_snapshot")
	print("BATH ROUTINES 4B: toilet lid %.2f seat %.2f" % [float(snapshot.RaisedLid), float(snapshot.SeatHinge)])
	check(not seats._grip(SeatGestures.TOILET_SEAT).is_empty(), "with the lid up and the seat down the toilet is offered")
	var seat_part: Node3D = toilet.parts.SeatHinge
	var seat_rest := seat_part.rotation.x
	toilet._held = "SeatHinge"
	toilet._move_part("SeatHinge", deg_to_rad(80))
	toilet._held = ""
	check(seats._grip(SeatGestures.TOILET_SEAT).is_empty(), "with the seat raised it is not offered")
	toilet._held = "SeatHinge"
	toilet._move_part("SeatHinge", seat_rest)
	toilet._held = ""
	player.camera.look_at(sit_point)
	await get_tree().physics_frame
	var aimed: Dictionary = player._grab.find_target()
	check(aimed.get("owner") == seats, "the reticle offers the toilet seat")
	if aimed.get("owner") == seats:
		_click()
		await _drag(func(): return seats.travel >= 0.99, 300, 4.0)
		_click()
		for i in 30: await get_tree().process_frame
		check(seats.sitting() and seats.seat_id == SeatGestures.TOILET_SEAT, "the hand lowers the body onto the toilet")
		await _capture("seated")
	_finish()


func _finish() -> void:
	RealityState.save_path = prior.get("path", RealityState.save_path)
	RealityState.persistence_enabled = prior.get("persistent", RealityState.persistence_enabled)
	CampaignTime.set_frozen_for_tests(bool(prior.get("frozen", false)))
	GameBoot.launch_mode = prior.get("mode", GameBoot.launch_mode)
	print("BATH ROUTINES 4B RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	for f in failures:
		print("  [FAIL] ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
