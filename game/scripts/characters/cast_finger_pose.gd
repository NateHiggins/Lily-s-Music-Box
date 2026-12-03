extends RefCounted
## Local joint axes for finger flex and thumb opposition. The contact owner
## supplies a palm-relative closing direction and a solved wrist transform.

const DIGITS := ["Thumb","Index","Middle","Ring","Pinky"]
const WEB_CLOSE := 0.62
var wrist := -1
var chains: Array[PackedInt32Array] = []
var _rest: Dictionary = {}
var _forward: Dictionary = {}
var _wrist_rest: Transform3D


func bind(body: Skeleton3D, side: String) -> bool:
	wrist = body.find_bone(side + "Hand")
	if wrist < 0:
		return false
	_wrist_rest = body.get_bone_global_rest(wrist)
	for digit: String in DIGITS:
		var chain := PackedInt32Array()
		for index in range(1, 4):
			var joint := body.find_bone(side + "Hand" + digit + str(index))
			if joint == -1 or body.get_bone_parent(joint) != (wrist if chain.is_empty() else chain[-1]):
				return false
			chain.append(joint)
		for i in 3:
			var joint := chain[i]
			# A terminal bone uses the last link's direction. There does not
			# need to be a separate tip joint in the shipping skeleton.
			var from_bone := body.get_bone_global_rest(chain[mini(i, 1)])
			var to_bone := body.get_bone_global_rest(chain[mini(i + 1, 2)])
			var joint_rest := body.get_bone_global_rest(joint)
			var direction := (to_bone.origin - from_bone.origin).normalized()
			if direction.is_zero_approx():
				return false
			_forward[joint] = joint_rest.basis.orthonormalized().inverse() * direction
			_rest[joint] = body.get_bone_rest(joint)
		chains.append(chain)
	return true


func solve(wrist_pose: Transform3D, closing: Vector3, amount: float,
		flex: Vector3, thumb_flex: Vector3) -> Dictionary:
	var solved := {}
	var rest_frame := _wrist_rest.basis.orthonormalized()
	var current_frame := wrist_pose.basis.orthonormalized()
	var unwound_direction := rest_frame * current_frame.inverse() * closing.normalized()
	var web: Vector3 = _rest[chains[1][0]].origin - _rest[chains[0][0]].origin
	for digit in chains.size():
		var thumb := digit == 0
		var parent := wrist_pose
		var rest_parent := _wrist_rest
		for i in 3:
			var joint := chains[digit][i]
			var local: Transform3D = _rest[joint]
			var rest_global := rest_parent * local
			var direction := unwound_direction
			if thumb:
				direction = direction.lerp(rest_frame * web.normalized(), WEB_CLOSE if i == 0 else .15)
			# Cacheable neutral hinge. Because the axis is joint-local, prior
			# flex carries it with the rest of the finger at every segment.
			var local_close := rest_global.basis.orthonormalized().inverse() * direction
			var axis: Vector3 = (_forward[joint] as Vector3).cross(local_close).normalized()
			if not axis.is_zero_approx():
				var degrees: float = thumb_flex[i] if thumb else flex[i]
				local.basis = local.basis * Basis(axis, deg_to_rad(degrees) * clampf(amount, 0.0, 1.0))
			var posed := parent * local
			solved[joint] = posed
			parent = posed
			rest_parent = rest_global
	return solved

