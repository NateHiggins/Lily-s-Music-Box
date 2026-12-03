extends RefCounted
## Physical business for the studio exchange. The visit owns admission and time.
const Call := preload("res://scripts/characters/iris_studio_call.gd")
const Grip := preload("res://scripts/characters/price_prop_grip.gd")
const DOME := "F05_C_STUDIO_LT_FLUSH_DOME"
const ENCOUNTER := "OY06"
const PHASE := "ordinary:" + ENCOUNTER
const CUFF_LIFT_SECONDS := .50
const CUFF_RELEASE_SECONDS := .44
const CUFF_LIFT_M := .09
const CUFF_ROLL := .21

var _call: Call
var _lamp: Node
var _host: AnimatedResident
var _guest: AnimatedResident
var _hand: Grip
var _raise := 0.0


func setup(runtime: Node3D, studio_call: Call) -> void:
	_call = studio_call
	if _call == null:
		return
	_lamp = runtime.adapter.resolve(DOME)
	_host = _call._host.actor as AnimatedResident
	_guest = _call._guest.actor as AnimatedResident


func ready(arrived: Callable) -> bool:
	return _call != null and _call._phase == Call.Phase.RECEIVED and _call._in_window \
			and _call._inside_called and _call._host.destination == Call.HOST_STUDIO \
			and _call._guest.destination == Call.STUDIO and arrived.call(Call.HOST) and arrived.call(Call.GUEST)


func can_start(arrived: Callable) -> bool:
	if not ready(arrived) or not is_instance_valid(_lamp) or not bool(_lamp.get("powered")) \
			or not is_instance_valid(_guest.cast_body):
		return false
	var worn: Array = _guest.cast_body.worn_parts()
	# Rhea's ink-blue jacket covers the arms. Her suit can supply the sleeve
	# directly on a day without either of the other outer garments.
	return "b_over" in worn or ("b_top" in worn and "a_over" not in worn and "c_over" not in worn)


func face_partner(delta: float, arrived: Callable) -> void:
	if not ready(arrived):
		return
	_face(_host, _guest, delta)
	_face(_guest, _host, delta)


func _face(actor: AnimatedResident, partner: AnimatedResident, delta: float) -> void:
	var toward := partner.global_position - actor.global_position
	actor.global_rotation.y = rotate_toward(actor.global_rotation.y, atan2(toward.x, toward.z), delta * 2.3)


func advance(delta: float, node: String) -> void:
	if not is_instance_valid(_guest) or not is_instance_valid(_guest.attention) \
			or not is_instance_valid(_guest.attention.pipeline) or not is_instance_valid(_guest.cast_body):
		return
	var pipeline: Node = _guest.attention.pipeline
	var rig: Skeleton3D = _guest.cast_body.skeleton
	if not is_instance_valid(rig):
		return
	# Rhea listens through Iris's first two lines, then presents the sleeve
	# on "Which part?" Keep it visible for Iris's answer.
	var showing := node == ResidentConversations.performance_node_id(2) \
			or node == ResidentConversations.performance_node_id(3)
	if _hand == null and not showing:
		return
	if _hand == null and pipeline.work_hands == null:
		var hand := Grip.new()
		if not hand.add_arm(rig, "Right", false):
			return
		_hand = hand
		pipeline.work_hands = hand
	if _hand == null or pipeline.work_hands != _hand:
		release()
		return
	var seconds := CUFF_LIFT_SECONDS if showing else CUFF_RELEASE_SECONDS
	_raise = move_toward(_raise, 1.0 if showing else 0.0, delta / seconds)
	if not showing and _raise <= 0.0:
		release()
		return
	var arm: Dictionary = _hand.arms[0]
	var share := smoothstep(0.0, 1.0, _raise)
	var forward := _guest.global_basis.z.slide(Vector3.UP).normalized()
	var outside := forward.cross(Vector3.UP)
	var shoulder := rig.to_global(rig.get_bone_global_pose(int(arm.shoulder)).origin)
	var palm := Basis(Vector3.UP.cross(forward), Vector3.UP, forward) * Basis(Vector3.RIGHT, -.40)
	palm = palm * Basis(Vector3.FORWARD, CUFF_ROLL * share)
	var wrist := shoulder + outside * .12 + forward * .29 + Vector3.DOWN * (.24 - CUFF_LIFT_M * share)
	arm.target = Transform3D(palm, wrist)
	arm.weight = share
	arm.curl = .12


func release() -> void:
	if is_instance_valid(_guest) and is_instance_valid(_guest.attention) \
			and is_instance_valid(_guest.attention.pipeline) and _guest.attention.pipeline.work_hands == _hand:
		_guest.attention.pipeline.work_hands = null
	_hand = null
	_raise = 0.0
