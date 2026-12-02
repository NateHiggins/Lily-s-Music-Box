extends SkeletonModifier3D
## The caption chair's base pose. The route owns the seat and the root.
var seat := Vector3.ZERO
var paper := Vector3.ZERO
var forward := Vector3.BACK
var amount := 0.0
var working := 0.0
var trace := 0.0
var results: Dictionary = {}

func _process_modification() -> void:
	var body := get_skeleton()
	if body != null:
		apply_base(body)

func apply_base(body: Skeleton3D) -> void:
	if amount <= 0.0:
		return
	var base: Array[Transform3D] = []
	if amount < 1.0:
		for bone in body.get_bone_count():
			base.append(body.get_bone_pose(bone))
	var target := paper.lerp(seat + forward * 0.38 + Vector3.UP * 0.17, 1.0 - working)
	if not pose(body, seat, target, forward, trace, 0.190):
		for bone in base.size():
			body.set_bone_pose(bone, base[bone])
		return
	for bone in base.size():
		body.set_bone_pose(bone, base[bone].interpolate_with(body.get_bone_pose(bone), amount))

func pose(body: Skeleton3D, seat: Vector3, paper: Vector3, forward: Vector3, fraction: float, pelvis_offset: float) -> bool:
	var hips := body.find_bone("Hips")
	var spine := body.find_bone("Spine")
	var wrist := body.find_bone("RightHand")
	var tip := body.find_bone("RightHandIndex3")
	var ring := body.find_bone("RightHandRing3")
	var pinky := body.find_bone("RightHandPinky3")
	if [hips, spine, wrist, tip, ring, pinky].has(-1):
		return false
	var hips_pose := body.get_bone_global_pose(hips)
	var right := forward.cross(Vector3.UP)
	var chair_center := seat + Vector3.UP * pelvis_offset + forward * 0.035
	hips_pose.origin = body.to_local(chair_center)
	body.set_bone_global_pose(hips, hips_pose)
	var body_lean := body.get_bone_global_pose(spine)
	var pitch_axis := (body.global_basis.inverse() * right).normalized()
	body_lean.basis = Basis(pitch_axis, deg_to_rad(-18.0)) * body_lean.basis
	body.set_bone_global_pose(spine, body_lean)
	for side: String in ["Left", "Right"]:
		var ankle := body.find_bone(side + "Foot")
		if ankle < 0:
			return false
		var sign_value := -1.0 if side == "Left" else 1.0
		var foot_rest := body.get_bone_global_rest(ankle)
		var ankle_height := (body.global_basis * foot_rest.origin).y
		var sole_clearance := 0.014
		var feet := seat + right * sign_value * 0.115 + Vector3.UP * (ankle_height - 0.468 + sole_clearance) + forward * 0.402
		if not _limb(body, side + "UpLeg", side + "Leg", side + "Foot", feet,
				feet + right * sign_value * 0.05 + Vector3.UP * 0.29 + forward * 0.31, foot_rest.basis, side.to_lower() + "_ankle"):
			return false
	var joint := body.get_bone_global_pose(wrist)
	var finger_offset := joint.affine_inverse() * body.get_bone_global_pose(tip).origin
	var current_finger := joint.basis * finger_offset
	var reading_direction := (body.global_basis.inverse() * (forward + right * 0.05 - Vector3.UP * 0.18)).normalized()
	if current_finger.length_squared() <= 0.0001:
		return false
	var writing_basis := Basis(Quaternion(current_finger.normalized(), reading_direction)) * joint.basis
	var ring_offset := joint.affine_inverse() * body.get_bone_global_pose(ring).origin
	var pinky_offset := joint.affine_inverse() * body.get_bone_global_pose(pinky).origin
	var roll_left := Basis(reading_direction, -0.33) * writing_basis
	var roll_right := Basis(reading_direction, 0.33) * writing_basis
	var left_score := minf((body.global_basis * (roll_left * ring_offset)).y, (body.global_basis * (roll_left * pinky_offset)).y)
	var right_score := minf((body.global_basis * (roll_right * ring_offset)).y, (body.global_basis * (roll_right * pinky_offset)).y)
	writing_basis = roll_left if left_score > right_score else roll_right
	# Track an imagined line across existing paper, leaving its copy undisclosed.
	var fingertip := paper + right * lerpf(-0.045, 0.045, fraction) + Vector3.UP * 0.061 - forward * 0.09
	var wrist_world := fingertip - body.global_basis * (writing_basis * finger_offset)
	if not _limb(body, "RightArm", "RightForeArm", "RightHand", wrist_world,
			wrist_world + right * 0.48 + Vector3.UP * 0.06 - forward * 0.31, writing_basis, "writing_wrist"):
		return false
	results["last_index_joint_gap_m"] = body.to_global(body.get_bone_global_pose(tip).origin).distance_to(fingertip)
	var left_wrist := body.find_bone("LeftHand")
	if left_wrist < 0:
		return false
	var resting_hand := seat - right * 0.14 + Vector3.UP * 0.17 + forward * 0.15
	return _limb(body, "LeftArm", "LeftForeArm", "LeftHand", resting_hand,
			resting_hand - right * 0.33 + Vector3.UP * 0.02 - forward * 0.27,
			body.get_bone_global_pose(left_wrist).basis, "resting_wrist")

func _limb(body: Skeleton3D, proximal: String, middle: String, distal: String, target: Vector3,
		pole: Vector3, orientation: Basis, label: String) -> bool:
	var start := body.find_bone(proximal)
	var joint := body.find_bone(middle)
	var end := body.find_bone(distal)
	if [start, joint, end].has(-1):
		return false
	var a := body.get_bone_global_pose(start)
	var b := body.get_bone_global_pose(joint)
	var c := body.get_bone_global_pose(end)
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var wanted := body.to_local(target) - a.origin
	if upper < 0.0001 or lower < 0.0001 or wanted.length_squared() < 0.0001:
		return false
	var reach := clampf(wanted.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var line := wanted.normalized()
	var bend := body.to_local(pole) - a.origin
	bend = (bend - line * bend.dot(line)).normalized()
	if bend.length_squared() < 0.5:
		return false
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var height := sqrt(maxf(0.0, upper * upper - along * along))
	var lifted_joint := a.origin + line * along + bend * height
	var lifted_end := a.origin + line * reach
	var upper_rotation := Quaternion((b.origin - a.origin).normalized(), (lifted_joint - a.origin).normalized())
	body.set_bone_global_pose(start, Transform3D(Basis(upper_rotation) * a.basis, a.origin))
	b = body.get_bone_global_pose(joint)
	c = body.get_bone_global_pose(end)
	var lower_rotation := Quaternion((c.origin - b.origin).normalized(), (lifted_end - b.origin).normalized())
	body.set_bone_global_pose(joint, Transform3D(Basis(lower_rotation) * b.basis, b.origin))
	c = body.get_bone_global_pose(end)
	body.set_bone_global_pose(end, Transform3D(orientation, c.origin))
	results[label + "_error_m"] = body.to_global(c.origin).distance_to(target)
	return true
