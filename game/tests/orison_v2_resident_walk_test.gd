extends Node
## Any resident's walking body in the production V2 root
## (design/ORISON_RESIDENT_BODIES_2026-10-25.md). RESIDENT names them; their
## route file (res://data/orison_v2/<resident>_routine.json) is composed the
## way the runtime composes a registered one, and they walk a tour of every
## place it names, home between each, without a teleport, a block or their
## capsule ever overlapping a door leaf. Unit leaves opened for passage stay
## open until explicitly operated. Windowed: the runtime refuses headless.
## RESIDENT_WALK_BATCH maps resident IDs to comma-separated destinations in one world.

const ResidentRoute := preload("res://scripts/characters/orison_v2_resident_route.gd")
const BodegaAdmission := preload("res://scripts/building/bodega_admission.gd")
const BODEGA_FULL := "bodega capacity: hold upstream vertex"
const BODEGA_TEST_WAIT := "resident walk bodega turnover"
var failures: Array[String] = []
var _route: Node3D
var _metres := 0.0
var _resident := ""
var _walk_destinations: PackedStringArray
var _opened_doors: Dictionary = {}


func _check(label: String, ok: bool) -> void:
	print("RESIDENT WALK: ", label, " = ", ok)
	if not ok:
		failures.append(label)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_route) or _route.actor == null:
		return
	for door: DoorProp in _route._door_passages:
		if is_instance_valid(door) and bool(_route._door_passages[door].opened):
			_opened_doors[door] = true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _route._capsule
	query.collision_mask = 1
	query.transform.origin = _route.actor.global_position + Vector3.UP * (.25 + _route._capsule.height * .5)
	for hit: Dictionary in _route.actor.get_world_3d().direct_space_state.intersect_shape(query, 16):
		for door: DoorProp in _route._doors:
			if is_instance_valid(door) and hit.collider == door._body:
				var label := "capsule overlaps a leaf: " + str(door.name)
				if label not in failures:
					failures.append(label)


func _ready() -> void:
	_resident = OS.get_environment("RESIDENT")
	var batch := OS.get_environment("RESIDENT_WALK_BATCH")
	var requests: Dictionary = {_resident: OS.get_environment("WALK_ONLY")}
	if not batch.is_empty():
		var parsed: Variant = JSON.parse_string(batch)
		if not parsed is Dictionary or parsed.is_empty():
			failures.append("RESIDENT_WALK_BATCH must map residents to destinations")
		else:
			requests = parsed
			for resident: String in requests:
				if resident.is_empty() or not requests[resident] is String or requests[resident].split(",", false).is_empty():
					failures.append("each batch walk needs a resident and a destination")
	if not failures.is_empty():
		print("RESIDENT WALK BATCH: 0 residents; %d failures %s" % [failures.size(), failures])
		get_tree().quit(1)
		return
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignClock.new().configure_date(1928, 11, 10, 600)
	var world: OrisonV2RuntimeRoot = load("res://scenes/building/orison_v2_runtime.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(.5).timeout
	for resident: String in requests:
		_resident = resident
		_route = null
		_opened_doors.clear()
		_metres = 0.0
		_walk_destinations = str(requests[resident]).split(",", false)
		var first_failure := failures.size()
		if _resident.is_empty():
			failures.append("RESIDENT not set")
		elif world.startup_failed:
			failures.append("startup")
		else:
			var camera_pose := Transform3D.IDENTITY
			if not batch.is_empty():
				camera_pose = world.player.camera.global_transform
			await _run(world)
			if not batch.is_empty():
				world.player.camera.global_transform = camera_pose
				_check("%s walked a measurable distance" % resident, _metres > 1.0)
		var case_failures := failures.slice(first_failure)
		print("RESIDENT WALK %s: %.1f metres walked; %d failures %s" % [_resident, _metres, case_failures.size(), case_failures])
	if not batch.is_empty():
		print("RESIDENT WALK BATCH: %d residents; %d failures" % [requests.size(), failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _run(world: OrisonV2RuntimeRoot) -> void:
	_route = world.resident_routes.get(_resident)
	# Mina has her own route owner, mounted by the runtime root (orison_v2_mina_routine.gd).
	if _route == null and _resident == "mina_vale":
		_route = world.get("mina_routine")
	if _route == null:
		var route := ResidentRoute.new()
		route.name = _resident.to_pascal_case() + "Routine"
		route.resident = _resident
		route.source_path = "res://data/orison_v2/%s_routine.json" % _resident
		world.add_child(route)
		if route.setup(world):
			_route = route
	world.player.visible = false
	_check("%s's body is composed from their route file" % _resident, _route != null and _route.actor != null
			and _route.actor.resident_id == _resident and _route.actor._model != null)
	if _route == null:
		return
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_route.source_path))
	var unit := str(source.unit)
	for place: String in _walk_destinations:
		if place == "unit" or not source.places.has(place):
			_check("%s has an authored outbound destination %s" % [_resident, place], false)
			return
	if _route.outside:
		# An off-map resident must not pop into the arrival camera's view.
		# Exercise that guard, then actually look away instead of disabling it
		# or forcing a resident transform to make a tour start.
		_route.force_destination = "unit"
		if _route._observed():
			await get_tree().create_timer(.75).timeout
			_check("observed off-map return remains hidden", _route.outside and not _route.actor.visible)
		var away: Vector3 = world.player.camera.global_position - _route.actor.global_position
		away.y = 0.0
		world.player.camera.look_at(world.player.camera.global_position + away.normalized())
		_check("player looks away before an unseen return", not _route._observed())
	for place: String in source.places:
		if place == "unit" or (not _walk_destinations.is_empty() and not _walk_destinations.has(place)):
			continue
		_route.force_destination = place
		await _walk(place)
		_route.force_destination = "unit"
		await _walk("unit")
	for door: DoorProp in _opened_doors:
		if is_instance_valid(door) and door.unit == unit:
			_check("%s remains open after its route passage" % door.name, door.open and door.is_ready_for_passage())
	await _capture_body(world)
	_route.force_destination = ""


func _capture_body(world: OrisonV2RuntimeRoot) -> void:
	var output := OS.get_environment("SHOT_DIR")
	if output.is_empty() or not _route.actor.visible: return
	var target: Vector3 = _route.actor.global_position + Vector3.UP * .95
	var eye := Vector3.ZERO
	var clear := false
	for side: Vector3 in [Vector3(2, .3, 0), Vector3(-2, .3, 0), Vector3(0, .3, 2), Vector3(0, .3, -2)]:
		var ray := PhysicsRayQueryParameters3D.create(target, target + side, 1)
		if world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			eye = target + side; clear = true; break
	_check("render review has an unobstructed camera stance", clear)
	if not clear: return
	var review := Camera3D.new()
	world.add_child(review)
	review.fov = 55.
	review.look_at_from_position(eye, target)
	review.make_current()
	for frame in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(output)
	var image := get_viewport().get_texture().get_image()
	_check("resident render capture writes successfully", image.save_png(output.path_join(_resident + ".png")) == OK)
	world.player.camera.make_current()
	review.queue_free()


func _walk(place: String) -> void:
	# The motor samples a destination every half-second. A still-settled
	# previous leg is not evidence that the requested endpoint was reached.
	var expected_id: int = int(_route.identities.get(_route._node_for(place), -1))
	if expected_id < 0:
		_check("walk has an authored endpoint for " + place, false)
		return
	var actor: AnimatedResident = _route.actor
	var previous := actor.global_position
	var elapsed := 0.0
	var reached := false
	var waited_for_bodega := false
	while elapsed < 150.0:
		await get_tree().create_timer(.5).timeout
		elapsed += .5
		var at := actor.global_position
		if at.distance_to(previous) > .8 and actor.visible:
			failures.append("teleported on the way to " + place)
		_metres += at.distance_to(previous) if actor.visible else 0.0
		previous = at
		if place == "bodega" and not waited_for_bodega and _route.blocked_reason == BODEGA_FULL and _bodega_queue_is_full():
			waited_for_bodega = true
			var admitted := await _await_bodega_turnover()
			_check("a scheduled departure admits %s from the full bodega queue" % _resident, admitted)
			if not admitted:
				_print_block_state()
				return
			previous = actor.global_position
			if actor.visible:
				_metres += previous.distance_to(at)
		if _route.blocked_seconds > 3.0:
			failures.append("blocked on the way to %s at %v: %s" % [place, at, _route.blocked_reason])
			_print_block_state()
			return
		reached = _route.desired_id == expected_id and _route.current_id == expected_id and _route.path.is_empty()
		if reached:
			break
	if not reached:
		print("STALLED on the way to ", place, ": ", _route.blocked_reason, " passages=", _route._door_passages.size(), " busy=", actor.mina_animation.route_busy if actor.mina_animation != null else false)
		_print_block_state()
	_check("reaches %s (%.0f s)" % [place, elapsed], reached)


func _bodega_queue_is_full() -> bool:
	var admission := _route.world.get("bodega_admission") as BodegaAdmission
	if not is_instance_valid(admission):
		return false
	var service: Dictionary = admission.debug_snapshot().service
	return service.queue.size() + int(not service.active.is_empty()) == BodegaAdmission.SERVICE_HOLDS.size()


func _await_bodega_turnover() -> bool:
	var driver := get_tree().get_first_node_in_group("campaign_time_owner") as CampaignClockDriver
	if driver == null or driver.pace.held() or driver.pace.running():
		return false
	var clock: CampaignClock = _route.world.campaign_clock
	# Let the scheduled residents release their real holds. Keep ordinary route
	# speed and all door and admission checks in charge of the actual crossing.
	if not driver.pace.run_to(clock.elapsed_minutes() + 120.0, 240.0, BODEGA_TEST_WAIT):
		return false
	var admitted := false
	for sample in range(120):
		await get_tree().create_timer(0.5).timeout
		admitted = not _route._bodega_route._holding.is_empty() and not _route.path.is_empty()
		if admitted or driver.pace.reason != BODEGA_TEST_WAIT:
			break
	if driver.pace.reason == BODEGA_TEST_WAIT:
		driver.pace.settle()
	return admitted


func _print_block_state() -> void:
	var root: Node3D = _route.world.adapter.root
	var points: Array[Vector3] = []
	for index: int in _route.path:
		points.append(root.to_local(_route.graph.get_point_position(index)))
	print("BLOCK STATE at ", root.to_local(_route.actor.global_position), " path ", points.slice(0, 4))
	for door: DoorProp in _route._doors:
		if is_instance_valid(door) and door.global_position.distance_to(_route.actor.global_position) < 3.0:
			print("BLOCK DOOR ", door.name, " open=", door.open, " moving=", door._moving, " state=", door.leaf_state,
					" local=", door.to_local(_route.actor.global_position), " width=", door.width,
					" route=", root.to_local(door.global_position), " passage=", _route._door_passages.get(door, {}))
	# Whoever the grocery and bar routes are waiting for: every body within reach, seen or not.
	var bodies: Array = _route.get_tree().get_nodes_in_group("animated_residents")
	bodies.append(_route.world.player)
	for body: Node in bodies:
		if body is Node3D and body != _route.actor and body.is_inside_tree() 				and (body as Node3D).global_position.distance_to(_route.actor.global_position) < 2.5:
			print("BLOCK PERSON ", body.name, " at ", root.to_local((body as Node3D).global_position), " visible=", (body as Node3D).visible,
					" in_group=", body.is_in_group("animated_residents"))
