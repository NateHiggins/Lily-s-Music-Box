extends Node3D
## Compare the rebuilt cast playing the shared cast clip library through ResidentMovesLibrary.
## Report the lowest foot joint relative to rest. This is not shoe mesh contact.
const Presentation := preload("res://scripts/characters/cast_model_presentation.gd")
const Club := preload("res://showcase/supper_club.gd")
const BASE := "res://assets/characters/cast"
const CLIPS: Array[String] = ["clip_01", "walk", "clip_06", "mina_walk", "clip_03", "formal_bow"]
const FEET: Array[String] = ["LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot"]


func _ready() -> void:
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		notice.visible = false
	run.call_deferred()


func _parts(notes: Dictionary, letter: String) -> Array:
	var parts: Array = []
	for part: String in notes:
		if str(notes[part].get("set", "")) == letter:
			parts.append(part)
	return parts


func _lowest(skeleton: Skeleton3D) -> float:
	var low := 99.0
	for bone: String in FEET:
		var index := skeleton.find_bone(bone)
		low = minf(low, (skeleton.global_transform * skeleton.get_bone_global_pose(index)).origin.y)
	return low


func run() -> void:
	RealityState.persistence_enabled = false
	var out := OS.get_environment("SHOT_DIR")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set SHOT_DIR to a writable directory")
		get_tree().quit(2)
		return
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.3, 0.31, 0.33)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.8, 0.8, 0.82)
	environment.environment.ambient_light_energy = 0.5
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 28, 0)
	key.light_energy = 1.2
	key.shadow_enabled = true
	add_child(key)
	var floor_draw := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14, 6)
	floor_draw.mesh = plane
	add_child(floor_draw)
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var people: Array[String] = []
	for folder: String in DirAccess.get_directories_at(BASE):
		if ResourceLoader.exists("%s/%s/%s.gltf" % [BASE, folder, folder]):
			people.append(folder)
	people.sort()
	var letter := OS.get_environment("SET") if not OS.get_environment("SET").is_empty() else "club"
	if letter == "club":
		people.assign(Club.OUTFITS.keys())
	var requested := OS.get_environment("PEOPLE").split(",", false)
	if not requested.is_empty():
		people.clear()
		for id in requested:
			if id != id.get_file() or not ResourceLoader.exists("%s/%s/%s.gltf" % [BASE, id, id]):
				_refuse("Unknown cast member " + id)
				return
			people.append(id)
	if people.is_empty() or letter not in ["a", "b", "c", "club"]:
		_refuse("Empty cast or invalid wardrobe")
		return
	var report := {"wardrobe": letter, "samples_per_clip": 12, "cloth": {}, "rows": []}
	# A single depth plane makes the shoes visible. Release each group before loading the next.
	for start in range(0, people.size(), 4):
		var actors := []
		var group := people.slice(start, start + 4)
		for index in group.size():
			var id: String = group[index]
			var source := "%s/%s/%s.gltf" % [BASE, id, id]
			var probe := Presentation.Wardrobe.new()
			probe.person_id = id
			probe.read_wardrobe(source.get_base_dir())
			var parts: Array = Club.OUTFITS.get(id, []) if letter == "club" else _parts(probe.notes, letter)
			var actor := Presentation.new()
			actor.configure(id, source, parts, "at_ease")
			add_child(actor)
			actor.position.x = (index - (group.size() - 1) * .5) * 1.48
			if not actor.ready_ok or parts.is_empty():
				_refuse("Wardrobe failed for %s %s" % [id, actor.errors])
				return
			if letter == "club":
				Club.dress(actor)
				var audit := _cloth_audit(actor)
				report.cloth[id] = audit
				if not audit.errors.is_empty():
					_refuse("%s %s" % [id, audit.errors])
					return
			actor.set_process(false)
			for bone in FEET:
				if actor.skeleton.find_bone(bone) < 0:
					_refuse(id + " missing " + bone)
					return
			actor.skeleton.reset_bone_poses()
			var rest := _lowest(actor.skeleton)
			ResidentMovesLibrary.apply(actor.model)
			var players := actor.model.find_children("*", "AnimationPlayer", true, false)
			if players.is_empty():
				_refuse(id + " missing AnimationPlayer")
				return
			actors.append({"actor":actor, "player":players[0], "rest":rest, "id":id})
		camera.position = Vector3(0, 1.12, 6)
		camera.look_at(Vector3(0, .9, 0))
		camera.fov = rad_to_deg(2.0 * atan(maxf(1.25, .76 * group.size() * get_viewport().size.y / get_viewport().size.x) / 6.0))
		for clip in CLIPS:
			for row in actors:
				var player: AnimationPlayer = row.player
				if not player.has_animation(clip):
					_refuse(row.id + " missing " + clip)
					return
				player.play(clip)
				player.pause()
				row.low = INF
				row.high = -INF
			var image := "%s_%02d_%s.png" % [letter, start, clip]
			for step in 12:
				for row in actors:
					var player: AnimationPlayer = row.player
					player.seek(player.get_animation(clip).length * step / 12.0, true)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				for row in actors:
					var delta := _lowest(row.actor.skeleton) - float(row.rest)
					row.low = minf(row.low, delta)
					row.high = maxf(row.high, delta)
				if step == 4 and get_viewport().get_texture().get_image().save_png(out.path_join(image)) != OK:
					_refuse("Cannot write " + image)
					return
			for row in actors:
				report.rows.append({"person":row.id, "clip":clip, "image":image,
					"min_delta_m":row.low, "max_delta_m":row.high})
		for row in actors:
			row.actor.queue_free()
		await get_tree().process_frame
	var file := FileAccess.open(out.path_join("motion.json"), FileAccess.WRITE)
	if not file:
		_refuse("Cannot write motion.json")
		return
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print("MOVES sampled ", report.rows.size(), " actor/clip pairs")
	get_tree().quit(0)


func _refuse(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)


# Inspect the skinned, imported panels after tailoring. Mirrored UV islands
# can legitimately use either sign. Only a broken tangent frame fails.
func _cloth_audit(actor: Presentation) -> Dictionary:
	var audit := {"positive":0, "negative":0, "errors":[], "parts":actor.wardrobe.worn.values()}
	if actor.wardrobe.worn.has("head") or audit.parts.size() != Club.OUTFITS[actor.person_id].size():
		audit.errors.append("Unexpected wardrobe")
	for part in actor.skeleton.get_children():
		if not part is MeshInstance3D or part.is_queued_for_deletion():
			continue
		for surface in part.mesh.get_surface_count():
			var mat = part.get_active_material(surface)
			if not mat is ShaderMaterial or mat.shader != Club.CLOTH:
				continue
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var tangents = arrays[Mesh.ARRAY_TANGENT]
			if tangents == null or tangents.size() != normals.size() * 4:
				if mat.get_shader_parameter("relief") > 0.:
					audit.errors.append(str(part.name) + " missing tangents")
				continue
			for j in normals.size():
				var k := j * 4
				var axis := Vector3(tangents[k], tangents[k+1], tangents[k+2])
				var sign_w: float = tangents[k+3]
				if not axis.is_finite() or absf(absf(sign_w) - 1.) > .01 or axis.cross(normals[j]).length() < .5:
					audit.errors.append(str(part.name) + " degenerate tangent")
					break
				audit["positive" if sign_w > 0. else "negative"] += 1
	return audit
