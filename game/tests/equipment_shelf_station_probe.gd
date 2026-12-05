extends "res://tests/orison_v2_domestic_storage_test.gd"
## INERT diagnostic: why the domestic storage review finds no camera station
## for 4B_equipment_shelf. Builds the world as the fabrication batch does,
## then reports, without changing anything: the shelf and its authored
## 4B_equipment_shelf_STANCE, the review's bounds and ring radius, the capsule
## and floor test at the stance, each bounds corner's projection and occlusion
## ray from the stance, every ring candidate's verdict, and the field of view
## the whole assembly needs from the stance. Writes PROBE_OUT (JSON).

const SHELF := "4B_equipment_shelf"
const STANCE := "4B_equipment_shelf_STANCE"


func _ready() -> void:
	_probe.call_deferred()


func _probe() -> void:
	get_tree().create_timer(240.0).timeout.connect(func():
		push_error("equipment shelf probe exceeded its time"); get_tree().quit(1))
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignClock.new().configure_date(1928, 11, 10, 20 * 60)
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var world := (preload("res://scenes/building/orison_v2_runtime.tscn").instantiate()) as OrisonV2RuntimeRoot
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if world.startup_failed or world.passage_region.startup_failed:
		push_error("world failed to start"); get_tree().quit(1); return
	world.player.set_physics_process(false)
	for layer: CanvasLayer in world.find_children("*", "CanvasLayer", true, false): layer.hide()
	for driver: CampaignClockDriver in get_tree().get_nodes_in_group("campaign_time_owner"): driver.set_frozen_for_tests(true)
	world.shop_simulation.set_process(false)
	var vestibule: Dictionary = world.layout.spaces.filter(func(row): return row.id == "F01_VESTIBULE")[0]
	var rect: Array = vestibule.rect
	world.player.global_position = world.adapter.root.to_global(Vector3((rect[0]+rect[2])*.5, 0., (rect[1]+rect[3])*.5))
	var deadline := Time.get_ticks_msec() + 120000
	while world.passage_region.residency.state != "RESIDENT" and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	if world.passage_region.residency.state != "RESIDENT":
		push_error("passage region never became resident"); get_tree().quit(1); return
	await get_tree().physics_frame
	var report := _measure(world)
	var out := OS.get_environment("PROBE_OUT")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("EQUIPMENT SHELF PROBE: ", JSON.stringify(report.summary))
	world.shutdown_for_tests()
	world.free()
	get_tree().quit(0)


func _vec3(p: Vector3) -> Array:
	return [snappedf(p.x, .001), snappedf(p.y, .001), snappedf(p.z, .001)]


func _name(collider: Object) -> String:
	if collider == null:
		return ""
	var node := collider as Node
	return str(node.get_path()) if node != null else str(collider)


func _measure(world: OrisonV2RuntimeRoot) -> Dictionary:
	var body := world.adapter.resolve(SHELF) as StaticBody3D
	var stance := world.adapter.resolve(STANCE) as Node3D
	if body == null or stance == null:
		return {"summary": {"error": "shelf or stance missing", "shelf": body != null, "stance": stance != null}}
	# The review's bounds for the storage family: every drawn mesh under the
	# body, plus a supported basin when there is one.
	var bounds := AABB()
	var first := true
	for draw: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var box := body.global_transform.affine_inverse() * draw.global_transform * draw.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var radius := maxf(1.15, maxf(bounds.size.x, bounds.size.z) * .9)
	radius = maxf(radius, bounds.size.y * 1.05)
	var level_y: float = world.adapter.root.level_y["F04"]
	var feet := Vector3(stance.global_position.x, world.adapter.root.global_position.y + level_y + .02, stance.global_position.z)
	var center := body.to_global(bounds.get_center())
	# Capsule and floor at the stance, as _city_clear_station tests them.
	var shape := CapsuleShape3D.new()
	shape.radius = PlayerController.BODY_RADIUS
	shape.height = PlayerController.STANDING_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * PlayerController.STANDING_HEIGHT * .5)
	query.exclude = [world.player.get_rid()]
	var space := world.get_world_3d().direct_space_state
	var overlaps := []
	for hit: Dictionary in space.intersect_shape(query, 8):
		overlaps.append(_name(hit.collider))
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .1, feet - Vector3.UP * .12, 1, [world.player.get_rid()]))
	# Framing from the stance, corner by corner.
	world.player.global_position = feet
	world.player.face_world_point(center)
	var camera: Camera3D = world.player.camera
	var frame := camera.get_viewport().get_visible_rect().grow(-16)
	var excluded: Array[RID] = [world.player.get_rid(), body.get_rid()]
	var corners := []
	var needed_half_h := 0.0
	var needed_half_v := 0.0
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	for corner in 8:
		var point := body.to_global(bounds.get_endpoint(corner))
		var behind := camera.is_position_behind(point)
		var at := camera.unproject_position(point)
		var probe := body.to_global(bounds.get_center() + (bounds.get_endpoint(corner) - bounds.get_center()) * .94)
		var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, probe, 1, excluded))
		var blocked: bool = not ray.is_empty() and ray.position.distance_to(probe) > .02
		var local := camera.global_basis.inverse() * (point - eye)
		if local.z < 0.0:
			needed_half_h = maxf(needed_half_h, rad_to_deg(atan2(absf(local.x), -local.z)))
			needed_half_v = maxf(needed_half_v, rad_to_deg(atan2(absf(local.y), -local.z)))
		corners.append({"corner": corner, "world": _vec3(point), "behind": behind, "screen": [snappedf(at.x, .1), snappedf(at.y, .1)],
			"in_frame": not behind and frame.has_point(at), "ray_blocked": blocked,
			"ray_collider": _name(ray.get("collider")) if blocked else "", "ray_hit": _vec3(ray.position) if blocked else []})
	var view := camera.get_viewport().get_visible_rect().size
	var vertical_fov_needed := 2.0 * maxf(needed_half_v, rad_to_deg(atan(tan(deg_to_rad(needed_half_h)) * view.y / view.x)))
	# Every ring candidate the review tries, with its verdict.
	var ring := []
	var clear_count := 0
	var framed_count := 0
	for scale in [1., 1.25, 1.5, .85, .65, 2.]:
		for step in 24:
			var angle := deg_to_rad(ceilf(float(step) * .5) * 15. * (1. if step % 2 else -1.))
			var direction := Vector3(sin(angle), 0, -cos(angle))
			var at_feet: Vector3 = body.to_global(direction * radius * float(scale) + Vector3.UP * .02)
			at_feet.y = feet.y
			var clear := _city_clear_station(world, at_feet)
			var framed := clear and _framed_at(world, body, bounds, at_feet)
			clear_count += int(clear)
			framed_count += int(framed)
			ring.append({"scale": scale, "angle_deg": rad_to_deg(angle), "feet": _vec3(at_feet), "clear": clear, "framed": framed})
	var space_row: Dictionary = {}
	for row: Dictionary in world.layout.spaces:
		if row.id == "F04_B_CLOSET":
			space_row = row
	var summary := {
		"shelf": _vec3(body.global_position), "stance": _vec3(stance.global_position),
		"stance_to_shelf_m": snappedf(Vector2(stance.global_position.x - body.global_position.x, stance.global_position.z - body.global_position.z).length(), .001),
		"bounds_size": _vec3(bounds.size), "ring_radius_m": snappedf(radius, .001), "smallest_ring_m": snappedf(radius * .65, .001),
		"closet_rect": space_row.get("rect", []),
		"stance_capsule_clear": overlaps.is_empty(), "stance_overlaps": overlaps,
		"stance_floor": {"hit": not floor_hit.is_empty(), "collider": _name(floor_hit.get("collider")), "normal_y": snappedf(float(floor_hit.normal.y), .001) if not floor_hit.is_empty() else 0.0},
		"stance_corners_in_frame": corners.filter(func(c): return c.in_frame).size(),
		"stance_corners_ray_blocked": corners.filter(func(c): return c.ray_blocked).size(),
		"camera_vertical_fov": camera.fov, "vertical_fov_needed_from_stance": snappedf(vertical_fov_needed, .1),
		"ring_candidates": ring.size(), "ring_clear": clear_count, "ring_framed": framed_count,
	}
	return {"evidence_class": "INERT", "summary": summary, "stance_corners": corners, "ring": ring}
