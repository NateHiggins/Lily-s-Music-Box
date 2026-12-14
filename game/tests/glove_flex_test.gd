extends Node
## Sample the actual mirrored V3 skeletons. Signed bend is measured relative
## to each joint's rest frame, independent of camera or wrist rotation.
var player: Node
var orchestra: Node
var gloves := preload("res://showcase/gloves.gd").new()
var errors: Array[String] = []
var samples := 0


func _ready() -> void:
	RealityState.persistence_enabled = false
	add_child(gloves)
	gloves.setup(self)
	gloves.set_process(false)
	gloves.set_physics_process(false)
	run.call_deferred()


func check_hand(i: int) -> void:
	var arm = gloves.arms[i]
	var rig: Skeleton3D = arm.skeleton
	for bone in arm._fingers:
		var rest := rig.get_bone_rest(bone).basis
		var axis := rest.inverse() * (rig.get_bone_pose_rotation(bone) * Vector3.UP)
		samples += 1
		if not axis.is_finite() or axis.z > .001:
			errors.append("%s hand %d %s flexed backwards %.4f" % [
				gloves.gesture, i, rig.get_bone_name(bone), axis.z])


func run() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if gloves.arms.size() != 2 or out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		get_tree().quit(2)
		return
	gloves.contact = Vector2(.7,.58)
	for pose in ["idle","greet","door","point","push","lens","inspect","wind","umbrella","dread","double_take","shield","marvel","catch","victory","wilt"]:
		gloves.gesture = pose
		for tick in 36:
			gloves.time += .05
			gloves.age = tick * .05
			gloves.idle = 13. * tick / 36.
			gloves.stride = tick * .38
			gloves.focus_turn = sin(gloves.stride)
			for i in 2:
				gloves._animate(i, .05, 1.)
				check_hand(i)
			if tick == 12:
				await RenderingServer.frame_post_draw
				if gloves.view.get_texture().get_image().save_png(out.path_join(pose+".png")) != OK:
					errors.append("Cannot capture " + pose)
	for i in 2:
		for bottle in [false,true]:
			gloves._wrap_digits(gloves.arms[i], i, false, null, bottle)
			check_hand(i)
	for line in errors.slice(0, 6):
		push_error(line)
	print("GLOVE FLEX ", samples, " joints sampled, ", errors.size(), " failures")
	get_tree().quit(0 if errors.is_empty() and samples == 6936 else 1)
