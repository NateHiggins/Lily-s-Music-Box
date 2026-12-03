extends Node3D
## Short-lived performance stock for the existing corridor appointment.
const Contact := preload("res://scripts/characters/price_prop_grip.gd")
const SATCHEL := preload("res://assets/props/courier_satchel.glb")
const MATERIALS := {&"CourierCanvas": "monks_cloth", &"CourierLeather": "leather_worn", &"CourierBrass": "brass"}
const HANDLE := Vector3(0.0, .308, -.026)
const SATCHEL_CONTACT_OFFSET := Vector3(-.015, .030, .015)
const FLASK_PIVOT := Vector3(0.0, .14, .018)
const FLASK_CONTACT_OFFSET := Vector3(.0396, .0234, -.0138)

var _cam: AnimatedResident
var _teresa: AnimatedResident
var _cam_hands := Contact.new()
var _teresa_hand := Contact.new()
var _satchel: Node3D
var _flask: MeshInstance3D
var _unloaded := false
var _lower := 0.0
var _rub := 0.0
var _check_flask := 0.0


func bind(cam: AnimatedResident, teresa: AnimatedResident, flask_source: MeshInstance3D) -> bool:
	if not _available(cam) or not _available(teresa) or not is_instance_valid(flask_source) or flask_source.mesh == null:
		return false
	if not _cam_hands.add_arm(cam.cast_body.skeleton, "Right", false) \
			or not _cam_hands.add_arm(cam.cast_body.skeleton, "Left", true) \
			or not _teresa_hand.add_arm(teresa.cast_body.skeleton, "Right", false):
		return false
	_satchel = SATCHEL.instantiate() as Node3D
	for part: StringName in MATERIALS:
		var draw := _satchel.find_child(str(part), true, false) as MeshInstance3D
		if draw == null or draw.mesh == null:
			_satchel.free()
			return false
		var key: String = MATERIALS[part]
		var material := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		material.uv1_triplanar = false
		material.uv1_scale = Vector3.ONE / float(MatLib.SETS[key][3])
		draw.set_surface_override_material(0, material)
		draw.set_meta("v2_material_key", key)
	_satchel.name = "CamCourierSatchel"
	add_child(_satchel)
	_flask = MeshInstance3D.new()
	_flask.name = "TeresaShiftFlask"
	_flask.mesh = flask_source.mesh
	_flask.set_surface_override_material(0, flask_source.get_active_material(0))
	_flask.set_meta("v2_material_key", "nickel_plated")
	add_child(_flask)
	_cam = cam
	_teresa = teresa
	_cam.attention.pipeline.work_hands = _cam_hands
	_teresa.attention.pipeline.work_hands = _teresa_hand
	return true


func _available(actor: AnimatedResident) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.cast_body) \
			and is_instance_valid(actor.cast_body.skeleton) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == null


func _owns(actor: AnimatedResident, contact: RefCounted) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == contact


func owns_hands() -> bool:
	return _owns(_cam, _cam_hands) and _owns(_teresa, _teresa_hand)


func focus_point(beat: String) -> Variant:
	match beat:
		"unload_shoulder": return _satchel.to_global(HANDLE)
		"check_flask": return _flask.to_global(Vector3.UP * .19)
	return null


func _exit_tree() -> void:
	if _owns(_cam, _cam_hands):
		_cam.attention.pipeline.work_hands = null
	if _owns(_teresa, _teresa_hand):
		_teresa.attention.pipeline.work_hands = null


func _joint(actor: AnimatedResident, name: String) -> Vector3:
	var body: Skeleton3D = actor.cast_body.skeleton
	return body.to_global(body.get_bone_global_pose(body.find_bone(name)).origin)


func advance(delta: float, beat: String) -> void:
	_unloaded = _unloaded or beat == "unload_shoulder" or beat == "rest_shoulder" or beat == "check_flask"
	_lower = move_toward(_lower, 1.0 if _unloaded else 0.0, delta / .64)
	_rub = move_toward(_rub, 1.0 if beat == "rest_shoulder" else 0.0, delta / .45)
	_check_flask = move_toward(_check_flask, 1.0 if beat == "check_flask" else 0.0, delta / .56)
	var ease := smoothstep(0.0, 1.0, _lower)
	var forward := _cam.global_basis.z.slide(Vector3.UP).normalized()
	var outside := forward.cross(Vector3.UP)
	var shoulder := _joint(_cam, "RightArm")
	var holder := Basis(Vector3.UP, atan2(forward.x, forward.z)) * Basis(Vector3.UP, lerpf(-.34, -1.10, ease))
	holder = holder.rotated(holder.z, lerpf(-.13, .04, ease))
	var hand := Vector3(shoulder.x, _cam.global_position.y + lerpf(1.05, .93, ease), shoulder.z) \
			+ outside * lerpf(.13, .12, ease) + forward * lerpf(.23, .13, ease)
	_cam_hands.arms[0].target = Transform3D(holder, hand)
	_satchel.global_transform = Transform3D(holder, hand + holder * (SATCHEL_CONTACT_OFFSET - HANDLE))
	var rub_frame := Basis(Vector3.UP.cross(forward), Vector3.UP, forward) * Basis(Vector3.RIGHT, -1.08)
	_cam_hands.arms[1].target = Transform3D(rub_frame, shoulder + forward * .091 + Vector3.DOWN * .064)
	_cam_hands.arms[1].weight = smoothstep(0.0, 1.0, _rub)
	_cam_hands.arms[1].curl = 0.0

	var attention := smoothstep(0.0, 1.0, _check_flask)
	forward = _teresa.global_basis.z.slide(Vector3.UP).normalized()
	shoulder = _joint(_teresa, "RightArm")
	var upright := Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
	var wrist := upright * Basis(Vector3.RIGHT, lerpf(.10, .23, attention))
	hand = Vector3(shoulder.x, _teresa.global_position.y + lerpf(.91, 1.04, attention), shoulder.z) \
			+ forward * lerpf(.20, .26, attention)
	_teresa_hand.arms[0].target = Transform3D(wrist, hand)
	# Fit the loaded hand around the base of the flask with the thumb opposed.
	var flask := wrist * Basis(Vector3.RIGHT, .0924) * Basis(Vector3.UP, -.1368) * Basis(Vector3.BACK, .9964)
	_flask.global_transform = Transform3D(flask, hand + wrist * FLASK_CONTACT_OFFSET - flask * FLASK_PIVOT)
