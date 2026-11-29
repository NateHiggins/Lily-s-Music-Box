extends Node3D
## The one piece of tube neon on the Harukiya's frontage: the wave-and-sun
## emblem on a double-faced blade standing out from the fascia at the
## board's west end, so it reads down the street from either side, with
## BAR in gold beneath. Each face is built in its own reading frame, so
## neither is mirrored.
##
## It is a separate fitting from F01_BAR_SIGNAGE (whose fitted board,
## lamps and lantern stay exactly as they are) but answers to the same
## hours: it reads the board's state and its rays run on the flasher only
## while the bar is open. Local frame is the board's: +Z toward the street.
const Emblem := preload("res://scripts/props/harukiya_neon_emblem.gd")
const ENERGY := 1.5

var board: Node
var _mats: Array = []
var _rays: Array = []
var _time := 0.0
var _open := true

func build(sign_board: Node) -> void:
	board = sign_board
	var radius := 0.46
	var half_t := 0.07
	var x := -1.34
	var horizon := -0.16
	var out := 0.12 + radius * 1.06
	var band_h := 0.15
	var tin := Emblem.finish(Emblem.CABINET, 0.45, 0.5)
	var rim := Emblem.finish(Emblem.RIM, 0.75, 0.42)
	# Blade body between the faces, and two arms back to the fascia.
	_box(Vector3(half_t * 2.0 - 0.02, band_h, radius * 2.5), Vector3(x, horizon - band_h * 0.5, out), tin, self)
	for y: float in [horizon - band_h + 0.03, horizon + radius * 0.75]:
		_box(Vector3(0.04, 0.05, out - radius * 1.06), Vector3(x, y, (out - radius * 1.06) * 0.5), rim, self)
	for side: float in [-1.0, 1.0]:
		var face := Node3D.new()
		face.name = "EmblemFace%s" % ("West" if side < 0.0 else "East")
		face.position = Vector3(x + side * half_t, horizon, out)
		face.rotation.y = PI * 0.5 * side
		add_child(face)
		var built: Dictionary = Emblem.build_face(face, radius, 0.012, 0.04, ENERGY)
		_mats.append_array(built.materials)
		_rays.append_array(built.rays)
		_box(Vector3(radius * 2.5, band_h, 0.012), Vector3(0, -band_h * 0.5, -0.006), tin, face)
		var cell := band_h * 0.6 / 5.0
		_mats.append(Emblem.lettering(face, "BAR", cell, 0.008, 0.035,
				-band_h * 0.5 - 2.5 * cell, Emblem.GOLD, ENERGY))

func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D) -> void:
	var draw := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	draw.mesh = mesh
	draw.position = at
	draw.material_override = material
	parent.add_child(draw)

func _process(delta: float) -> void:
	_time += delta
	var open: bool = board == null or not is_instance_valid(board) or int(board.get("_bar_state")) == 0
	if open != _open:
		_open = open
		for material: StandardMaterial3D in _mats:
			material.emission_energy_multiplier = ENERGY if open else 0.02
	Emblem.chase(_rays, _time, open, ENERGY)
