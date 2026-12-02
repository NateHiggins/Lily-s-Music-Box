extends Node3D
## Model presentation only. Caller owns place, attendance and conversations.
## StandPose supplies the base before the existing one-writer pose modifier;
## FaceController is the only morph writer. No collision or interaction, and no
## clips unless the owner asks: drive_with_clips() grafts the shared cast clips
## and from then on a clip supplies the base pose in the stand pose's place
## (still one base writer). A caller that never asks is exactly as before.
const Wardrobe := preload("res://scripts/characters/resident_wardrobe.gd")
const WISPS_SHADER := preload("res://shaders/stage_wisps.gdshader")
const Face := preload("res://scripts/characters/face_controller.gd")
const Stand := preload("res://scripts/characters/stand_pose.gd")
const Attention := preload("res://scripts/characters/resident_attention.gd")
const Skirt := preload("res://scripts/characters/skirt_follow.gd")
const Recipes := preload("res://scripts/characters/cast_material_recipes.gd")
const Hair := preload("res://scripts/characters/cast_hair_presentation.gd")
const SKIN_AREAS: Array[String] = ["arms", "chest", "feet", "hands", "head", "hips", "legs", "trunk"]
const REQUIRED_FACE: Array[String] = ["eyeBlinkLeft", "eyeBlinkRight", "viseme_PP", "viseme_kk", "viseme_SS", "viseme_E", "viseme_aa", "viseme_O", "viseme_U", "viseme_FF", "viseme_nn", "viseme_DD", "jawOpen", "eyeLookInLeft", "eyeLookOutLeft", "eyeLookInRight", "eyeLookOutRight", "eyeLookUpLeft", "eyeLookUpRight", "eyeLookDownLeft", "eyeLookDownRight"]

var ready_ok := false
var model: Node3D
var skeleton: Skeleton3D
var face: Node
var hair: Hair
var attention: Node
var wardrobe: RefCounted
var errors: Array[String] = []
## Diagnostics only: negative fixtures collect the same strict refusals quietly.
var report_errors := true
## Why the last wear() was refused; empty when it was not.
var last_refusal := ""
var _trying := false
var person_id := ""
var _source_model := ""
var _parts: Array = []
var _pose_name := "at_ease"
var _stand: RefCounted
var _skirt: SkeletonModifier3D
var _configured := false
var _active := true
var _applied_active: Variant = null
var _clock := 0.0
## True once the owner has asked for clips: the stand pose is silent and the clip player is the base writer.
var clip_driven := false
var _clip_player: AnimationPlayer
## Authored seated drapes (Omni w39b8516474ec): part -> {"seated": [MeshInstance3D], "standing": [MeshInstance3D]}.
## A gown part may ship <id>__<part>_seated beside it: its skirt laid as a seated cloth on the thighs and shins
## (art/tools/build_seated_drape.py). While the wearer sits it is shown in place of the standing skirt.
var _drapes: Dictionary = {}
var _draped := false
## Held off-storey (scripts/building/orison_v2_storey_presentation_gate.gd): while
## the body lies wholly beyond the player's storey its face, attention, skirt
## and hair stop and its pose is not written. The pose clock keeps running and
## the face takes the held time in one step on release, so nothing restarts.
## A speaking or conversing body is never held, and a new line releases it.
var storey_held := false
var _held_face_time := 0.0
const DRAPE_ON := 0.7
const DRAPE_OFF := 0.4


func configure(id: String, source_model: String, parts: Array, pose_name: String = "at_ease") -> void:
	if is_inside_tree() or _configured:
		_fail("configure must be called exactly once before add_child")
		return
	person_id = id
	_source_model = source_model
	_parts = parts.duplicate()
	_pose_name = pose_name
	_configured = true


func _fail(message: String) -> void:
	if _trying:
		# A change of clothes being tried out: note the refusal and touch nothing.
		if last_refusal.is_empty():
			last_refusal = message
		return
	errors.append(message)
	ready_ok = false
	visible = false
	set_process(false)
	if face != null:
		face.stop_speaking()
		face.set_process(false)
	if attention != null:
		attention.set_process(false)
		attention.pipeline.active = false
	if _skirt != null:
		_skirt.active = false
	if hair != null:
		hair.set_presentation_active(false)
	if report_errors:
		push_error("CAST PRESENTATION %s: %s" % [person_id, message])


func _ready() -> void:
	visible = false
	process_priority = -100
	set_process(false)
	add_to_group(&"cast_presentation")
	if not _configured or not errors.is_empty() or person_id.is_empty():
		_fail("missing valid pre-tree configuration")
		return
	if not _source_model.begins_with("res://") or not ResourceLoader.exists(_source_model):
		_fail("base model must be an imported resource: " + _source_model)
		return
	var packed := load(_source_model) as PackedScene
	if packed == null:
		_fail("base is not a PackedScene")
		return
	var instance := packed.instantiate()
	model = instance as Node3D
	if model == null:
		instance.free()
		_fail("base scene is not Node3D")
		return
	add_child(model)
	var bodies := model.find_children("*", "Skeleton3D", true, false)
	if bodies.size() != 1 or not model.find_children("*", "AnimationPlayer", true, false).is_empty():
		_fail("expected one motion-free shared skeleton")
		return
	skeleton = bodies[0] as Skeleton3D
	if skeleton.get_bone_count() != 76:
		_fail("base does not carry the 76-bone shared contract")
		return
	var areas: Array[String] = []
	for draw: MeshInstance3D in model.find_children("Skin_*", "MeshInstance3D", true, false):
		areas.append(str(draw.name).trim_prefix("Skin_"))
	areas.sort()
	if areas != SKIN_AREAS:
		_fail("base must contain all eight named skin partitions exactly once")
		return
	wardrobe = Wardrobe.new()
	if not wardrobe.bind(model, person_id) or wardrobe.skeleton != skeleton:
		_fail("shared wardrobe cannot bind base")
		return
	wardrobe.read_wardrobe(_source_model.get_base_dir())
	if not _dress(_parts):
		return
	_stand = Stand.new()
	if not _stand.load_table() or not _stand.poses.has(_pose_name) or not _stand.apply(skeleton, _pose_name, false, 0.0, 0.0):
		_fail("authored stand pose missing; A-pose fallback refused")
		return
	attention = Attention.install(self, model, person_id)
	if attention == null or str(attention.pipeline.profile.family) != "mpfb_mixamo_76":
		_fail("shared measured profile/attention pipeline did not bind")
		return
	# Added after PosePipeline; only skirt-chain bones are written by this layer.
	_skirt = Skirt.new()
	skeleton.add_child(_skirt)
	if not _skirt.bind():
		_fail("skirt-chain contract incomplete")
		return
	face = Face.new()
	add_child(face)
	if not face.bind(model, person_id) or not face.can_speak_shapes():
		_fail("shared face controller cannot bind speech shapes")
		return
	for shape: String in REQUIRED_FACE:
		if not face.targets.has(shape):
			_fail("required facial channel missing: " + shape)
			return
	hair = Hair.new()
	add_child(hair)
	if not hair.bind(model, person_id):
		_fail("shared hair presentation refused: " + "; ".join(PackedStringArray(hair.errors)))
		return
	ready_ok = true
	set_active(_active)


## What a list of parts comes to, slot by slot, or an empty table (with the refusal recorded) when it is not a
## whole outfit. One part to a slot. An outer layer and headwear are optional. A whole outfit (a suit, a dress,
## a robe) stands for the slots its note says it replaces. Top, bottom and feet must each be worn or stood for:
## nobody is shown half dressed.
func _outfit(parts: Array) -> Dictionary:
	var slots: Dictionary = {}
	for part: Variant in parts:
		var key := str(part)
		if not wardrobe.notes.has(key):
			_fail("missing wardrobe note: " + key)
			return {}
		var note: Dictionary = wardrobe.notes[key]
		var slot := str(note.get("slot", ""))
		if int(note.get("schema_version", 0)) != 1 or str(note.get("person", "")) != person_id or str(note.get("part", "")) != key or slot not in Wardrobe.SLOTS or slots.has(slot):
			_fail("invalid or duplicate current wardrobe slot: " + key)
			return {}
		slots[slot] = key
	var stood_for: Dictionary = {}
	for slot: String in slots:
		for taken: Variant in (wardrobe.notes[slots[slot]] as Dictionary).get("replaces", []):
			if str(taken) != slot:
				stood_for[str(taken)] = true
	for taken: String in stood_for:
		slots.erase(taken)
	for needed: String in ["top", "bottom", "feet"]:
		if not slots.has(needed) and not stood_for.has(needed):
			_fail("current intake requires top, bottom and feet; partial dress refused")
			return {}
	return slots


func _dress(parts: Array) -> bool:
	var slots := _outfit(parts)
	if slots.is_empty():
		return false
	wardrobe.wear(slots.values(), _load_part)
	if not errors.is_empty():
		return false
	return _settle(slots)


func _settle(slots: Dictionary) -> bool:
	for slot: String in slots:
		if str(wardrobe.worn.get(slot, "")) != str(slots[slot]):
			_fail("requested garment did not mount: " + str(slots[slot]))
			return false
	if wardrobe.worn.size() != slots.size() or wardrobe.mesh_count() < slots.size():
		_fail("wardrobe produced an incomplete visible set")
		return false
	# On a change of clothes the hair already wears its shader; the check is of the imported materials.
	var hair_bound := hair != null and hair.ready_ok
	if hair_bound:
		hair.lift_materials()
	_lift_wisps()
	var material_errors := Recipes.validate(model, person_id)
	if hair_bound:
		hair.restore_materials()
	if not material_errors.is_empty():
		_fail("cast material contract: " + "; ".join(PackedStringArray(material_errors)))
		return false
	_parts = slots.values()
	_sway_wisps()
	_bind_drapes()
	return true


## Seated drapes for what is worn now: mount any a worn part ships, drop those of parts taken off.
func _bind_drapes() -> void:
	for part: String in _drapes.keys():
		if part not in _parts:
			for draw: MeshInstance3D in _drapes[part].seated:
				if is_instance_valid(draw):
					draw.queue_free()
			_drapes.erase(part)
	var extension := _source_model.get_extension().to_lower()
	for worn: Variant in _parts:
		var part := str(worn)
		if _drapes.has(part):
			continue
		var path := _source_model.get_base_dir().path_join("%s__%s_seated.%s" % [person_id, part, extension])
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		var source := packed.instantiate() if packed != null else null
		if source == null:
			continue
		var bodies := source.find_children("*", "Skeleton3D", true, false)
		if bodies.size() != 1 or (bodies[0] as Skeleton3D).get_bone_count() != skeleton.get_bone_count():
			source.free()
			push_warning("seated drape skeleton mismatch: " + path)
			continue
		var seated: Array[MeshInstance3D] = []
		var standing: Array[MeshInstance3D] = []
		for draw: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			var stands := skeleton.get_node_or_null("%s_%s" % [part, draw.name]) as MeshInstance3D
			if stands == null:
				continue
			draw.owner = null
			draw.get_parent().remove_child(draw)
			skeleton.add_child(draw)
			draw.skeleton = NodePath("..")
			draw.name = "%s_seated_%s" % [part, draw.name]
			draw.sorting_offset = stands.sorting_offset
			draw.visible = false
			seated.append(draw)
			standing.append(stands)
		source.free()
		if not seated.is_empty():
			_drapes[part] = {"seated": seated, "standing": standing}
	_draped = false
	_show_drapes(_draped)


func _show_drapes(sitting: bool) -> void:
	for part: String in _drapes:
		for draw: MeshInstance3D in _drapes[part].seated:
			if is_instance_valid(draw):
				draw.visible = sitting
		for draw: MeshInstance3D in _drapes[part].standing:
			if is_instance_valid(draw):
				draw.visible = not sitting


## True while a seated drape is being shown.
func draped() -> bool:
	return _draped and not _drapes.is_empty()


## The check is of the imported materials: take the swaying strands back to theirs first.
func _lift_wisps() -> void:
	for draw: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in (draw.mesh.get_surface_count() if draw.mesh != null else 0):
			var bound := draw.get_surface_override_material(surface)
			if bound is ShaderMaterial and (bound as ShaderMaterial).shader == WISPS_SHADER:
				draw.set_surface_override_material(surface, null)


## Change clothes. The same rules as at first dressing. Everything is checked before anything is taken off:
## the outfit must be whole, every new garment must load, fit the skeleton and pass the material check. A
## refused change returns false with the reason in last_refusal and leaves the person exactly as they were.
func wear(parts: Array) -> bool:
	if not ready_ok:
		return false
	last_refusal = ""
	_trying = true
	var slots := _outfit(parts)
	var fresh: Dictionary = {}
	for slot: String in slots:
		var part := str(slots[slot])
		if str(wardrobe.worn.get(slot, "")) == part:
			continue
		var source := _load_part(part)
		if source == null:
			break
		fresh[part] = source
		var faults: Array[String] = []
		if source is Node3D:
			faults = Recipes.validate(source as Node3D, person_id)
		else:
			faults.append("garment scene is not Node3D: " + part)
		if not faults.is_empty():
			_fail("cast material contract: " + "; ".join(PackedStringArray(faults)))
			break
	_trying = false
	if slots.is_empty() or not last_refusal.is_empty():
		for part: String in fresh:
			(fresh[part] as Node).free()
		if last_refusal.is_empty():
			last_refusal = "not a whole outfit"
		return false
	wardrobe.wear(slots.values(), func(part: String) -> Node: return fresh.get(part))
	return _settle(slots)


## The loose strands of a sculpted stage hairdo drift a little (stage_wisps.gdshader). Each wisps surface keeps
## its imported textures and colour; only the motion is added. A part with no wisps is left exactly as imported.
func _sway_wisps() -> void:
	for draw: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if draw.mesh == null:
			continue
		for surface in draw.mesh.get_surface_count():
			var source := draw.get_active_material(surface)
			if source is not BaseMaterial3D or not str(source.resource_name).contains("_stage_wisps_"):
				continue
			var standard := source as BaseMaterial3D
			var swaying := ShaderMaterial.new()
			swaying.shader = WISPS_SHADER
			swaying.resource_name = standard.resource_name + "_sway"
			swaying.set_shader_parameter("albedo_tex", standard.albedo_texture)
			swaying.set_shader_parameter("albedo_color", standard.albedo_color)
			swaying.set_shader_parameter("normal_tex", standard.normal_texture)
			swaying.set_shader_parameter("use_normal", standard.normal_enabled and standard.normal_texture != null)
			# An imported ORM material packs roughness in the green channel of its ORM texture.
			var rough_texture: Texture2D = (standard as ORMMaterial3D).orm_texture if standard is ORMMaterial3D else standard.roughness_texture
			swaying.set_shader_parameter("rough_tex", rough_texture)
			swaying.set_shader_parameter("use_rough", rough_texture != null)
			swaying.set_shader_parameter("roughness", standard.roughness)
			swaying.set_shader_parameter("alpha_cut", standard.alpha_scissor_threshold if standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
			draw.set_surface_override_material(surface, swaying)


## Paint for the face: a transparent picture in the head's own texture space, made by art/tools/cast_makeup.py
## and kept beside the model as <person>_makeup_<name>.png. It is laid over the head's skin on the same mesh,
## so it moves with every expression. An empty name takes it off. Returns false when there is no such picture.
func set_makeup(makeup: String) -> bool:
	if not ready_ok:
		return false
	var heads := model.find_children("Skin_head", "MeshInstance3D", true, false)
	if heads.size() != 1:
		return false
	var head := heads[0] as MeshInstance3D
	if makeup.is_empty():
		head.material_overlay = null
		return true
	var path := _source_model.get_base_dir().path_join("%s_makeup_%s.png" % [person_id, makeup])
	if not ResourceLoader.exists(path):
		return false
	var paint := StandardMaterial3D.new()
	paint.resource_name = "makeup_" + makeup
	paint.albedo_texture = load(path) as Texture2D
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = 0.42
	paint.metallic = 0.0
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	head.material_overlay = paint
	return true


## The parts now worn, one to a slot.
func worn_parts() -> Array:
	return _parts.duplicate()


func _load_part(part: String) -> Node:
	var extension := _source_model.get_extension().to_lower()
	var path := _source_model.get_base_dir().path_join("%s__%s.%s" % [person_id, part, extension])
	if not ResourceLoader.exists(path):
		_fail("garment resource missing: " + path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		_fail("garment is not a PackedScene: " + path)
		return null
	var source := packed.instantiate()
	var bodies := source.find_children("*", "Skeleton3D", true, false)
	if bodies.size() != 1:
		source.free()
		_fail("garment has no unique shared skeleton: " + part)
		return null
	var other := bodies[0] as Skeleton3D
	if other.get_bone_count() != skeleton.get_bone_count():
		source.free()
		_fail("garment bone count mismatch: " + part)
		return null
	for index in skeleton.get_bone_count():
		var name_in_base := skeleton.get_bone_name(index)
		var match_index := other.find_bone(name_in_base)
		if match_index < 0 or not skeleton.get_bone_global_rest(index).is_equal_approx(other.get_bone_global_rest(match_index)):
			source.free()
			_fail("garment rest skeleton mismatch: " + part + "/" + name_in_base)
			return null
	if source.find_children("*", "MeshInstance3D", true, false).is_empty():
		source.free()
		_fail("garment has no meshes: " + part)
		return null
	return source


func set_active(enabled: bool) -> void:
	_active = enabled
	if not ready_ok:
		visible = false
		return
	if _applied_active == enabled:
		return
	_applied_active = enabled
	visible = enabled
	if not enabled:
		face.stop_speaking()
		face.look(Vector2.ZERO)
		# Clear any residual speech before suspending the facial writer.
		face.step(0.25)
		attention.conversing = false
		attention.pipeline.rest()
	face.set_process(enabled)
	attention.set_process(enabled)
	attention.pipeline.active = enabled
	_skirt.active = enabled
	hair.set_presentation_active(enabled)
	if _clip_player != null and is_instance_valid(_clip_player):
		_clip_player.active = enabled
	set_process(enabled)
	if enabled and storey_held:
		_apply_storey_hold()
	elif not enabled:
		_held_face_time = 0.0


func set_storey_held(held: bool) -> void:
	if held and (face == null or attention == null or face.is_speaking() or attention.conversing):
		held = false
	if held == storey_held:
		return
	storey_held = held
	if ready_ok and _active:
		_apply_storey_hold()


func _apply_storey_hold() -> void:
	var run := not storey_held
	if run and _held_face_time > 0.0:
		face.step(_held_face_time)
	_held_face_time = 0.0
	face.set_process(run)
	attention.set_process(run)
	_skirt.active = run
	hair.set_presentation_active(run)


func _process(delta: float) -> void:
	if not ready_ok or not _active:
		return
	_clock += delta
	if storey_held:
		_held_face_time += delta
		return
	# Exact imported signature: (skeleton, name, mirror, time, life).
	# life=0 prevents a second breathing/sway owner beneath PosePipeline.
	if not clip_driven:
		if not _stand.apply(skeleton, _pose_name, false, _clock, 0.0):
			_fail("base stand pose failed after readiness")
			return
	_look_with_eyes()
	if not _drapes.is_empty() and _skirt != null:
		# The skirt layer reads how the legs sit each frame; a little slack either way so the cloth does not flicker.
		var sits: float = _skirt.sitting_now
		if (not _draped and sits > DRAPE_ON) or (_draped and sits < DRAPE_OFF):
			_draped = not _draped
			_show_drapes(_draped)


## For an owner that moves this person about (a resident on a route): graft the shared cast clips and hand the
## base pose to them. Returns the clip player, or null when the clips are not installed, in which case nothing
## changes and the stand pose carries on. The attention layer, the skirt and the face go on as before, over the clip.
func drive_with_clips() -> AnimationPlayer:
	if not ready_ok:
		return null
	if _clip_player != null and is_instance_valid(_clip_player):
		return _clip_player
	if not ResidentMovesLibrary.apply(model):
		return null
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.size() != 1:
		return null
	_clip_player = players[0] as AnimationPlayer
	_clip_player.active = _active
	clip_driven = true
	return _clip_player


func _look_with_eyes() -> void:
	var pipeline: Node = attention.pipeline
	pipeline.breath_arousal = face.breath_arousal()
	if not attention.is_looking() or pipeline.frames == 0:
		face.look(Vector2.ZERO)
		return
	var forward: Vector3 = pipeline.facing_world()
	var up: Vector3 = skeleton.global_basis.orthonormalized() * pipeline.profile.up
	up = (up - forward * up.dot(forward)).normalized()
	var left := up.cross(forward).normalized()
	var toward: Vector3 = pipeline.focus_point() - pipeline.eye_world()
	if toward.length_squared() < 0.000001:
		face.look(Vector2.ZERO)
		return
	toward = toward.normalized()
	face.look(Vector2(rad_to_deg(atan2(toward.dot(left), toward.dot(forward))), rad_to_deg(asin(clampf(toward.dot(up), -1.0, 1.0)))))


func speak_cues(cues: Array) -> void:
	set_storey_held(false)
	if ready_ok and _active:
		face.speak(cues)


func speak_untimed(seconds: float) -> void:
	set_storey_held(false)
	if ready_ok and _active:
		face.speak_untimed(seconds)


func stop_speaking() -> void:
	if face != null:
		face.stop_speaking()


func express(expression: String, intensity: float = 1.0) -> void:
	if ready_ok and _active:
		face.express(expression, intensity)
