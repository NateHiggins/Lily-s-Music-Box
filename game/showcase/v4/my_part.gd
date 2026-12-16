extends "res://showcase/v4/musician.gd"
## Reframe the shared instrument and its two grip marks in the glove viewport.
const Hose = preload("res://scripts/player/first_person_hose_arm.gd")
var entry = 0.
var handset = preload("res://showcase/v4/handset.gd").new()


func mount(gloves, city):
	first_person = true
	conductor = city
	gloves.camera.add_child(self)
	gloves.jam_part = self
	add_child(troupe)
	add_child(handset)
	troupe.add_child(troupe.music)
	var marks = [Node3D.new(), Node3D.new()]
	for mark in marks:
		troupe.add_child(mark)
	actor = {"torso": troupe, "hands": marks, "head": self}
	hide()


func make_grips():
	# The local player wears the skinned gloves instead.
	pass


func prepare(gloves, delta):
	var demo = gloves.demo
	var stand = demo.stand
	var jam = stand.jam
	var available = (
		jam.net
		and jam.seat
		and jam.message == ""
		and jam.here.size()
		and jam.here[0] != ""
		and not demo.bill.menu
		and demo.bill.signal_time <= 0.
		and not demo.atelier.visible
		and gloves.visible
		and gloves.gesture in ["idle", "point", "greet", "wave", "reply", "beat"]
		and gloves.prop_action.is_empty()
		and not (
			stand.dedicated
			and (
				jam.tuned
				or jam.kind == jam.DISPATCH
				or jam.workshop
				or jam.studio.active
				or jam.post.booth
				or jam.post.audience
				or jam.playback
				or jam.shelf
				or jam.billiards.active
				or jam.concert.reserved()
			)
		)
	)
	if available and stand.dedicated and jam.phone.linked():
		show()
		troupe.hide()
		entry = 0.
		handset.carry(gloves, jam.phone, delta)
		return
	handset.stow()
	if not available or not jam.pattern:
		hide()
		entry = 0.
		return
	if voice != jam.instrument:
		assemble(jam.instrument)
		entry = 0.
	show()
	troupe.show()
	mask = jam.pattern
	pulse_at = jam.clock / jam.STEP
	perform()
	entry = minf(1., entry + delta * 5.)
	var tilt = Basis.IDENTITY
	var centre = Vector3.ZERO
	var size = 1.
	match voice:
		0:
			centre = Vector3(.393, -.263 + rig.position.y - .178, -.68)
			tilt = Basis(Vector3.BACK, rig.rotation.z - .56)
			size = 1.16
		1:
			centre = Vector3(.235, -.418, -.709)
			tilt = Basis(Vector3.RIGHT, -.22) * Basis(Vector3.BACK, 1.29)
			size = 1.29
		2:
			centre = Vector3(-.16, -.139, -.265)
			tilt = (
				Basis(Vector3.UP, -.76) * Basis(Vector3.RIGHT, 1.42 - (rig.rotation.x + .79) * .4)
			)
			size = 1.48
		3:
			centre = Vector3(0, -.37, -.755)
			tilt = Basis(Vector3.RIGHT, .58)
			size = 1.4
			for i in 2:
				var brush = tools[i]
				var axis = brush.basis.y
				axis.z = -axis.z
				brush.position.z = .045
				brush.basis = Basis(Quaternion(Vector3.UP, axis))
				actor.hands[i].position = rig.transform * brush.position
	centre += Vector3(
		-gloves.sway.x, gloves.sway.y + .009 * gloves.walking * sin(gloves.stride * 2.), 0
	)
	centre.y -= .54 * pow(1. - entry, 3.)
	troupe.transform = (
		Transform3D(tilt.scaled(Vector3.ONE * size), centre) * rig.transform.affine_inverse()
	)


func uses(i):
	return visible and (i == 1 or (not handset.visible and voice != 0))


func hold(gloves, arm, i, delta):
	if handset.visible:
		handset.hold(arm, delta)
		return
	var side = 2 * i - 1
	var grip = actor.hands[i].global_position
	var axis = rig.global_basis.y.normalized()
	if voice == 3:
		axis = tools[i].global_basis.y.normalized()
		grip += axis * .02
	var approach = Vector3(-.32 * side, .19, -1.)
	if voice == 3:
		approach = Vector3(.25 * side, -1., -.6)
	var fingers = approach.slide(axis).normalized()
	var frame = Basis(axis, fingers, -side * axis.cross(fingers))
	var unit = [.84, .76, .60, .79][voice]
	arm.get_parent_node_3d().scale = Vector3(-side, 1., 1.) * unit
	var wrist = grip + frame * Vector3(0., -.06433, .02732) * (unit / .54)
	arm._target = grip
	arm._drawing_seconds = maxf(delta, .001)
	arm.curl = .86
	arm._pose(wrist)
	var hand = Transform3D(frame.scaled(Vector3.ONE * unit * Hose.GLOVE_SCALE), wrist)
	arm.skeleton.set_bone_global_pose(
		arm._hand, arm.skeleton.global_transform.affine_inverse() * hand
	)
	gloves._wrap_digits(arm, 1, false, null)
	for j in 6:
		var finger = arm._fingers[j]
		var bend = [.91, .80, .67, .94][voice]
		if voice == 1 and i == 1 and j < 2:
			bend -= .35
		var rest = arm.skeleton.get_bone_rest(finger).basis.get_rotation_quaternion()
		arm.skeleton.set_bone_pose_rotation(finger, rest * Quaternion(Vector3.RIGHT, -bend))
