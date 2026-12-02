extends "res://tests/orison_v2_floor_surface_test.gd"
## Appearance capture only: the arcade storefront awnings over the luncheonette
## and the radio service, in daylight and at dusk, for before/after review of
## the striped canvas (Lily, arcade_awning_real_20261201). Each awning is found
## by its storefront mesh name and framed from the passage. No route,
## interaction or acceptance claim.

const RADIO := "ArcadeStorefront_shop_radio_service_awning_vinyl"
const LUNCHEONETTE := "ArcadeStorefront_shop_luncheonette_awning_vinyl"


func _run() -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(1); return
	DirAccess.make_dir_recursive_absolute(directory)
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignTime.set_frozen_for_tests(true)
	var clock := CampaignClock.new()
	clock.configure_date(1929, 6, 15, 13 * 60)
	var world: OrisonV2RuntimeRoot = _world_scene().instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if world.startup_failed:
		world.free(); get_tree().quit(1); return
	var player: PlayerController = world.player
	player.set_physics_process(false)
	player.carried_device.set_capture_hidden(true)
	var radio := _centre(world, RADIO)
	var lunch := _centre(world, LUNCHEONETTE)
	if radio == Vector3.INF or lunch == Vector3.INF:
		print("[AWNING FRONTS CAPTURE] awning draws not found")
		world.free(); get_tree().quit(1); return
	var camera := Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.05
	add_child(camera)
	camera.make_current()
	# The radio service awning projects into the passage on its -x side; the
	# luncheonette's runs along x and projects on its +z side. Stand at eye
	# height in the passage and look up at each.
	var views := [
		["radio_service", radio + Vector3(-4.1, -1.15, 3.9), radio + Vector3.DOWN * 0.2],
		["luncheonette", _clear_eye(world, lunch, LUNCHEONETTE), lunch + Vector3.DOWN * 0.2],
		["passage", radio + Vector3(-4.1, -1.15, 3.9), lunch + Vector3.DOWN * 0.2],
	]
	print("[AWNING FRONTS CAPTURE] luncheonette station ", views[1][1])
	var saved := 0
	for minutes: int in [13 * 60, 20 * 60 + 30]:
		clock.configure_date(1929, 6, 15, minutes)
		for frame in 30: await get_tree().process_frame
		for view: Array in views:
			camera.global_position = view[1]
			camera.look_at(view[2])
			for frame in 6: await RenderingServer.frame_post_draw
			var label := "%s_%s.png" % [view[0], "day" if minutes < 18 * 60 else "dusk"]
			if get_viewport().get_texture().get_image().save_png(directory.path_join(label)) == OK:
				saved += 1
	print("[AWNING FRONTS CAPTURE] saved=", saved, " of ", views.size() * 2)
	world.shutdown_for_tests(); world.free()
	await get_tree().physics_frame
	get_tree().quit(0 if saved == views.size() * 2 else 1)


## An eye-height station 3.4 m from the awning with nothing between it and the
## awning: the first of sixteen directions whose ray reaches the awning's own
## collision, or nothing at all, before anything else.
func _clear_eye(world: Node3D, centre: Vector3, name: String) -> Vector3:
	var space := world.get_world_3d().direct_space_state
	for step in 16:
		var angle := TAU * step / 16.0
		var eye := centre + Vector3(cos(angle) * 3.4, -1.15, sin(angle) * 3.4)
		var query := PhysicsRayQueryParameters3D.create(eye, centre + Vector3.DOWN * 0.2)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or str(hit.collider.name).begins_with(name):
			# The station itself must be open floor, not inside a wall.
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3.DOWN * 2.0))
			if not down.is_empty():
				return eye
	return centre + Vector3(0, -1.15, 3.4)


func _centre(world: Node, name: String) -> Vector3:
	var draw := world.find_child(name, true, false) as MeshInstance3D
	if draw == null or draw.mesh == null:
		return Vector3.INF
	return (draw.global_transform * draw.get_aabb()).get_center()
