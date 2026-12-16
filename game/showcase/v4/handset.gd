extends Node3D
## Handheld Vantry call set. The glove camera has its own world and no lights.
## Batch the mouldings into a single cel, leaving only the moving key and
## three glass pilot lights separate. Measurements below are in millimetres.
const INK = Color("120f17")
const CASE = Color("302d36")
const EDGE = Color("4a4650")
const RIM = Color("ffdca0")
const BRASS = Color("c39250")
const OXIDE = Color("775137")
const ENAMEL = Color("2d5a56")
const BONE = Color("eadab4")
const TOP = Basis(Vector3.RIGHT, -PI / 2)
const SIDE = Basis(Vector3.UP, -PI / 2)
const SCALE_MM = .001
var grip = Node3D.new()
var bar = Node3D.new()
var pressure = 0.
var live = false
var talking = false
var hearing = false
var _entry = 0.
var _lift = 0.
var _pilots = []
var _stock = SurfaceTool.new()


func _init():
	name = "ServiceSet"
	hide()
	add_child(grip)
	add_child(bar)
	bar.name = "SendBar"
	grip.name = "RightGrip"


func stow():
	if not live:
		return
	hide()
	live = false
	talking = false
	hearing = false
	pressure = 0.
	_entry = 0.
	_lift = 0.
	bar.position.x = -.028
	_signal()


func carry(gloves, phone, delta):
	if _pilots.is_empty():
		_build()
	show()
	if not live or talking != phone.talking or hearing != phone.hearing:
		live = true
		talking = phone.talking
		hearing = phone.hearing
		_signal()
	pressure = move_toward(pressure, float(talking), 16. * delta)
	bar.position.x = -.028 + .004 * pressure
	_entry = minf(1., _entry + delta * 5.)
	_lift = lerpf(_lift, float(talking), 1. - exp(-12. * delta))
	var target = Vector2(.76 - .033 * _lift, .815 - .086 * _lift)
	var camera = gloves.camera
	var anchor = camera.to_local(camera.project_position(Vector2(gloves.view.size) * target, .625))
	anchor += Vector3(
		-gloves.sway.x, gloves.sway.y + .007 * gloves.walking * sin(gloves.stride * 2.), 0
	)
	anchor.y -= .40 * pow(1. - _entry, 3.)
	position = anchor
	rotation = Vector3(-.32 + .08 * _lift, -.21 - .035 * _lift, .12 + .065 * _lift)


func _signal():
	_pilots[0].albedo_color = Color("7dffc3") if live else Color("24433c")
	_pilots[1].albedo_color = Color("ffda69") if hearing else Color("774125")
	_pilots[2].albedo_color = Color("ff5c37") if talking else Color("64262c")


func _build():
	_stock.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Narrow waist under the three fingers, flared battery foot and speaker.
	_plate(Vector3.ZERO, Vector3(48, 40, 148), 16, CASE, TOP)
	_plate(Vector3(0, -71, 0), Vector3(54, 46, 9), 14, INK, TOP)
	_plate(Vector3(0, -68, 0), Vector3(55, 47, 3), 14, BRASS, TOP)
	_plate(Vector3(0, -78, 0), Vector3(56, 48, 12), 14, CASE, TOP)
	_plate(Vector3(0, 71, 0), Vector3(66, 50, 12), 13, OXIDE, TOP)
	_plate(Vector3(0, 74, 0), Vector3(76, 55, 8), 13, BRASS, TOP)
	_plate(Vector3(0, 109, 0), Vector3(85, 58, 72), 13, CASE, TOP)
	_plate(Vector3(0, 138, 0), Vector3(86, 59, 3), 13, BRASS, TOP)
	# Concentric turned bezels, black speaker cloth, stepped grille bars.
	for layer in [[31, 32, INK], [33, 30, BRASS], [35, 27, OXIDE], [36, 25, INK]]:
		_disc(Vector3(0, 106, layer[0]), layer[1], 5, layer[2])
	for j in range(-3, 4):
		var w = sqrt(24. * 24. - j * j * 37.) * 2.
		_plate(Vector3(0, 106 + 6 * j, 39), Vector3(w, 3.3, 3), 1.6, BRASS)
	_plate(Vector3(0, 106, 41), Vector3(7, 47, 3), 3, EDGE)
	_disc(Vector3(0, 106, 43), 8, 3, RIM)
	_disc(Vector3(0, 106, 45), 6, 3, ENAMEL)
	_disc(Vector3(0, 106, 47), 2.7, 2, BRASS)
	for side in [-1, 1]:
		for level in [83, 129]:
			_disc(Vector3(side * 34, level, 29), 3, 3, BRASS if level * side != -83 else BONE)
			_plate(
				Vector3(side * 34, level, 30.6),
				Vector3(4, 1, 1),
				.4,
				INK,
				Basis(Vector3.BACK, side * .55)
			)
	# Green carrier, amber receiver and ruby transmitter. A green enamel
	# escutcheon separates these from the small carbon microphone below.
	_plate(Vector3(0, 23, 21), Vector3(43, 23, 5), 7, BRASS)
	_plate(Vector3(0, 23, 24), Vector3(40, 20, 3), 6, ENAMEL)
	for i in 3:
		_disc(Vector3(13 * (i - 1), 23, 26), 6, 3, OXIDE)
		_disc(Vector3(13 * (i - 1), 23, 28), 5, 3, INK)
		_disc(Vector3(13 * (i - 1) - 1, 25, 33), 1.35, 1, BONE)
	_disc(Vector3(0, -15, 21), 18, 6, BRASS)
	_disc(Vector3(0, -15, 25), 15, 4, INK)
	for j in range(-2, 3):
		_plate(Vector3(j * 5, -15, 28), Vector3(3, 25 - j * j * 2, 3), 1.45, EDGE)
	_plate(Vector3(0, -49, 21), Vector3(32, 12, 3), 3, OXIDE)
	_plate(Vector3(0, -49, 23), Vector3(29, 10, 2), 2, BRASS)
	for side in [-1, 1]:
		_disc(Vector3(11 * side, -49, 24), 1.7, 1.5, INK)
	# Brass aerial in a turned ceramic insulator. Keep the stowed length
	# so walking and turning leave the central sight line clear.
	for part in [
		[147, 10, 6, OXIDE],
		[153, 8, 10, BONE],
		[159, 9, 4, BRASS],
		[171, 4, 23, BRASS],
		[191, 2.3, 22, RIM],
		[203, 4, 7, INK]
	]:
		_disc(Vector3(-30, part[0], -9), part[1], part[2], part[3], TOP)
	_disc(Vector3(-6, 148, -9), 11, 9, INK, TOP)
	_disc(Vector3(-6, 155, -9), 10, 9, BRASS, TOP)
	for j in 12:
		var spin = Basis(Vector3.UP, j * TAU / 12.)
		_plate(Vector3(-6, 155, -9) + spin.z * 10., Vector3(2, 8, 2), .9, OXIDE, spin)
	# Forward-facing hood, with a blind rear cap toward the player.
	_disc(Vector3(23, 144, -6), 18, 50, CASE)
	_disc(Vector3(23, 144, -31), 19, 9, BRASS)
	_disc(Vector3(23, 144, -36), 15, 5, BONE)
	_disc(Vector3(23, 144, 18), 14, 7, OXIDE)
	_disc(Vector3(23, 144, 22), 11, 4, EDGE)
	_plate(Vector3(-22, 0, -4), Vector3(22, 121, 7), 4, OXIDE, SIDE)
	_finish(self)

	_stock.begin(Mesh.PRIMITIVE_TRIANGLES)
	_plate(Vector3.ZERO, Vector3(24, 113, 12), 5, INK, SIDE)
	for j in range(-6, 7):
		_plate(Vector3(-6, j * 8, 0), Vector3(19, 3, 2), 1.4, BRASS if abs(j) == 6 else EDGE, SIDE)
	_finish(bar)
	bar.position = Vector3(-.028, 0, -.004)
	for i in 3:
		_stock.begin(Mesh.PRIMITIVE_TRIANGLES)
		_disc(Vector3(13 * (i - 1), 23, 30), 4.6, 5, Color.WHITE)
		_pilots.append(_finish(self))
	_stock.clear()


func _finish(parent):
	var draw = MeshInstance3D.new()
	draw.mesh = _stock.commit()
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	draw.material_override = paint
	parent.add_child(draw)
	return paint


func _disc(center, radius, thickness, color, frame = Basis.IDENTITY):
	_plate(center, Vector3(radius * 2., radius * 2., thickness), radius, color, frame)


# Bevel the perimeter, including the short sides. Hard light and a narrow
# edge glint are baked in the local frame so all pieces share one material.
func _plate(center, size_mm, radius, color, frame = Basis.IDENTITY):
	var half = size_mm * .5
	var inset = minf(minf(half.z * .65, radius * .75), 3.)
	var face = Vector2(half.x, half.y) - Vector2.ONE * radius
	var last
	var steps = 5 if radius >= 4. else 2
	for corner in 5:
		var offset = (
			Vector2(1. if corner in [0, 3, 4] else -1., 1. if corner % 4 < 2 else -1.) * face
		)
		var count = 1 if corner == 4 else steps + 1
		for j in count:
			var dir = Vector2.from_angle((corner + float(j) / steps) * PI * .5)
			var xy = offset + dir * radius
			var edge = xy - dir * inset
			var row = [
				Vector3(0, 0, half.z),
				Vector3(edge.x, edge.y, half.z),
				Vector3(xy.x, xy.y, half.z - inset),
				Vector3(xy.x, xy.y, -half.z + inset),
				Vector3(edge.x, edge.y, -half.z),
				Vector3(0, 0, -half.z)
			]
			for k in 6:
				row[k] = (center + frame * row[k]) * SCALE_MM
			if last and not row[2].is_equal_approx(last[2]):
				for k in 5:
					var a = last[k]
					var b = last[k + 1]
					var c = row[k + 1]
					var d = row[k]
					var normal = (c - a).cross(d - b).normalized()
					var light = normal.dot(Vector3(-.54, .72, .43))
					var value = .55 if light < .02 else (1. if light < .61 else 1.25)
					if k == 1 and light > .62:
						value = 1.65
					_stock.set_color(Color(color.r * value, color.g * value, color.b * value))
					if k != 4:
						_stock.add_vertex(a)
						_stock.add_vertex(c)
						_stock.add_vertex(b)
					if k != 0:
						_stock.add_vertex(a)
						_stock.add_vertex(d)
						_stock.add_vertex(c)
			last = row


# The right glove is mirrored at the shoulder. Keep +Z dorsal and +X up
# in hand space. The pads pass behind the set to squeeze its left edge.
func hold(arm, delta):
	var scale_unit = .80
	var frame = (
		global_basis * Basis(Vector3.UP, Vector3.FORWARD, Vector3.RIGHT).rotated(Vector3.UP, .81)
	)
	var wrist = to_global(Vector3(.104, 0, .036))
	arm.get_parent_node_3d().scale = Vector3(-1., 1., 1.) * scale_unit
	arm._target = grip.global_position
	arm._drawing_seconds = maxf(delta, .001)
	arm.curl = .7
	arm._pose(wrist)
	var rig = arm.skeleton
	var hand = Transform3D(frame.scaled(Vector3.ONE * scale_unit * arm.GLOVE_SCALE), wrist)
	rig.set_bone_global_pose(arm._hand, rig.global_transform.affine_inverse() * hand)
	for j in 6:
		var digit = arm._fingers[j]
		var bend = .35 + pressure * .003 if j % 2 == 0 else 1.04 + pressure * .012
		var finger_rest = rig.get_bone_rest(digit).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(digit, finger_rest * Quaternion(Vector3.RIGHT, -bend))
	# Oppose the thumb against the front moulding just below the speaker.
	var root = arm._thumbs[0]
	var tip = arm._thumbs[1]
	rig.set_bone_pose_position(root, rig.get_bone_rest(root).origin)
	var rest = rig.get_bone_rest(root).basis
	var first = Vector3(.02, -.22, -1.).normalized()
	var second = Vector3(-.28, .66, -.86).normalized()
	var orient = Basis(Quaternion(rest.y.normalized(), first)) * rest
	rig.set_bone_pose_rotation(root, orient.get_rotation_quaternion())
	var distal = rig.get_bone_rest(tip).basis
	var end = Quaternion(distal.y.normalized(), orient.inverse() * second)
	rig.set_bone_pose_rotation(tip, end * distal.get_rotation_quaternion())
