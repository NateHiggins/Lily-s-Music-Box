extends Node
## Tardi's cartoon acting (slice E, order w0457191f3831; ruling p4b_tardi_animation). In the production V2 world,
## Tardi is set on the 4B floor beside the wake bed. Checks: the companion alone carries the acting; the slot's
## meal lanes carry it to the shader; a real set-off squashes before it stretches; a real startle is a big take that
## springs back; the acting never moves the animal. Windowed, it writes stills of each pose and frame strips of a
## real set-off and a real startle to SHOT_DIR for Lily.

const STRIP_FRAMES := 54
var failures: Array[String] = []
var checks := 0
var world: OrisonV2RuntimeRoot
var player: PlayerController
var controller: DreamCritterController
var directory := ""
var tardi: Dictionary
var peak_pose := Vector2.ZERO


func check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)
	return ok


func _ready() -> void:
	directory = OS.get_environment("SHOT_DIR")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _physics(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var selector := preload("res://scripts/building/building_root_selector.gd")
	selector.reset_for_tests("v2")
	world = (load(selector.scene_path()) as PackedScene).instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	if not check(not world.startup_failed and world.player != null, "the production V2 world starts with its player"):
		_finish()
		return
	player = world.player
	player.set_physics_process(false)
	for child: Node in world.get_children():
		if child is DreamCritterController and (child as DreamCritterController).companion != null:
			controller = child
	if controller == null:
		print("  diagnostic: root children %s" % [world.get_children().map(func(n: Node) -> String: return "%s:%s" % [n.name, n.get_class()])])
	if not check(controller != null and controller.companion != null, "Tardi's companion controller is mounted"):
		_finish()
		return
	var bed := world.find_child("4B_wake_bed", true, false) as Node3D
	if not check(bed != null, "the 4B wake bed is in the world"):
		_finish()
		return
	# Stand beside the bed so Tardi is born on the 4B floor there.
	var beside := bed.global_position + bed.global_basis.x * 1.1
	player.global_position = Vector3(beside.x, _floor_below(beside + Vector3.UP, bed.global_position.y), beside.z)
	for i in 240:
		await get_tree().physics_frame
		tardi = _tardi()
		if not tardi.is_empty():
			break
	if not check(not tardi.is_empty(), "Tardi is present"):
		_finish()
		return
	# Tardi may have been born where the player arrived; set it on the 4B floor at the bed's foot, facing the bed.
	var away := player.global_position - bed.global_position
	away.y = 0.0
	var spot := player.global_position + away.normalized() * 0.45
	var floor_y := _floor_below(spot + Vector3.UP, bed.global_position.y)
	check(absf(floor_y - player.global_position.y) < 0.05, "the spot is on the 4B floor, not on the bed (%.2f)" % floor_y)
	var tall := float(tardi.morph.tall)
	tardi.pos = Vector3(spot.x, floor_y + tall * 0.5, spot.z)
	tardi.up = Vector3.UP
	var facing := bed.global_position - spot
	facing.y = 0.0
	tardi.fwd = facing.normalized()
	tardi.leg_state = []
	await _physics(30)
	check((tardi.pos as Vector3).distance_to(spot) < 1.5, "Tardi stands on the 4B floor by the bed")

	var others := controller.critters.filter(func(c: Dictionary) -> bool:
		return int(c.id) != controller.companion.specimen_id and c.has("toon"))
	check(tardi.has("toon") and others.is_empty(), "only the companion carries cartoon acting")

	# The slot carries the acting to the shader's meal lanes.
	var toon: Variant = controller.companion.toon
	toon.squash = 0.4
	toon.lean = -0.5
	tardi.toon = Vector2(0.4, -0.5)
	controller._push()
	var slot := _slot_of(int(tardi.id))
	var meal: Vector4 = controller._meal[slot] if slot >= 0 else Vector4.ZERO
	check(is_equal_approx(meal.z, 0.4) and is_equal_approx(meal.w, -0.5),
			"the companion's slot carries squash and lean to the body shader (%s)" % meal)

	# A real set-off: anticipation sinks the body before the launch stretches it.
	controller.set_physics_process(false)
	_reset_toon()
	tardi.moving = false
	var squash_trace: Array[float] = []
	var start: Vector3 = tardi.pos
	toon.update(tardi, "explore", 1.0 / 60.0)
	tardi.moving = true
	for i in STRIP_FRAMES:
		toon.update(tardi, "explore", 1.0 / 60.0)
		squash_trace.append(float(toon.squash))
	var dip: float = squash_trace.min()
	var dip_at: int = squash_trace.find(dip)
	var peak: float = squash_trace.slice(dip_at).max()
	check(dip < -0.15 and dip_at < 12 and peak > 0.15,
			"setting off sinks first (%.2f) and then stretches (%.2f)" % [dip, peak])
	check((tardi.pos as Vector3).is_equal_approx(start), "the acting never moves the animal")

	# A real startle: a big take, held, then springing back through an overshoot to rest.
	_reset_toon()
	tardi.moving = false
	toon.update(tardi, "explore", 1.0 / 60.0)
	var take_trace: Array[float] = []
	var lean_trace: Array[float] = []
	for i in 300:
		toon.update(tardi, "retreat" if i < 70 else "explore", 1.0 / 60.0)
		take_trace.append(float(toon.squash))
		lean_trace.append(float(toon.lean))
	check(toon.last_take == "startle" and take_trace.max() > 0.45 and lean_trace.min() < -0.4,
			"a startle is a big take: tall (%.2f) and rearing (%.2f)" % [take_trace.max(), lean_trace.min()])
	var crouch: float = take_trace.slice(0, 9).min()
	var peak_at: int = take_trace.find(take_trace.max())
	check(crouch < -0.3 and peak_at > 9, "the startle crouches first (%.2f) before the take peaks" % crouch)
	check(take_trace.slice(peak_at, 70).min() < 0.0, "after the take it ducks into a squash")
	var crossings := 0
	for i in range(peak_at + 1, take_trace.size()):
		if signf(take_trace[i]) != signf(take_trace[i - 1]):
			crossings += 1
	check(crossings >= 3, "it wobbles through the settle (%d crossings)" % crossings)
	peak_pose = Vector2(take_trace[peak_at], lean_trace[peak_at])
	check(absf(take_trace[-1]) < 0.05 and absf(lean_trace[-1]) < 0.08, "and settles back to rest")
	controller.set_physics_process(true)

	if not directory.is_empty() and DisplayServer.get_name() != "headless":
		await _capture()
	_finish()


func _reset_toon() -> void:
	var toon: Variant = controller.companion.toon
	toon.squash = 0.0
	toon.lean = 0.0
	toon._squash_v = 0.0
	toon._lean_v = 0.0
	toon._hold = 0.0
	toon._pending = ""
	toon._was_moving = false
	toon._was_state = "explore"


func _tardi() -> Dictionary:
	for c: Dictionary in controller.critters:
		if int(c.id) == controller.companion.specimen_id:
			return c
	return {}


func _slot_of(id: int) -> int:
	# _push writes slots nearest-first; with one creature in view the companion is slot 0, but search to be sure.
	for i in controller.critters.size():
		if int(controller.critters[i].id) == id:
			var eye := controller._eye_position()
			var order := controller.critters.duplicate()
			order.sort_custom(func(a, b): return eye.distance_squared_to(a.pos) < eye.distance_squared_to(b.pos))
			var slot := 0
			for c: Dictionary in order:
				if int(c.id) == id:
					return slot
				slot += 2 if bool(c.get("twin", false)) else 1
	return -1


## Stills of each pose, held, and strips of a real set-off and a real startle.
func _capture() -> void:
	controller.set_physics_process(false)
	var camera := player.camera
	var at: Vector3 = tardi.pos
	var up: Vector3 = tardi.up
	var fwd: Vector3 = tardi.fwd
	var side := up.cross(fwd).normalized()
	camera.global_position = at + side * 0.8 + fwd * 0.3 + up * 0.3
	camera.look_at(at + up * 0.05, Vector3.UP)
	# Keep Tardi left of centre, clear of the carried teletype drawn at the lower right.
	camera.look_at(at + up * 0.05 + camera.global_basis.x * 0.28, Vector3.UP)
	await _frames(20)
	for pose: Array in [["rest", 0.0, 0.0], ["squash", -0.58, 0.0], ["stretch", 0.95, 0.0],
			["take_rear", 0.8, -1.0], ["lean_in", 0.2, 1.0], ["startle_peak", peak_pose.x, peak_pose.y]]:
		tardi.toon = Vector2(float(pose[1]), float(pose[2]))
		controller._push()
		await _frames(4)
		_save("tardi_%s.png" % pose[0])
	var toon: Variant = controller.companion.toon
	for strip: Array in [["setoff", "explore", true], ["startle", "retreat", false]]:
		_reset_toon()
		tardi.moving = false
		toon.update(tardi, "explore", 1.0 / 60.0)
		tardi.moving = bool(strip[2])
		for i in STRIP_FRAMES:
			toon.update(tardi, str(strip[1]) if i < 24 else "explore", 1.0 / 60.0)
			controller._push()
			await _frames(1)
			if i % 3 == 0:
				_save("tardi_%s_%02d.png" % [strip[0], i])
	tardi.moving = false
	controller.set_physics_process(true)


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(directory.path_join(name))


func _floor_below(point: Vector3, fallback: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 3.0)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() and (hit.normal as Vector3).y > 0.7 else fallback


func _finish() -> void:
	print("[TARDI TAKES] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
