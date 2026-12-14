extends Node3D
## The performance looks through the game's own presentation.
## ACTORS "id=res://path/to/id.gltf,..." ; PARTS (comma, default p_top,p_feet,p_head) ; MAKEUP (name or empty) ; SHOT_DIR.
const Presentation := preload("res://scripts/characters/cast_model_presentation.gd")


func _ready() -> void:
	# Captures show the look, not the save state: the save-recovery notice (a protected save in the shared
	# user folder) is hidden in this scene only; the save itself is left alone.
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		(notice as CanvasLayer).visible = false
	run.call_deferred()


func _lights(kind: String) -> Node3D:
	var rig := Node3D.new()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	rig.add_child(world)
	if kind == "neutral":
		world.environment.background_color = Color(0.34, 0.35, 0.37)
		world.environment.ambient_light_color = Color(0.8, 0.8, 0.82)
		world.environment.ambient_light_energy = 0.6
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-32, 30, 0)
		key.light_energy = 1.2
		key.shadow_enabled = true
		rig.add_child(key)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-20, -140, 0)
		fill.light_energy = 0.45
		rig.add_child(fill)
	else:
		world.environment.background_color = Color(0.05, 0.03, 0.04)
		world.environment.ambient_light_color = Color(0.5, 0.32, 0.34)
		world.environment.ambient_light_energy = 0.25
		for row: Array in [[Vector3(-1.6, 2.3, 1.8), Color(1.0, 0.3, 0.35), 5.0], [Vector3(1.5, 2.0, -1.6), Color(0.2, 0.85, 1.0), 4.0], [Vector3(1.2, 1.5, 2.4), Color(1.0, 0.8, 0.6), 2.4]]:
			var lamp := OmniLight3D.new()
			lamp.position = row[0]
			lamp.light_color = row[1]
			lamp.light_energy = row[2]
			lamp.omni_range = 7.0
			lamp.shadow_enabled = true
			rig.add_child(lamp)
	return rig


func run() -> void:
	RealityState.persistence_enabled = false
	var out := OS.get_environment("SHOT_DIR")
	if out.is_empty() or OS.get_environment("ACTORS").strip_edges().is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set a writable SHOT_DIR and ACTORS")
		get_tree().quit(2)
		return
	get_viewport().msaa_3d = Viewport.MSAA_8X
	var floor_draw := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_draw.mesh = plane
	var floor_look := StandardMaterial3D.new()
	floor_look.albedo_color = Color(0.4, 0.38, 0.36)
	floor_draw.material_override = floor_look
	add_child(floor_draw)
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var parts: Array = []
	for part: String in (OS.get_environment("PARTS") if not OS.get_environment("PARTS").is_empty() else "p_top,p_feet,p_head").split(",", false):
		parts.append(part)
	var makeup := OS.get_environment("MAKEUP")
	var rigs := {"neutral": _lights("neutral"), "bar": _lights("bar")}
	for entry: String in OS.get_environment("ACTORS").split(",", false):
		var id := entry.get_slice("=", 0)
		var source := entry.get_slice("=", 1)
		var actor := Presentation.new()
		actor.name = "Stage_" + id
		actor.configure(id, source, parts, "at_ease")
		add_child(actor)
		if not actor.ready_ok:
			print("STAGE LOOK refused ", id, " ", actor.errors)
			actor.queue_free()
			get_tree().quit(3)
			return
		if not makeup.is_empty() and actor.has_method("set_makeup"):
			print("STAGE LOOK makeup ", id, " ", actor.call("set_makeup", makeup))
		actor.attention.staged_target = Vector3(0.0, 1.5, 6.0)
		for _wait in 40:
			await get_tree().process_frame
		var head := (actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone("Head"))).origin
		for kind: String in rigs:
			add_child(rigs[kind])
			for view: Array in [["front", 0.0], ["three_quarter", 38.0], ["side", 90.0], ["back", 180.0], ["back_quarter", 142.0]]:
				var around := deg_to_rad(float(view[1]))
				camera.fov = 30.0
				camera.position = Vector3(sin(around) * 5.2, 1.2, cos(around) * 5.2)
				camera.look_at(Vector3(0.0, 0.9, 0.0))
				for _wait in 4:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				_write_picture(out.path_join("%s_full_%s_%s.png" % [id, view[0], kind]))
				camera.fov = 22.0
				camera.position = head + Vector3(sin(around) * 1.9, -0.05, cos(around) * 1.9)
				camera.look_at(head + Vector3(0.0, -0.13, 0.0))
				for _wait in 4:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				_write_picture(out.path_join("%s_bust_%s_%s.png" % [id, view[0], kind]))
			remove_child(rigs[kind])
		# The face, close, for the paint.
		add_child(rigs["neutral"])
		for view: Array in [["front", 0.0], ["three_quarter", 35.0]]:
			var around := deg_to_rad(float(view[1]))
			camera.fov = 13.0
			camera.position = head + Vector3(sin(around) * 1.5, 0.03, cos(around) * 1.5)
			camera.look_at(head + Vector3(0.0, 0.03, 0.0))
			for _wait in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_write_picture(out.path_join("%s_face_%s.png" % [id, view[0]]))
		remove_child(rigs["neutral"])
		actor.queue_free()
		for _wait in 3:
			await get_tree().process_frame
		print("STAGE LOOK done ", id)
	get_tree().quit(1 if _failed_capture else 0)

var _failed_capture := false


func _write_picture(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		push_error("Failed to capture " + path)
		_failed_capture = true
