extends Node3D
## Working stage equipment for the Harukiya, as a 1929 club would have it:
## tin footlights on the stage lip, a broadcast-style amplifier cart with
## its valves showing, a horn gramophone for the intervals, a music stand,
## a condenser microphone over the piano, two arc spots clamped to the
## gallery rail and cloth-covered cable taped across the boards.
##
## Placement is the destination layout's `stage_dressing.gear` (source
## metres, z up).
## Nothing here owns a circuit: lamps follow the stage sign's lit state,
## which the venue's hours already drive. No collision, no interaction.
const Emblem := preload("res://scripts/props/harukiya_neon_emblem.gd")

const TIN := Color(0.11, 0.105, 0.10)
const IRON := Color(0.16, 0.155, 0.15)
const BRASS := Color(0.58, 0.44, 0.20)
const NICKEL := Color(0.66, 0.65, 0.62)
const WALNUT := Color(0.20, 0.12, 0.07)
const PANEL := Color(0.035, 0.034, 0.033)
const RUBBER := Color(0.06, 0.055, 0.05)
const CLOTH := Color(0.30, 0.22, 0.14)
const PAPER := Color(0.86, 0.82, 0.70)
const GLASS := Color(0.92, 0.86, 0.72)
const LAMP := Color(1.0, 0.72, 0.42)
const VALVE := Color(1.0, 0.48, 0.20)
const SPOT_WARM := Color(1.0, 0.86, 0.66)

var sign: Node
var _glow_mats: Array[StandardMaterial3D] = []
var _glow_energy: Array[float] = []
var _spots: Array[SpotLight3D] = []
var _lit := true

const DATA := "res://data/orison_v2/harukiya_destination_layout.json"

func build(stage_sign: Node) -> bool:
	sign = stage_sign
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if decoded is not Dictionary: return false
	for row: Dictionary in decoded.stage_dressing.gear:
		match str(row.get("kind", "")):
			"footlights": _footlights(row)
			"amplifier_cart": _amplifier(row)
			"gramophone": _gramophone(row)
			"music_stand": _music_stand(row)
			"condenser_mic": _condenser_mic(row)
			"arc_spot": _arc_spot(row)
			"cable": _cable(row)
			_: return false
	return true

# ------------------------------------------------------------ placement

static func _g(p: Array) -> Vector3:
	return GameBoot.b2g([p[0], p[1], p[2]])

## A frame at a source point; local +Z faces `face` (a source point) if given.
func _frame(row: Dictionary, name_hint: String) -> Node3D:
	var node := Node3D.new()
	node.name = name_hint
	node.position = _g(row.at)
	if row.has("face"):
		var target := _g(row.face)
		var flat := Vector3(target.x - node.position.x, 0, target.z - node.position.z)
		if flat.length() > 0.001:
			node.rotation.y = atan2(flat.x, flat.z)
	add_child(node)
	return node

func _mat(colour: Color, metallic := 0.0, roughness := 0.6) -> StandardMaterial3D:
	return Emblem.finish(colour, metallic, roughness)

func _glow(colour: Color, energy: float) -> StandardMaterial3D:
	var m := Emblem.tube_material(colour, energy)
	_glow_mats.append(m); _glow_energy.append(energy)
	return m

func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var mesh := BoxMesh.new(); mesh.size = size
	draw.mesh = mesh; draw.position = at; draw.material_override = material
	parent.add_child(draw)
	return draw

func _cyl(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material, sides := 12) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top; mesh.bottom_radius = bottom; mesh.height = height; mesh.radial_segments = sides
	draw.mesh = mesh; draw.position = at; draw.material_override = material
	parent.add_child(draw)
	return draw

## A round member between two local points.
func _strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var draw := _cyl(parent, radius, radius, a.distance_to(b), (a + b) * 0.5, material, 8)
	var dir := (b - a).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		draw.look_at_from_position(draw.position, draw.position + dir, Vector3.UP)
		draw.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	return draw

func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius; mesh.height = radius * 2.0; mesh.radial_segments = 10; mesh.rings = 6
	draw.mesh = mesh; draw.position = at; draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(draw)
	return draw

func _tripod(parent: Node3D, spread: float, height: float, material: Material) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_strut(parent, Vector3(cos(a) * spread, 0.01, sin(a) * spread), Vector3(0, height, 0), 0.008, material)

# ------------------------------------------------------------ the gear

## A tin trough on the stage lip, hooded toward the house, lamps angled up
## at the performers. Runs between `from` and `to` along the nosing.
func _footlights(row: Dictionary) -> void:
	var a := _g(row.from); var b := _g(row.to)
	var node := Node3D.new(); node.name = "Footlights"
	node.position = (a + b) * 0.5
	node.rotation.y = atan2(-(b - a).z, (b - a).x)
	add_child(node)
	var length := a.distance_to(b)
	var tin := _mat(TIN, 0.55, 0.45)
	# Local +Z is the house side; the trough sits just proud of the nosing.
	_box(node, Vector3(length, 0.05, 0.12), Vector3(0, 0.0, 0.06), tin)
	var hood := _box(node, Vector3(length, 0.09, 0.012), Vector3(0, 0.055, 0.115), tin)
	hood.rotation.x = -0.35
	var lamp := _glow(LAMP, 2.2)
	var count := int(length / 0.28)
	for i in count:
		var x := -length * 0.5 + (i + 0.5) * length / count
		_cyl(node, 0.022, 0.03, 0.03, Vector3(x, 0.035, 0.06), tin, 8)
		_sphere(node, 0.024, Vector3(x, 0.065, 0.055), lamp)

## A two-shelf amplifier cart on casters: black panel, brass knobs, a meter
## and a row of valves behind a wire guard on top.
func _amplifier(row: Dictionary) -> void:
	var node := _frame(row, "AmplifierCart")
	var iron := _mat(IRON, 0.7, 0.45)
	var walnut := _mat(WALNUT, 0.0, 0.55)
	var panel := _mat(PANEL, 0.2, 0.4)
	var brass := _mat(BRASS, 0.85, 0.35)
	for sx: float in [-0.24, 0.24]:
		for sz: float in [-0.17, 0.17]:
			_box(node, Vector3(0.025, 0.86, 0.025), Vector3(sx, 0.49, sz), iron)
			_sphere(node, 0.028, Vector3(sx, 0.03, sz), _mat(RUBBER, 0.0, 0.8))
	for y: float in [0.12, 0.92]:
		_box(node, Vector3(0.52, 0.025, 0.38), Vector3(0, y, 0), walnut)
	_box(node, Vector3(0.50, 0.62, 0.30), Vector3(0, 0.45, -0.01), panel)
	var face_z := 0.145
	_cyl(node, 0.055, 0.055, 0.012, Vector3(-0.12, 0.62, face_z), brass, 16).rotation.x = PI / 2
	_cyl(node, 0.045, 0.045, 0.014, Vector3(-0.12, 0.62, face_z + 0.004), _glow(GLASS, 0.35), 16).rotation.x = PI / 2
	for i in 3:
		_cyl(node, 0.024, 0.028, 0.03, Vector3(0.02 + i * 0.09, 0.40, face_z + 0.01), _mat(PANEL, 0.0, 0.35), 10).rotation.x = PI / 2
		_cyl(node, 0.008, 0.008, 0.012, Vector3(0.02 + i * 0.09, 0.40, face_z + 0.028), brass, 6).rotation.x = PI / 2
	_box(node, Vector3(0.36, 0.04, 0.012), Vector3(0.05, 0.25, face_z), brass)
	var valve := _glow(VALVE, 1.3)
	for i in 4:
		var x := -0.18 + i * 0.12
		_cyl(node, 0.022, 0.022, 0.03, Vector3(x, 0.95, 0.02), panel, 8)
		var bulb := _sphere(node, 0.03, Vector3(x, 1.0, 0.02), valve)
		bulb.scale = Vector3(1, 1.6, 1)
	for i in 6:
		_strut(node, Vector3(-0.25, 0.935 + i * 0.022, 0.12), Vector3(0.25, 0.935 + i * 0.022, 0.12), 0.002, iron)

## A table gramophone on a small walnut stand, flower horn in brass.
func _gramophone(row: Dictionary) -> void:
	var node := _frame(row, "Gramophone")
	var walnut := _mat(WALNUT, 0.0, 0.5)
	var brass := _mat(BRASS, 0.85, 0.32)
	_cyl(node, 0.21, 0.21, 0.03, Vector3(0, 0.70, 0), walnut, 20)
	for i in 3:
		var a := TAU * i / 3.0
		_strut(node, Vector3(cos(a) * 0.16, 0.0, sin(a) * 0.16), Vector3(cos(a) * 0.10, 0.69, sin(a) * 0.10), 0.014, walnut)
	_box(node, Vector3(0.32, 0.13, 0.32), Vector3(0, 0.78, 0), walnut)
	_cyl(node, 0.13, 0.13, 0.008, Vector3(0, 0.85, 0), _mat(PANEL, 0.0, 0.3), 24)
	_strut(node, Vector3(0.12, 0.86, -0.12), Vector3(0.0, 0.875, 0.04), 0.007, _mat(NICKEL, 0.9, 0.3))
	# The horn: a neck from the back of the box, then a flared bell over the table.
	_strut(node, Vector3(0.12, 0.86, -0.12), Vector3(0.10, 1.05, -0.16), 0.016, brass)
	# A flared bell, mouth toward the room, leaning forward off its neck.
	var bell := _cyl(node, 0.17, 0.025, 0.38, Vector3(0, 0, 0), brass, 18)
	bell.position = Vector3(0.08, 1.16, 0.0)
	bell.rotation = Vector3(deg_to_rad(58), 0, 0)
	var throat := _cyl(node, 0.15, 0.15, 0.004, Vector3(0, 0, 0), _mat(PANEL, 0.0, 0.6), 18)
	throat.position = bell.position + bell.basis.y * 0.188
	throat.rotation = bell.rotation
	_box(node, Vector3(0.012, 0.13, 0.012), Vector3(0.17, 0.78, 0.0), _mat(NICKEL, 0.9, 0.3))

## A nickel music stand with a chart on its desk, facing its player.
func _music_stand(row: Dictionary) -> void:
	var node := _frame(row, "MusicStand")
	var nickel := _mat(NICKEL, 0.9, 0.3)
	_tripod(node, 0.22, 0.30, nickel)
	_cyl(node, 0.009, 0.009, 0.84, Vector3(0, 0.72, 0), nickel, 8)
	var desk := Node3D.new(); desk.position = Vector3(0, 1.14, 0); desk.rotation.x = -0.45
	node.add_child(desk)
	_box(desk, Vector3(0.50, 0.32, 0.012), Vector3(0, 0, 0), nickel)
	_box(desk, Vector3(0.50, 0.03, 0.05), Vector3(0, -0.16, 0.02), nickel)
	_box(desk, Vector3(0.44, 0.30, 0.004), Vector3(0, 0.01, 0.009), _mat(PAPER, 0.0, 0.9))

## A ring-suspended condenser microphone on a boom over the piano.
func _condenser_mic(row: Dictionary) -> void:
	var node := _frame(row, "CondenserMic")
	var iron := _mat(IRON, 0.7, 0.45)
	var nickel := _mat(NICKEL, 0.9, 0.28)
	_tripod(node, 0.26, 0.28, iron)
	_cyl(node, 0.012, 0.012, 1.15, Vector3(0, 0.85, 0), iron, 8)
	var tip := Vector3(0, 1.48, 0.58)
	_strut(node, Vector3(0, 1.40, -0.18), tip, 0.009, iron)
	_cyl(node, 0.03, 0.03, 0.06, Vector3(0, 1.40, -0.22), iron, 10)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new(); torus.inner_radius = 0.058; torus.outer_radius = 0.066; torus.rings = 18
	ring.mesh = torus; ring.position = tip + Vector3(0, -0.05, 0); ring.rotation.x = PI / 2
	ring.material_override = nickel; node.add_child(ring)
	_cyl(node, 0.036, 0.036, 0.14, tip + Vector3(0, -0.05, 0), nickel, 14)
	_cyl(node, 0.037, 0.037, 0.012, tip + Vector3(0, 0.02, 0), _mat(PANEL, 0.0, 0.5), 14)

## A carbon-arc style spot clamped to the gallery's top rail, aimed at the
## stage. A real spot light, shadowless, on with the house.
func _arc_spot(row: Dictionary) -> void:
	var node := _frame(row, "ArcSpot")
	var iron := _mat(IRON, 0.65, 0.5)
	var target := _g(row.target)
	_box(node, Vector3(0.08, 0.06, 0.10), Vector3(0, 0, 0), iron)
	var head := Node3D.new(); head.name = "Head"; node.add_child(head)
	head.position = Vector3(0, -0.12, 0)
	_strut(node, Vector3(0, 0, 0), Vector3(0, -0.12, 0), 0.012, iron)
	var body := _cyl(head, 0.09, 0.075, 0.42, Vector3(0, 0, 0.02), iron, 14)
	body.rotation.x = PI / 2
	for i in 3:
		var fin := _cyl(head, 0.10, 0.10, 0.012, Vector3(0, 0, 0.12 - i * 0.07), iron, 14)
		fin.rotation.x = PI / 2
	var lens := _cyl(head, 0.072, 0.072, 0.01, Vector3(0, 0, -0.195), _glow(SPOT_WARM, 1.8), 16)
	lens.rotation.x = PI / 2
	var light := SpotLight3D.new()
	light.position = Vector3(0, 0, -0.22)
	light.light_color = SPOT_WARM
	light.light_energy = float(row.get("energy", 2.2))
	light.spot_range = float(row.get("range", 5.5))
	light.spot_angle = float(row.get("angle", 16.0))
	light.spot_attenuation = 0.8
	light.shadow_enabled = false
	head.add_child(light)
	_spots.append(light)
	node.set_meta("aim_target", target)

## Cloth-covered cable lying on the boards, source points at floor level.
func _cable(row: Dictionary) -> void:
	var node := Node3D.new(); node.name = "Cable"
	node.position = Vector3(0, float(row.floor_z) + 0.009, 0)
	node.rotation.x = -PI / 2
	add_child(node)
	var draw := MeshInstance3D.new()
	draw.mesh = Emblem.tube_mesh([Emblem._smooth(Array(row.points))], 1.0, 0.008, 0.0, 6)
	draw.material_override = _mat(CLOTH, 0.0, 0.85)
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(draw)

func _ready() -> void:
	# Aim the spots once their frames are in the tree.
	for child: Node in get_children():
		if child.has_meta("aim_target"):
			var head := child.get_node("Head") as Node3D
			head.look_at(to_global(child.get_meta("aim_target")), Vector3.UP)

func _process(_delta: float) -> void:
	var lit: bool = sign == null or not is_instance_valid(sign) or bool(sign.get("_lit"))
	if lit == _lit: return
	_lit = lit
	for i in _glow_mats.size():
		_glow_mats[i].emission_energy_multiplier = _glow_energy[i] if lit else 0.02
	for light: SpotLight3D in _spots: light.visible = lit
