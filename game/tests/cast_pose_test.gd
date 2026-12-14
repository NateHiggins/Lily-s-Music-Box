extends Node3D
## The shared pose test for the rebuilt cast. Each person is shown through
## cast_model_presentation.gd with the shared clips grafted (the stand pose stepping aside), in eight poses,
## from the front, the side and three-quarters, under neutral light and under coloured bar light, and a short
## moving sequence is written as numbered frames.
## PEOPLE (comma ids), SET (a/b/c, default a), SHOT_DIR, FILM=1 for the moving frames, LIGHTS (default "neutral,bar").
const Presentation := preload("res://scripts/characters/cast_model_presentation.gd")
const BASE := "res://assets/characters/cast"
const SEAT_TOP := 0.47
## name, clip (empty = the authored stand pose), where in the clip (0..1), seated
const POSES: Array = [
	["standing", "", 0.0, false], ["idle", "clip_01", 0.3, false], ["walking", "walk", 0.2, false], ["walking_b", "walk", 0.7, false],
	["sitting", "clip_06", 0.4, true], ["standing_up", "clip_06>clip_01", 0.5, false], ["reach", "mina_door_push_open", 0.45, false],
	["head_turn", "clip_01", 0.3, false], ["conversation", "mina_talk_measured", 0.5, false], ["bow", "formal_bow", 0.5, false],
]
const VIEWS: Array = [["front", 0.0], ["three_quarter", 40.0], ["side", 90.0]]

var _camera: Camera3D
var _lights: Dictionary = {}
var _seat: MeshInstance3D


func _ready() -> void:
	# Captures show the look, not the save state: the save-recovery notice (a protected save in the shared
	# user folder) is hidden in this scene only; the save itself is left alone.
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		(notice as CanvasLayer).visible = false
	run.call_deferred()


func _parts(notes: Dictionary, letter: String) -> Array:
	var parts: Array = []
	for part: String in notes:
		if str(notes[part].get("set", "")) == letter:
			parts.append(part)
	return parts


func _light_rig(kind: String) -> Node3D:
	var rig := Node3D.new()
	rig.name = "Lights_" + kind
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	rig.add_child(world)
	if kind == "neutral":
		world.environment.background_color = Color(0.3, 0.31, 0.33)
		world.environment.ambient_light_color = Color(0.8, 0.8, 0.82)
		world.environment.ambient_light_energy = 0.55
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-35, 28, 0)
		key.light_energy = 1.15
		key.shadow_enabled = true
		rig.add_child(key)
	else:
		# A stand-in for the bar: low warm room light, a crimson key from one side, a cyan rim from behind.
		world.environment.background_color = Color(0.05, 0.03, 0.04)
		world.environment.ambient_light_color = Color(0.55, 0.3, 0.3)
		world.environment.ambient_light_energy = 0.22
		for row: Array in [[Vector3(-1.6, 2.3, 1.8), Color(1.0, 0.25, 0.3), 5.0], [Vector3(1.5, 2.0, -1.6), Color(0.2, 0.85, 1.0), 4.0], [Vector3(1.2, 1.2, 2.4), Color(1.0, 0.72, 0.45), 1.6]]:
			var lamp := OmniLight3D.new()
			lamp.position = row[0]
			lamp.light_color = row[1]
			lamp.light_energy = row[2]
			lamp.omni_range = 7.0
			lamp.shadow_enabled = true
			rig.add_child(lamp)
	return rig


func _use_lights(kind: String) -> void:
	for name_: String in _lights:
		var rig: Node3D = _lights[name_]
		if name_ == kind and rig.get_parent() == null:
			add_child(rig)
		elif name_ != kind and rig.get_parent() != null:
			remove_child(rig)


func _frame(count: int) -> void:
	for _wait in count:
		await get_tree().process_frame


func _shoot(path: String) -> void:
	await _frame(3)
	await RenderingServer.frame_post_draw
	_write_picture(path)


func _aim(turn_degrees: float, height: float, distance: float, look_height: float) -> void:
	var around := deg_to_rad(turn_degrees)
	_camera.position = Vector3(sin(around) * distance, height, cos(around) * distance)
	_camera.look_at(Vector3(0.0, look_height, 0.0))


func run() -> void:
	RealityState.persistence_enabled = false
	var out := OS.get_environment("SHOT_DIR")
	if out.is_empty() or OS.get_environment("PEOPLE").strip_edges().is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set a writable SHOT_DIR and PEOPLE")
		get_tree().quit(2)
		return
	get_viewport().msaa_3d = Viewport.MSAA_8X
	var kinds := OS.get_environment("LIGHTS").split(",", false) if not OS.get_environment("LIGHTS").is_empty() else PackedStringArray(["neutral", "bar"])
	for kind: String in kinds:
		_lights[kind] = _light_rig(kind)
	var floor_draw := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_draw.mesh = plane
	var floor_look := StandardMaterial3D.new()
	floor_look.albedo_color = Color(0.42, 0.4, 0.38)
	floor_draw.material_override = floor_look
	add_child(floor_draw)
	_seat = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, SEAT_TOP, 0.36)
	_seat.mesh = box
	var seat_look := StandardMaterial3D.new()
	seat_look.albedo_color = Color(0.3, 0.2, 0.15)
	_seat.material_override = seat_look
	_seat.visible = false
	add_child(_seat)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	add_child(_camera)
	_camera.make_current()
	var letter := OS.get_environment("SET") if not OS.get_environment("SET").is_empty() else "a"
	for id: String in OS.get_environment("PEOPLE").split(",", false):
		var source := "%s/%s/%s.gltf" % [BASE, id, id]
		var probe := Presentation.Wardrobe.new()
		probe.person_id = id
		probe.read_wardrobe(source.get_base_dir())
		var actor := Presentation.new()
		actor.name = "Cast_" + id
		actor.configure(id, source, _parts(probe.notes, letter), "at_ease")
		add_child(actor)
		for setting: String in ["lead", "beside", "seated_side", "seated_settle", "follow_knee"]:
			var wanted := OS.get_environment("SKIRT_" + setting.to_upper())
			if not wanted.is_empty() and actor.get("_skirt") != null:
				actor.get("_skirt").set(setting, float(wanted))
		if not actor.ready_ok:
			print("POSE TEST refused ", id, " ", actor.errors)
			actor.queue_free()
			get_tree().quit(3)
			return
		await _frame(4)
		var player: AnimationPlayer = null
		var hips := actor.skeleton.find_bone("Hips")
		var only := OS.get_environment("ONLY").split(",", false)
		for pose: Array in POSES:
			if not only.is_empty() and not only.has(str(pose[0])):
				continue
			var clip := str(pose[1])
			actor.position = Vector3.ZERO
			actor.attention.staged_target = Vector3(0.0, 1.5, 6.0)
			actor.express("neutral")
			actor.stop_speaking()
			if clip.is_empty():
				actor.set_process(true)
				if player != null:
					player.stop()
			else:
				if player == null:
					ResidentMovesLibrary.apply(actor.model)
					player = actor.model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
				actor.set_process(false)      # the stand pose steps aside for the clip
				if clip.contains(">"):
					# Half way through rising from the seat: the two clips mixed.
					var from := clip.get_slice(">", 0)
					var to := clip.get_slice(">", 1)
					player.play(from)
					player.seek(player.get_animation(from).length * 0.4, true)
					player.play(to, 1.0)
					await get_tree().create_timer(0.5).timeout
					player.pause()
				else:
					player.play(clip)
					player.seek(player.get_animation(clip).length * float(pose[2]), true)
					player.pause()
			if str(pose[0]) == "head_turn":
				actor.attention.staged_target = Vector3(3.0, 1.6, 1.0)
			if str(pose[0]) == "conversation":
				actor.express("smile", 0.7)
				actor.speak_untimed(4.0)
			await _frame(30)
			_seat.visible = bool(pose[3])
			if _seat.visible:
				# The seat goes under the hips, wherever the clip put them.
				var hips_at := (actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(hips)).origin
				_seat.position = Vector3(hips_at.x, hips_at.y - 0.115 - SEAT_TOP * 0.5, hips_at.z - 0.03)
			for kind: String in kinds:
				_use_lights(kind)
				for view: Array in VIEWS:
					_aim(float(view[1]), 1.25, 5.4, 0.9)
					await _shoot(out.path_join("%s_%s_%s_%s_%s.png" % [id, letter, pose[0], view[0], kind]))
			if str(pose[0]) in ["conversation", "head_turn", "sitting"]:
				# Close views: the face while speaking and turned, the lap while seated.
				_use_lights(kinds[0])
				if str(pose[0]) == "sitting":
					var hips_at := (actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(hips)).origin
					for view: Array in VIEWS:
						var around := deg_to_rad(float(view[1]))
						_camera.position = hips_at + Vector3(sin(around) * 2.2, 0.45, cos(around) * 2.2)
						_camera.look_at(hips_at + Vector3(0.0, -0.12, 0.12))
						await _shoot(out.path_join("%s_%s_%s_close_%s.png" % [id, letter, pose[0], view[0]]))
				else:
					var head := (actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone("Head"))).origin
					for view: Array in VIEWS:
						var around := deg_to_rad(float(view[1]))
						_camera.position = head + Vector3(sin(around) * 1.15, 0.08, cos(around) * 1.15)
						_camera.look_at(head + Vector3(0.0, 0.05, 0.0))
						await _shoot(out.path_join("%s_%s_%s_close_%s.png" % [id, letter, pose[0], view[0]]))
		if OS.get_environment("FILM") == "1":
			if player == null:
				ResidentMovesLibrary.apply(actor.model)
				player = actor.model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			# A short moving proof at 24 frames a second: walk, sit, rise, talk, with the camera coming round.
			_use_lights(kinds[0])
			_seat.visible = false
			var frame_number := 0
			var film := out.path_join("film_%s_%s" % [id, letter])
			DirAccess.make_dir_recursive_absolute(film)
			actor.set_process(false)
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for step: Array in [["walk", 48, false], ["clip_06", 48, true], ["clip_01", 36, false], ["mina_talk_measured", 48, false]]:
				player.play(str(step[0]), 0.5)
				if str(step[0]) == "mina_talk_measured":
					actor.speak_untimed(2.0)
				for tick in int(step[1]):
					player.advance(1.0 / 24.0)
					_seat.visible = bool(step[2]) and tick > 10
					if _seat.visible:
						var hips_at := (actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(hips)).origin
						_seat.position = Vector3(hips_at.x, hips_at.y - 0.115 - SEAT_TOP * 0.5, hips_at.z - 0.03)
					_aim(20.0 + frame_number * 0.4, 1.25, 5.0, 0.9)
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					_write_picture(film.path_join("f_%04d.png" % frame_number))
					frame_number += 1
			print("POSE TEST film ", id, " frames ", frame_number)
		actor.queue_free()
		await _frame(3)
		print("POSE TEST done ", id)
	get_tree().quit(1 if _failed_capture else 0)

var _failed_capture := false


func _write_picture(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		push_error("Failed to capture " + path)
		_failed_capture = true
