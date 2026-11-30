extends Node
## Review capture of the Harukiya frontage from the opposite sidewalk (writes pictures, asserts nothing).
## The camera stands where the relocated subway kiosk is, on the far side of it from the
## HARUKIYA sign, and looks at the sign; a second view looks from above. It also lists every
## mesh whose world bounds reach the kiosk's footprint, so a removal can be checked by name.
## Needs SHOT_DIR and a window.

var world: Node
var _feet := Vector3.ZERO
var _pinned := false


func _process(_delta: float) -> void:
	if _pinned and world != null and is_instance_valid(world.player):
		world.player.global_position = _feet


func _shot(directory: String, label: String) -> void:
	for index in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(label + ".png"))
	print("FRONTAGE VIEW SHOT: ", label)


func _ready() -> void:
	process_priority = 1000
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	var directory := OS.get_environment("SHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		print("FRONTAGE VIEW: needs SHOT_DIR and a window")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	world = (load("res://scenes/building/orison_v2_runtime.tscn") as PackedScene).instantiate()
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	if world.startup_failed:
		print("FRONTAGE VIEW: the world did not start")
		get_tree().quit(1)
		return
	world.player.set_physics_process(false)
	world.player.visible = false
	world.campaign_clock.configure_date(1929, 6, 12, 22 * 60)
	var sign: Label3D = null
	for node: Node in world.find_children("*", "Label3D", true, false):
		if (node as Label3D).text.begins_with("HARUKIYA") and (node as Label3D).is_visible_in_tree():
			sign = node
			break
	var gateway: Node3D = null
	for node: Node in world.find_children("gateway", "Node3D", true, false):
		gateway = node
	if sign == null or gateway == null:
		print("FRONTAGE VIEW: sign or gateway missing ", sign, " ", gateway)
		get_tree().quit(1)
		return
	# The kiosk's centre in the gateway cell (tools/build_v2_passage_gateway.py relocation).
	var kiosk := gateway.to_global(Vector3(2.5, 0.0, 25.795))
	var target := sign.global_position
	print("FRONTAGE VIEW: kiosk ", kiosk, " sign ", target, " distance ", kiosk.distance_to(target))
	var flat := Vector3(kiosk.x - target.x, 0.0, kiosk.z - target.z).normalized()
	_feet = kiosk + flat * 3.0
	_pinned = true
	for index in 90:
		await get_tree().process_frame
	var footprint := AABB(kiosk - Vector3(2.4, 0.6, 2.4), Vector3(4.8, 4.6, 4.8))
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.is_visible_in_tree() and mesh.get_aabb().size.length() < 400.0:
			var bounds := mesh.global_transform * mesh.get_aabb()
			if bounds.intersects(footprint):
				print("FRONTAGE VIEW MESH: ", world.get_path_to(mesh), " ", bounds)
	var eye := Camera3D.new()
	add_child(eye)
	eye.make_current()
	eye.fov = 70.0
	eye.global_position = kiosk + flat * 2.2 + Vector3.UP * 1.55
	eye.look_at(target)
	await _shot(directory, "frontage_through_kiosk")
	eye.global_position = kiosk + flat * 7.0 + Vector3.UP * 1.65
	eye.look_at(target)
	await _shot(directory, "frontage_wide")
	eye.global_position = kiosk + flat * 3.0 + Vector3.UP * 9.0
	eye.look_at(kiosk)
	await _shot(directory, "kiosk_above")
	_pinned = false
	if world.has_method("shutdown_for_tests"):
		world.shutdown_for_tests()
	get_tree().quit(0)
