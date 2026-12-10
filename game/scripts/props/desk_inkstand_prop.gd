class_name DeskInkstandProp
extends Node3D
## The inkstand on the 4B desk (Lily's ruling p4b_desk_after_terminal_20261203:
## "Centre the day-book, and add one quiet 1929 desk object (inkwell and
## blotter)"), built by art/blender/scripts/build_desk_inkstand.py.
##
## Three parts go to the hand, by direct manipulation only (RUL-013):
##   Lid: the inkwell's domed lid on its back hinge. Let go short of upright, it
##     drops shut; past upright it rests open against its stop.
##   Rocker: the rocker blotter rolls on its curved foot (no slip: it travels
##     its radius times the angle) and settles level when let go.
##   Pen: the dip pen lifts out of its trough within reach of the tray and drops
##     back into the trough when let go. It is never carried (held objects live
##     in the inventory), so the hand moves it and nothing else.
## Nothing here is saved or reported; it is a desk thing to handle.
## The desk zone's reservation box stands between the eye and every part, so a
## held part is not released for the zone's sake (unobstructed_hold); reach,
## lock and ownership still end a grip.

const DATA_PATH := "res://data/orison_v2/desk_inkstand.json"
const KIND := "desk_inkstand"
## The lid opens about its hinge to its stop; upright is where it stops falling.
const LID_OPEN := deg_to_rad(110.0)
const LID_UPRIGHT := PI / 2
## How far the rocker rolls either way before its end meets the tray.
const ROCK_LIMIT := 0.25
## How far the pen may be lifted above its trough, and how far along and across.
const PEN_LIFT := 0.10
const PEN_ALONG := 0.06
## Toward the viewer it may come over the lip; toward the well and the blotter
## only a finger's width, so it never passes through either.
const PEN_FRONT := 0.04
const PEN_BACK := 0.008

var ready_ok := false
var errors: Array[String] = []
var spec: Dictionary = {}
var pivots: Dictionary = {}
var lid_angle := 0.0
var rock_angle := 0.0
var pen_offset := Vector3.ZERO
var _hand := ""
var _motion: Tween
var _materials: Dictionary = {}
var _radius := 0.11
signal manipulation_changed


func _ready() -> void:
	ready_ok = _build()
	if not ready_ok:
		for e in errors: push_error("DESK INKSTAND: " + e)
		return
	var area := preload("res://scripts/props/manipulation_area.gd")
	area.install(pivots.Lid, lid_grip)
	area.install(pivots.Rocker, rocker_grip)
	area.install(pivots.Pen, pen_grip)


func _build() -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (data is Dictionary) or int(data.get("schema_version", 0)) != 1 or not data.props.has(KIND):
		errors.append("inkstand data missing")
		return false
	spec = data.props[KIND]
	_radius = float(spec.rocker.radius_m)
	var packed := load(str(data.asset)) as PackedScene
	if packed == null:
		errors.append("inkstand asset missing")
		return false
	var model := packed.instantiate()
	var root := model.find_child(str(spec.root), true, false) as Node3D
	if root == null:
		model.free()
		errors.append("inkstand assembly missing")
		return false
	for row: Dictionary in spec.parts:
		var source := root.get_node_or_null(NodePath(str(row.name))) as MeshInstance3D
		if source == null or source.mesh == null:
			errors.append("inkstand part missing: " + str(row.name))
			continue
		var material := _finish(str(row.material), Color.from_string(str(row.get("tint", "ffffff")), Color.WHITE))
		if material == null:
			continue
		var draw := MeshInstance3D.new()
		draw.name = str(row.name)
		draw.mesh = source.mesh
		draw.material_override = material
		if bool(row.moving):
			var component := str(row.component)
			if not pivots.has(component):
				var pivot := Node3D.new()
				pivot.name = component
				add_child(pivot)
				pivot.transform = source.transform
				pivot.set_meta("rest", source.transform)
				pivots[component] = pivot
			pivots[component].add_child(draw)
		else:
			add_child(draw)
			draw.transform = source.transform
	model.free()
	for component: String in ["Lid", "Rocker", "Pen"]:
		if not pivots.has(component):
			errors.append("inkstand moving part missing: " + component)
	return errors.is_empty()


func _finish(key: String, tint: Color) -> Material:
	var id := key + "|" + tint.to_html()
	if _materials.has(id):
		return _materials[id]
	var result: Material
	if key.begins_with("glass_") and MatLib.SETS.has(key):
		# The cut-glass well is the catalogue's refracting dielectric, not a tinted
		# opaque finish: a tint would overwrite its opacity.
		result = preload("res://scripts/building/orison_v2_expressive_glass.gd").make(key)
		if result == null:
			errors.append("inkstand glass has no style: " + key)
	elif MatLib.SETS.has(key):
		var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.albedo_color = tint
		result = mat
	else:
		errors.append("unregistered inkstand finish: " + key)
	_materials[id] = result
	return result


func _take(part: String) -> bool:
	if not _hand.is_empty():
		return false
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_hand = part
	return true


func _let_go() -> void:
	_hand = ""
	manipulation_changed.emit()


# --- the lid ------------------------------------------------------------------

func lid_grip() -> Dictionary:
	if not ready_ok:
		return {}
	return {"owner": self, "part": pivots.Lid, "frame": self, "unobstructed_hold": true, "kind": "hinge",
		"axis": Vector3(-1, 0, 0), "minimum": 0.0, "maximum": LID_OPEN, "minimum_lever": 0.012,
		"read": func(): return lid_angle,
		"owns": func(): return _hand == "Lid",
		"begin": func(): return _take("Lid"),
		"write": func(angle: float):
			if _hand == "Lid": set_lid(angle),
		"end": func():
			_let_go()
			# Short of upright the lid's own weight closes it; past it, it rests on its stop.
			var to := 0.0 if lid_angle < LID_UPRIGHT else LID_OPEN
			_motion = create_tween()
			_motion.tween_method(set_lid, lid_angle, to, 0.12 + 0.18 * absf(to - lid_angle)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)}


func set_lid(angle: float) -> void:
	lid_angle = clampf(angle, 0.0, LID_OPEN)
	var lid: Node3D = pivots.Lid
	lid.transform = (lid.get_meta("rest") as Transform3D) * Transform3D(Basis(Vector3(-1, 0, 0), lid_angle), Vector3.ZERO)


# --- the rocker blotter -------------------------------------------------------

func rocker_grip() -> Dictionary:
	if not ready_ok:
		return {}
	return {"owner": self, "part": pivots.Rocker, "frame": self, "unobstructed_hold": true, "kind": "hinge",
		"axis": Vector3(0, 0, 1), "minimum": -ROCK_LIMIT, "maximum": ROCK_LIMIT, "minimum_lever": 0.02,
		"read": func(): return rock_angle,
		"owns": func(): return _hand == "Rocker",
		"begin": func(): return _take("Rocker"),
		"write": func(angle: float):
			if _hand == "Rocker": set_rock(angle),
		"end": func():
			_let_go()
			_motion = create_tween()
			_motion.tween_method(set_rock, rock_angle, 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)}


## Rolls on the foot's arc: turned about the arc's centre, carried along the
## tray by the arc length, so the foot never leaves or sinks into the tray.
func set_rock(angle: float) -> void:
	rock_angle = clampf(angle, -ROCK_LIMIT, ROCK_LIMIT)
	var rocker: Node3D = pivots.Rocker
	var centre := Vector3(0, _radius, 0)
	var roll := Transform3D(Basis.IDENTITY, Vector3(-_radius * rock_angle, 0, 0)) \
		* Transform3D(Basis.IDENTITY, centre) * Transform3D(Basis(Vector3(0, 0, 1), rock_angle), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, -centre)
	rocker.transform = (rocker.get_meta("rest") as Transform3D) * roll


# --- the pen ------------------------------------------------------------------

func pen_grip() -> Dictionary:
	if not ready_ok:
		return {}
	return {"owner": self, "part": pivots.Pen, "frame": self, "unobstructed_hold": true, "kind": "free", "pickup": false,
		"read": func(): return pen_position(),
		"owns": func(): return _hand == "Pen",
		"begin": func(): return _take("Pen"),
		"write": func(value: Vector3):
			if _hand == "Pen": set_pen(value - (pivots.Pen.get_meta("rest") as Transform3D).origin),
		"end": func():
			_let_go()
			# Let go, it drops back into its trough.
			var from := pen_offset
			_motion = create_tween()
			_motion.tween_method(func(t: float): set_pen(from.lerp(Vector3.ZERO, t)), 0.0, 1.0,
				0.15 + 0.6 * from.length()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)}


func pen_position() -> Vector3:
	return (pivots.Pen.get_meta("rest") as Transform3D).origin + pen_offset


func set_pen(offset: Vector3) -> void:
	if not offset.is_finite():
		return
	pen_offset = Vector3(clampf(offset.x, -PEN_ALONG, PEN_ALONG), clampf(offset.y, 0.0, PEN_LIFT),
		clampf(offset.z, -PEN_BACK, PEN_FRONT))
	# Out over the lip it must clear the lip.
	if pen_offset.z > 0.012:
		pen_offset.y = maxf(pen_offset.y, 0.008)
	var pen: Node3D = pivots.Pen
	pen.transform = (pen.get_meta("rest") as Transform3D).translated(pen_offset)
