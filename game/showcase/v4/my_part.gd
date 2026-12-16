extends "res://showcase/v4/musician.gd"
## Reframe the shared instrument and its two grip marks in the glove viewport.
const Hose = preload("res://scripts/player/first_person_hose_arm.gd")
# Offset of the cylindrical grip in Hand space, positive inward bends
# and the two opposed thumb directions. Both arms use the same skin.
const WRAPS = [
	[.074, -.033454, .74, .58, Vector3(-.11479,.03328,-.828), Vector3(-.50771,.50744,-.71316)],
	[.0615, -.048487, .54, 1.36, Vector3(.07091,-.48573,-.714), Vector3(-.31134,.25182,-.91707)],
	[.065, -.057934, .32, 1.36, Vector3(.11977,-.62232,-.684), Vector3(-.25966,.18455,-.97073)],
	[.080, -.024221, .36, 1.24, Vector3(-.23208,.36107,-.90), Vector3(-.63173,.66889,-.58438)]
]
const REED_OPEN = Vector2(.12, 1.08)
const INDEX_PAD = Vector3(.041056, .11928, -.042211)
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
		and jam.here.size() >= 9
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
	if not available or not jam.here[5] or jam.here[7]:
		hide()
		entry = 0.
		return
	if voice != jam.here[8]:
		assemble(jam.here[8])
		entry = 0.
	show()
	troupe.show()
	mask = jam.here[5]
	pulse_at = jam.clock / jam.STEP
	perform()
	entry = minf(1., entry + delta * 5.)
	var tilt = Basis.IDENTITY
	var centre = Vector3.ZERO
	var size = 1.
	match voice:
		0:
			centre = Vector3(.393, -.263 + rig.position.y - .178, -.68)
			tilt = Basis(Vector3.RIGHT, -.72) * Basis(Vector3.BACK, -.34 - .64 * rig.rotation.z)
			size = 1.16
		1:
			centre = Vector3(.218, -.372, -.754)
			tilt = Basis(Vector3.RIGHT, -.22) * Basis(Vector3.BACK, 1.29)
			size = 1.29
		2:
			centre = Vector3(-.042, -.136, -.267)
			tilt = (
				Basis(Vector3.UP, -.41) * Basis(Vector3.RIGHT, 1.37 - (rig.rotation.x + .79) * .4)
				* Basis(Vector3.UP, PI)
			)
			size = 1.48
		3:
			centre = Vector3(0, -.332, -.805)
			tilt = Basis(Vector3.RIGHT, .58)
			size = 1.4
	centre += Vector3(
		-gloves.sway.x, gloves.sway.y + .009 * gloves.walking * sin(gloves.stride * 2.), 0
	)
	centre.y -= .54 * pow(1. - entry, 3.)
	troupe.transform = (
		Transform3D(tilt.scaled(Vector3.ONE * size), centre) * rig.transform.affine_inverse()
	)


func uses(i):
	return visible and (i == 1 or (not handset.visible and voice != 0))


func hold(_gloves, arm, i, delta):
	if handset.visible:
		handset.hold(arm, delta)
		return
	var side = 2 * i - 1
	var grip = actor.hands[i].global_position
	var axis = rig.global_basis.y.normalized()
	var approach = Vector3(-.32 * side, .19, -1.)
	var unit = [.84, .76, .60, .79][voice]
	var wrap = WRAPS[voice]
	var centre = Vector3(0., wrap[0], wrap[1])
	var picking = voice == 1 and i == 1
	match voice:
		1:
			if picking:
				# The distal pad meets the string as the other fingers trail it.
				grip = rig.to_global(pluck)
				axis = (rig.global_basis * Vector3(-.53, .85, 0.)).normalized()
				approach = rig.global_basis * Vector3(.85, .53, 0.)
				centre = INDEX_PAD
			else:
				# Reach from below the fingerboard with the thumb behind it.
				axis = -axis
				approach = rig.global_basis * Vector3(.34, 0., .94)
		2:
			approach = rig.global_basis * Vector3(side * .55, 0., .83)
		3:
			axis = tools[i].global_basis.y.normalized()
			grip = tools[i].to_global(Vector3.UP * .036)
			approach = Vector3(.28 * side, .75, -1.)
	var reach = approach.slide(axis).normalized()
	var frame = Basis(axis, reach, -side * axis.cross(reach))
	arm.get_parent_node_3d().scale = Vector3(-side, 1., 1.) * unit
	var wrist = grip - frame * centre * (unit * Hose.GLOVE_SCALE)
	arm._target = grip
	arm._drawing_seconds = maxf(delta, .001)
	arm.curl = .86
	arm._pose(wrist)
	var hand = Transform3D(frame.scaled(Vector3.ONE * unit * Hose.GLOVE_SCALE), wrist)
	var bones = arm.skeleton
	bones.set_bone_global_pose(arm._hand, bones.global_transform.affine_inverse() * hand)
	if picking:
		oppose(arm, Vector3(.2, .7, -.35), Vector3(.1, .95, -.25))
	else:
		oppose(arm, wrap[4], wrap[5])
	for j in 6:
		var finger = arm._fingers[j]
		var half = j % 2
		var bend = wrap[2 + half]
		if picking:
			bend = .45 if j < 2 else (.24 + .06 * release)
		elif voice == 1:
			# The fingerboard ends below the strings, so stop on the
			# raised strings before reaching a full wrap around the neck.
			var pad = j >> 1
			var closed = [.358, .403, .365][pad] if half == 0 else 1.16
			bend = lerpf(.27 if half == 0 else 1.03, closed, stopped[pad])
		elif voice == 2:
			bend = lerpf(REED_OPEN[half], bend, key_down[3 * i + (j >> 1)])
		var rest = bones.get_bone_rest(finger).basis.get_rotation_quaternion()
		bones.set_bone_pose_rotation(finger, rest * Quaternion(Vector3.RIGHT, -bend))


func oppose(arm, first, second):
	var bones = arm.skeleton
	var root = arm._thumbs[0]
	var tip = arm._thumbs[1]
	bones.set_bone_pose_position(root, bones.get_bone_rest(root).origin)
	var rest = bones.get_bone_rest(root).basis
	var orient = Basis(Quaternion(rest.y.normalized(), first.normalized())) * rest
	bones.set_bone_pose_rotation(root, orient.get_rotation_quaternion())
	var distal = bones.get_bone_rest(tip).basis
	var end = Quaternion(distal.y.normalized(), orient.inverse() * second.normalized())
	bones.set_bone_pose_rotation(tip, end * distal.get_rotation_quaternion())
