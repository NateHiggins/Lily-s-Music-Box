extends RefCounted
## One pose-pipeline contact writer for the ordinary Price brothers scene.

const FingerPose := preload("res://scripts/characters/cast_finger_pose.gd")

const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const CUP_FLEX := Vector3(96, 46, 23)
const CUP_THUMB_FLEX := Vector3(35, 40, 25)
const CUP_THUMB_OPPOSITION := Vector2(-20, -40)
const CUP_MIDDLE_SPLAY := deg_to_rad(12.0)
var arms: Array[Dictionary] = []


func add_arm(body: Skeleton3D, side: String, paper: bool, local_hinges := false) -> bool:
	var shoulder := body.find_bone(side + "Arm")
	var elbow := body.find_bone(side + "ForeArm")
	var wrist := body.find_bone(side + "Hand")
	var index := body.find_bone(side + "HandIndex1")
	var middle := body.find_bone(side + "HandMiddle1")
	var pinky := body.find_bone(side + "HandPinky1")
	if mini(shoulder, mini(elbow, mini(wrist, mini(index, mini(middle, pinky))))) < 0:
		return false
	var rest := body.get_bone_global_rest(wrist)
	var forward := (body.get_bone_global_rest(middle).origin - rest.origin).normalized()
	var across := (body.get_bone_global_rest(index).origin - body.get_bone_global_rest(pinky).origin).slide(forward).normalized()
	var palm := forward.cross(across)
	var grip := rest.origin.lerp(body.get_bone_global_rest(middle).origin, .73) + palm * .012
	var digits: Array[PackedInt32Array] = []
	for finger: String in FINGERS:
		var chain := PackedInt32Array()
		for joint in range(1, 4):
			var bone := body.find_bone(side + "Hand" + finger + str(joint))
			if bone < 0:
				return false
			chain.append(bone)
		digits.append(chain)
	var finger_pose: RefCounted
	if local_hinges:
		finger_pose = FingerPose.new()
		if not finger_pose.bind(body, side):
			return false
	arms.append({"shoulder": shoulder, "elbow": elbow, "wrist": wrist,
		"frame": Basis(across, forward.cross(across), forward).inverse() * rest.basis,
		"grip": rest.affine_inverse() * grip, "digits": digits, "paper": paper, "finger_pose": finger_pose,
		"target": Transform3D.IDENTITY, "weight": 1.0, "curl": 1.0, "reachable": false})
	return true


func posture_turn(_body: Skeleton3D) -> Quaternion:
	return Quaternion.IDENTITY


func apply(body: Skeleton3D, write: Callable) -> void:
	for arm: Dictionary in arms:
		arm.reachable = false
		if arm.weight <= 0.0:
			continue
		_pose_arm(body, write, arm)


func _pose_arm(body: Skeleton3D, write: Callable, arm: Dictionary) -> void:
	var grip: Transform3D = body.global_transform.affine_inverse() * arm.target
	var shoulder := body.get_bone_global_pose(arm.shoulder)
	var elbow := body.get_bone_global_pose(arm.elbow)
	var wrist := body.get_bone_global_pose(arm.wrist)
	var weight: float = arm.weight
	var wanted_basis: Basis = grip.basis.orthonormalized() * arm.frame
	# Bone composition can leave a small amount of scale in the wrist basis.
	# Interpolate rotations before handing the pose to the skeleton.
	var wrist_basis := wrist.basis.orthonormalized().slerp(wanted_basis.orthonormalized(), weight)
	var goal := wrist.origin.lerp(grip.origin - wanted_basis * arm.grip, weight)
	var upper := shoulder.origin.distance_to(elbow.origin)
	var lower := elbow.origin.distance_to(wrist.origin)
	var reach := goal - shoulder.origin
	var length := reach.length()
	if length < absf(upper - lower) + .002 or length > upper + lower - .002:
		return
	var direction := reach / length
	var pole := (elbow.origin - shoulder.origin).slide((wrist.origin - shoulder.origin).normalized()).slide(direction)
	if pole.length_squared() < .000001:
		pole = Vector3.DOWN.slide(direction)
	if pole.length_squared() < .000001:
		return
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var bend := shoulder.origin + direction * along + pole.normalized() * sqrt(maxf(0.0, upper * upper - along * along))
	var swing := Quaternion((elbow.origin - shoulder.origin).normalized(), (bend - shoulder.origin).normalized())
	if not write.call(arm.shoulder, Transform3D(Basis(swing) * shoulder.basis, shoulder.origin), "contact"):
		return
	elbow = body.get_bone_global_pose(arm.elbow)
	wrist = body.get_bone_global_pose(arm.wrist)
	swing = Quaternion((wrist.origin - elbow.origin).normalized(), (goal - elbow.origin).normalized())
	if not write.call(arm.elbow, Transform3D(Basis(swing) * elbow.basis, elbow.origin), "contact"):
		return
	wrist = body.get_bone_global_pose(arm.wrist)
	if not write.call(arm.wrist, Transform3D(wrist_basis, wrist.origin), "contact"):
		return
	arm.reachable = true
	arm.tracking_m = body.to_global(wrist.origin).distance_to(body.to_global(goal))
	_curl_fingers(body, write, arm, grip.basis.orthonormalized())


func _curl_fingers(body: Skeleton3D, write: Callable, arm: Dictionary, frame: Basis) -> void:
	var amount: float = arm.weight * arm.curl
	if arm.finger_pose != null:
		var flex := Vector3(20, 23, 11) if arm.paper else Vector3(62, 65, 23)
		var thumb := Vector3(10, 13, 10) if arm.paper else Vector3(34, 36, 25)
		var wrist := body.get_bone_global_pose(arm.wrist)
		var poses: Dictionary = arm.finger_pose.solve(wrist, frame.y, amount, flex, thumb)
		for bone: int in poses:
			var current := body.get_bone_global_pose(bone)
			write.call(bone, current.interpolate_with(poses[bone], arm.weight), "contact")
		return
	for finger in FINGERS.size():
		var thumb := finger == 0
		var degrees := CUP_THUMB_FLEX if thumb else CUP_FLEX
		if arm.paper:
			degrees = Vector3(20, 23, 11)
			if thumb:
				degrees *= .40
		var chain: PackedInt32Array = arm.digits[finger]
		for joint in chain.size():
			var bone := chain[joint]
			var parent := body.get_bone_global_pose(body.get_bone_parent(bone))
			var pose := parent * body.get_bone_rest(bone)
			# Oppose the thumb around the handle independently of the four
			# fingers. Both adjustments relax as the cup comes to bear.
			if thumb and joint == 0 and not arm.paper:
				var swing := Basis(frame.z, deg_to_rad(CUP_THUMB_OPPOSITION.x) * amount)
				var yaw := Basis(frame.y, deg_to_rad(CUP_THUMB_OPPOSITION.y) * amount)
				pose.basis = swing * yaw * pose.basis
			pose.basis = Basis(-frame.x, deg_to_rad(degrees[joint]) * amount) * pose.basis
			# Clear the ceramic at the middle knuckle while keeping the handle pinch.
			if finger == 2 and joint == 0 and not arm.paper:
				pose.basis = Basis(frame.y, CUP_MIDDLE_SPLAY * amount) * pose.basis
			var blended := body.get_bone_global_pose(bone).interpolate_with(pose, arm.weight)
			write.call(bone, blended, "contact")
