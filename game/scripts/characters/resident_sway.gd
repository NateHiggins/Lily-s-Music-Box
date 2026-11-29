extends SkeletonModifier3D
## A standing body's slow weight shift and small rocks, written on top of the
## resident's own pose pipeline. The owner sets the two angles each frame and
## frees this node when it lets the resident go.

var bone := -1
## Skeleton-space axes from the rig profile.
var up := Vector3.UP
var forward := Vector3.BACK
## Degrees: side to side, and forward.
var sway := 0.0
var rock := 0.0


func fit(profile: RefCounted) -> bool:
	if profile == null or not profile.has("spine_low"):
		return false
	bone = int(profile.bones.spine_low)
	up = profile.up
	forward = profile.forward
	return bone >= 0


func _process_modification_with_delta(_delta: float) -> void:
	var body := get_skeleton()
	if body == null or bone < 0 or (is_zero_approx(sway) and is_zero_approx(rock)):
		return
	var side := up.cross(forward).normalized()
	var turn := Basis(forward, deg_to_rad(sway)) * Basis(side, deg_to_rad(rock))
	var pose := body.get_bone_global_pose(bone)
	body.set_bone_global_pose(bone, Transform3D(turn * pose.basis, pose.origin))
