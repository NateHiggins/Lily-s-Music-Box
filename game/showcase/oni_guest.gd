extends StaticBody3D
const ViewInput = preload("res://showcase/input_device.gd")

## Audience member and optional opponent. The bar owns her game dialogue.
const SPOT := Vector3(.96, -2.798, 32.85)
const Model := preload("res://showcase/oni_guest.scn")
# Input can arrive after a mouse turn and before the next physics tick.
# Resolve the same current ray for the prompt and the interaction.
var in_sight: bool:
	get: return _aimed_now()
var nod_strength := 0.
const AXIS_X := Vector3.RIGHT
var skeleton: Skeleton3D
var bones := {}
var bar: Node
var room: Node3D
var stage_local := Vector3(-1.6, -1.45, 36.2)
var time := 0.0
var glance := 0.0
var next_glance := 6.0
var head_yaw := 0.0
var head_pitch := 0.0


func setup(host: Node) -> void:
	bar = host
	room = bar.room
	room.add_child(self)
	position = SPOT
	var bounce := OmniLight3D.new()
	bounce.light_color = Color("#ffc394")
	bounce.light_energy = 1.55
	bounce.omni_range = 2.1
	bounce.light_specular = .15
	bounce.position = Vector3(0,1.71,.82)
	add_child(bounce)
	rotation.y = atan2(-1.5 - SPOT.x, 36.2 - SPOT.z)
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .235
	capsule.height = 1.64
	body.position.y = capsule.height * .5
	body.shape = capsule
	add_child(body)
	var scene := Model.instantiate()
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(i)] = i
	pose(0., 0., 0., 0.)


func _aimed_now() -> bool:
	if not is_instance_valid(bar) or not is_instance_valid(bar.post) or not bar.post.active:
		return false
	var eye: Camera3D = bar.player.camera
	var target := global_position + Vector3.UP * 1.42
	var gap := target - eye.global_position
	if not ViewInput.player_view(eye) or gap.length_squared() > 14.44 or gap.normalized().dot(-eye.global_basis.z) < .955:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position, target, 1, [bar.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == self


func _turn(bone_name: String, axis: Vector3, degrees: float) -> void:
	if not bones.has(bone_name):
		return
	var b: int = bones[bone_name]
	var xf := skeleton.get_bone_global_pose(b)
	xf.basis = Basis(axis, deg_to_rad(degrees)) * xf.basis
	skeleton.set_bone_global_pose(b, xf)


func pose(nod: float, yaw: float, pitch: float, breathe: float) -> void:
	skeleton.reset_bone_poses()
	_stand(nod, breathe)
	# Watch the stage; nod on the pulse; glance at the visitor now and then.
	_turn("neck", Vector3.UP, yaw * .4)
	_turn("Head", Vector3.UP, yaw * .6)
	_turn("Head", AXIS_X, pitch + 7.0 * nod)


func _stand(nod: float, breathe: float) -> void:
	# Weight on the right leg, left knee eased, a small bob from the knees on the beat.
	if bones.has("Hips"):
		var b: int = bones["Hips"]
		var xf := skeleton.get_bone_global_pose(b)
		xf.origin.y -= (0.008 + 0.012 * nod) / maxf(absf(skeleton.global_basis.get_scale().y), 0.0001)
		xf.basis = Basis(Vector3.FORWARD, deg_to_rad(-3.0)) * xf.basis
		skeleton.set_bone_global_pose(b, xf)
	_turn("Spine02", AXIS_X, -2.0 + breathe)
	_turn("Spine02", Vector3.FORWARD, 4.0)
	_turn("LeftUpLeg", AXIS_X, -9.0 - 3.0 * nod)
	_turn("LeftLeg", AXIS_X, 15.0 + 5.0 * nod)
	_turn("RightUpLeg", AXIS_X, -2.0 - 2.0 * nod)
	_turn("RightLeg", AXIS_X, 3.0 + 3.0 * nod)
	for side in ["Left", "Right"]:
		_turn(side + "Arm", AXIS_X, -6.0)
		_turn(side + "ForeArm", AXIS_X, -22.0)


func _process(delta: float) -> void:
	if skeleton == null or not is_instance_valid(bar):
		return
	time += delta
	var pulse := 0.0
	if bar.act == bar.Act.LIVE and is_instance_valid(bar.get("session")):
		pulse = float(bar.session._feel.pulse(bar.session._transport._seconds))
	nod_strength = pulse
	# Aim: the stage, unless she is glancing at the visitor.
	var target := room.to_global(stage_local)
	glance -= delta
	if glance <= 0.0 and time > next_glance:
		glance = 2.2
		next_glance = time + 9.0 + 7.0 * fposmod(time * 0.618, 1.0)
	var talking: bool = is_instance_valid(bar.post) and is_instance_valid(bar.post.games) and bar.post.games.held and bar.post.games.talking
	if (glance > 0.0 or talking) and ViewInput.player_view(bar.player.camera):
		target = bar.player.camera.global_position
	var local := skeleton.global_transform.affine_inverse() * target
	var head := skeleton.get_bone_global_rest(bones.get("Head", 0)).origin
	var to := (local - head).normalized()
	var want_yaw := clampf(rad_to_deg(atan2(to.x, to.z)), -70.0, 70.0)
	var want_pitch := clampf(rad_to_deg(-asin(clampf(to.y, -1.0, 1.0))), -25.0, 25.0)
	var ease := 1.0 - exp(-delta * 3.0)
	head_yaw = lerpf(head_yaw, want_yaw, ease)
	head_pitch = lerpf(head_pitch, want_pitch, ease)
	pose(pulse, head_yaw, head_pitch, 1.2 * sin(time * 1.6))
	if talking:
		_turn("RightForeArm", AXIS_X, -35.0 + 4.0*sin(time*2.))
		_turn("Head", Vector3.FORWARD, 6.)
