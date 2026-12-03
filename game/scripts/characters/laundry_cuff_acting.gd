extends RefCounted
## The laundry appointment's cuff cue. Routes and dialogue keep their authority.

const Grip := preload("res://scripts/characters/price_prop_grip.gd")
const PHASE := "ordinary:OY03"
const OMAR := "omar_bell"
const LENA := "lena_ortiz"
const LIFT_SECONDS := .52
const REST_SECONDS := .44

var _omar: AnimatedResident
var _hold: Grip
var _lift := 0.0
var _rig: Skeleton3D
var _watch_wrist := false
var _wrist_world := Vector3.INF


func bind(actor: AnimatedResident) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(actor.attention) \
			or not is_instance_valid(actor.cast_body) or not is_instance_valid(actor.cast_body.skeleton):
		return false
	var pipeline = actor.attention.pipeline
	if not is_instance_valid(pipeline) or pipeline.work_hands != null:
		return false
	var hand := Grip.new()
	if not hand.add_arm(actor.cast_body.skeleton, "Right", true, true):
		return false
	_omar = actor
	_hold = hand
	_hold.arms[0].weight = 0.0
	pipeline.work_hands = _hold
	_rig = actor.cast_body.skeleton
	_rig.skeleton_updated.connect(_capture_wrist)
	return true


func advance(delta: float, node: String, partner_world: Vector3) -> void:
	if not owns_hand():
		release()
		return
	var asking := node == ResidentConversations.performance_node_id(1)
	var inspect := node == ResidentConversations.performance_node_id(2)
	var share := 1.0 if asking else (.64 if inspect else 0.0)
	_watch_wrist = asking or inspect
	if not _watch_wrist:
		_wrist_world = Vector3.INF
	var seconds := LIFT_SECONDS if share > _lift else REST_SECONDS
	_lift = move_toward(_lift, share, delta / seconds)
	var arm := _hold.arms[0]
	var ease := smoothstep(0.0, 1.0, _lift)
	arm.weight = ease
	if ease <= 0.0:
		return
	var forward := _omar.global_basis.z.slide(Vector3.UP).normalized()
	var outside := forward.cross(Vector3.UP)
	var partner_delta := (partner_world - _omar.global_position).slide(Vector3.UP)
	var inward := clampf(partner_delta.normalized().dot(outside), -.65, .65)
	var shoulder := _rig.to_global(_rig.get_bone_global_pose(int(arm.shoulder)).origin)
	# Keep the elbow close. The cleaned cuff comes into view while he checks it.
	var origin := shoulder + outside * (.08 + .045 * inward) + forward * .24 + Vector3.DOWN * .27
	var aim := (forward - outside * .22 + Vector3.DOWN * .19).normalized()
	var palm := (Vector3.DOWN * .82 - outside * .3).slide(aim).normalized()
	var frame := Basis(palm.cross(aim), palm, aim)
	arm.target = Transform3D(frame, origin)
	arm.curl = .56


func focus_point(node: String) -> Vector3:
	if node in [ResidentConversations.performance_node_id(1), ResidentConversations.performance_node_id(2)]:
		return _wrist_world
	return Vector3.INF


func _capture_wrist() -> void:
	if not _watch_wrist or not owns_hand() or not _hold.arms[0].reachable:
		return
	var bone: int = _hold.arms[0].wrist
	_wrist_world = _rig.to_global(_rig.get_bone_global_pose(bone).origin)


func _owns_slot() -> bool:
	return _hold != null and is_instance_valid(_omar) and is_instance_valid(_omar.attention) \
			and is_instance_valid(_omar.attention.pipeline) and _omar.attention.pipeline.work_hands == _hold


func owns_hand() -> bool:
	return _owns_slot() and is_instance_valid(_rig) and is_instance_valid(_omar.cast_body) \
			and _omar.cast_body.skeleton == _rig


func release() -> void:
	if is_instance_valid(_rig) and _rig.skeleton_updated.is_connected(_capture_wrist):
		_rig.skeleton_updated.disconnect(_capture_wrist)
	if _owns_slot():
		_omar.attention.pipeline.work_hands = null
	_hold = null
	_omar = null
	_rig = null
	_watch_wrist = false
	_wrist_world = Vector3.INF
	_lift = 0.0
