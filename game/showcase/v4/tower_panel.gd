extends Node3D
## W O R N are the four pitches. The same letters turn up in the call
## windows so matching the sign never depends on colour or hearing.
const FACE = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const LETTERS = ["W", "O", "R", "N", "AIR", "PLAY"]
const GOLD = Color("ffd888")
const SEA = Color("81f8dc")
const CORAL = Color("ff835f")
const DARK = Color("0c202b")
const XS = [-.885, -.295, .295, .885, 1.58, -1.58]
const FRONT = -9.96
var keys = []
var labels = []
var slugs = []
var marks = []
var meters = []
var lights = []
var caption
var paints = {}


func enamel(tint, glow = false):
	var id = [tint, glow]
	if not paints.has(id):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = .36 if tint == GOLD else .83
		# A direct reflection of the station lamps can erase the four letters.
		mat.metallic_specular = .25 if tint == GOLD else .025
		mat.metallic = .47 if tint == GOLD else .08
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = .77 if glow else .19
		paints[id] = mat
	return paints[id]


func part(parent, pos, size, tint, round_face = false):
	var node = MeshInstance3D.new()
	var mesh
	if round_face:
		mesh = CylinderMesh.new()
		mesh.top_radius = .5
		mesh.bottom_radius = .5
		mesh.height = 1.
		mesh.radial_segments = 32
		node.rotation.x = PI * .5
		size = Vector3(size.x, size.z, size.y)
	else:
		mesh = BoxMesh.new()
	parent.add_child(node)
	node.position = pos
	node.mesh = mesh
	node.scale = size
	node.material_override = enamel(tint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 17.
	return node


func sign_at(parent, text, pos, size):
	var line = Label3D.new()
	parent.add_child(line)
	line.position = pos
	line.modulate = GOLD
	line.font = FACE
	line.font_size = 76
	line.pixel_size = size / 76.
	line.outline_size = 5
	line.visibility_range_end = 16.
	line.text = text
	return line


func meter(side):
	var at = Vector3(side * 1.58, 1.73, -10.116)
	part(self, at, Vector3(.63, .47, .065), GOLD, true)
	part(self, at + Vector3.BACK * .038, Vector3(.56, .4, .024), Color("ffe1a7"), true)
	var axis = Node3D.new()
	add_child(axis)
	axis.position = at + Vector3(0, -.112, .061)
	meters.append(axis)
	part(axis, Vector3(0, .128, 0), Vector3(.016, .269, .012), Color("c12d21"))
	part(axis, Vector3.ZERO, Vector3(.066, .066, .023), DARK, true)
	for i in range(-3, 4):
		var tick = part(
			self,
			at + Vector3(.228 * sin(i * .33), .15 * cos(i * .33), .056),
			Vector3(.016, .046, .009),
			DARK
		)
		tick.rotation.z = -.33 * i


func build():
	part(self, Vector3(0, 1.57, -10.28), Vector3(4.17, 1.14, .28), Color("0a3538"))
	for y in [1.034, 2.091]:
		part(self, Vector3(0, y, -10.128), Vector3(4.19, .035, .035), GOLD)
	for side in [-1., 1.]:
		part(self, Vector3(side * 2.036, 1.56, -10.12), Vector3(.047, 1.108, .065), GOLD)
		meter(side)
	caption = sign_at(self, "COPY THE LETTERS", Vector3(0, 1.962, -10.095), .121)
	for i in 6:
		var x = XS[i]
		var wide = i >= 4
		var w = .64 if wide else .488
		part(self, Vector3(x, 1.272, -10.099), Vector3(w, .373, .081), GOLD, not wide)
		var knob = Node3D.new()
		add_child(knob)
		keys.append(knob)
		knob.position = Vector3(x, 1.272, FRONT)
		var button = part(knob, Vector3(0, 0, -.062), Vector3(w - .054, .329, .126), DARK, not wide)
		lights.append(button)
		labels.append(sign_at(knob, LETTERS[i], Vector3(0, 0, .014), .126 if wide else .211))
		if wide:
			continue
		var p = Vector3(x, 1.699, -10.112)
		part(self, p, Vector3(.503, .354, .067), GOLD)
		part(self, p + Vector3.BACK * .041, Vector3(.462, .317, .023), DARK)
		slugs.append(sign_at(self, "•", p + Vector3.BACK * .067, .21))
		marks.append(part(self, p + Vector3(0, -.135, .065), Vector3(.375, .014, .019), GOLD))


func aim(eye):
	var p = to_local(eye.global_position)
	var ray = global_basis.inverse() * (-eye.global_basis.z)
	if ray.z > -.15 or p.z < FRONT:
		return -1
	var hit = p + ray * ((FRONT - p.z) / ray.z)
	if absf(hit.x) > 2.1 or hit.y < .96 or hit.y > 2.24:
		return -1
	if hit.y > 1.5:
		return 5
	var key = 0
	for i in 6:
		if absf(XS[i] - hit.x) < absf(XS[key] - hit.x):
			key = i
	return key


func display(notes, done, focus, down, age, cursor, text, phase):
	caption.text = text
	for i in keys.size():
		var push = smoothstep(.061, .19, age) * (1. - smoothstep(.26, .4, age)) if i == down else 0.
		keys[i].position.z = FRONT - .062 * push
		var lit = focus == i or (cursor >= 0 and notes.size() == 4 and notes[cursor] == i)
		var color = DARK if i < 4 else Color("952f26") if i == 4 else Color("276357")
		lights[i].material_override = enamel(GOLD if lit else color, lit)
		labels[i].modulate = DARK if lit else SEA if i == 4 and done == 4 else GOLD
	for i in 4:
		slugs[i].text = LETTERS[notes[i]] if notes.size() == 4 else "•"
		slugs[i].modulate = CORAL if cursor == i else SEA if i < done else GOLD
		marks[i].material_override = enamel(SEA if i < done else DARK, i < done)
	for i in meters.size():
		var level = absf(sin(phase * 7.1 + i * 1.3))
		meters[i].rotation.z = .83 - level * (1.58 if cursor >= 0 or age < .31 else .17)
