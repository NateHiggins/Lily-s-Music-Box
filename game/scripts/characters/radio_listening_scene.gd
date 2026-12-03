extends Node
## Cal starts to reach toward the real radio and thinks better of it. The actor
## never grabs the knob. The wooden chair carries its own off-axis sound cue.

const HandContact := preload("res://scripts/characters/price_prop_grip.gd")
const CHAIR_CUE := &"story.listening_chair"
const SOURCE := &"ordinary_oy04_chair"

var _pipeline: Node
var _juno_attention: Node
var _body: Skeleton3D
var _knob: Node3D
var _chair: Node3D
var _sound: Node
var _hand := HandContact.new()
var _reach := 0.0
var _glance_left := 0.0
var _played := false


func bind(cal: AnimatedResident, juno: AnimatedResident, knob: Node3D,
		chair: Node3D, sound: Node) -> bool:
	if not is_instance_valid(cal) or not is_instance_valid(juno) \
			or not is_instance_valid(cal.cast_body) or not is_instance_valid(cal.attention) \
			or not is_instance_valid(juno.attention) or not is_instance_valid(knob) \
			or not is_instance_valid(chair):
		return false
	var pipeline: Node = cal.attention.pipeline
	var body: Skeleton3D = cal.cast_body.skeleton
	if not is_instance_valid(pipeline) or pipeline.work_hands != null \
			or not is_instance_valid(body) or not _hand.add_arm(body, "Right", true):
		return false
	_pipeline = pipeline
	_juno_attention = juno.attention
	_body = body
	_knob = knob
	_chair = chair
	_sound = sound
	_hand.arms[0].weight = 0.0
	_hand.arms[0].curl = 0.10
	_pipeline.work_hands = _hand
	return true


func owns_hand() -> bool:
	return is_instance_valid(_pipeline) and _pipeline.work_hands == _hand \
			and is_instance_valid(_body) and is_instance_valid(_knob)


func advance(delta: float, beat: String) -> void:
	var wanted := 0.0
	match beat:
		"begin_reach": wanted = 0.47
		"caught_reaching": wanted = 0.88
		"hold_reach": wanted = 0.88
	_reach = move_toward(_reach, wanted, delta / 0.40)
	var arm: Dictionary = _hand.arms[0]
	arm.weight = smoothstep(0.0, 1.0, _reach)
	var shoulder: Vector3 = _body.to_global(_body.get_bone_global_pose(arm.shoulder).origin)
	var to_knob := _knob.global_position - shoulder
	var forward := to_knob.slide(Vector3.UP).normalized()
	if not forward.is_zero_approx():
		var goal := shoulder + to_knob.normalized() * minf(0.34, to_knob.length() * 0.71)
		arm.target = Transform3D(Basis(Vector3.UP.cross(forward), Vector3.UP, forward), goal)
	else:
		arm.weight = 0.0
	if beat == "hear_chair" and not _played:
		_played = true
		_glance_left = 0.64
		if is_instance_valid(_sound) and is_instance_valid(_chair):
			_sound.present_3d(CHAIR_CUE, _chair.global_position + Vector3.UP * 0.45, 1.0, SOURCE)
	_glance_left = maxf(0.0, _glance_left - delta)
	if is_instance_valid(_juno_attention) and is_instance_valid(_chair):
		if _glance_left > 0.0:
			_juno_attention.set_scene_look(self, _chair.global_position + Vector3.UP * 0.45)
		else:
			_juno_attention.clear_scene_look(self)


func _exit_tree() -> void:
	if is_instance_valid(_pipeline) and _pipeline.work_hands == _hand:
		_pipeline.work_hands = null
	if is_instance_valid(_juno_attention):
		_juno_attention.clear_scene_look(self)
	if _played and is_instance_valid(_sound):
		_sound.release_source(SOURCE, CHAIR_CUE)

