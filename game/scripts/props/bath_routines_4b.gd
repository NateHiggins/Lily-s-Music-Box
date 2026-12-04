extends Node3D
## The daily routines at 4B's basin and toilet (order w08ad0bec7a55, slice B of
## design/ORISON_PROLOGUE_4B_DENSITY_SURVEY_2026-12-02.md). 4B only: every other
## flat keeps its fixed bathroom.
##
## Lily's rulings:
##   p4b_routine_gestures_20261203 "A short first-person hand gesture, like the
##     hose arm's": washing, brushing and the paper are a short gesture of the
##     hand, which follows the part it holds.
##   p4b_sleeping_pill_20261203 "Lily gets drowsy and the sleep warning starts
##     sooner, so the bed leads to a dream; the bottle holds a few pills".
##
## Direct manipulation only (RUL-013). Each routine is one slide grip: take the
## piece up (or the sheet down) to the end of its travel and the gesture plays;
## let go and the piece goes back where it lives.
##   toothbrush (in the tumbler)  lift it out: the brush comes to the mouth and scrubs.
##   tube of dental cream          lift it out: a squeeze over the brush.
##   soap (in the basin's dish)    lift it with the tap running: the hands lather it.
##   sleeping pills (cabinet)      lift the bottle with the door open: one pill is
##                                 taken, the bottle holds fewer, Lily grows drowsy.
##   toilet paper (the roll)       draw a sheet down: it tears off and is gone.
## Sitting on the toilet belongs to seat_gestures.gd. The flush is unchanged.

const DATA_PATH := "res://data/orison_v2/bath_routine_props.json"
const SAVE_KEY := "bath_routines"
const FULL_PILLS := 4
const UNIT := "4B"
const SHELF := "4B_bath_shelf"
const SINK := "F04_4B_SINK_01"
const SOAP_DISH := "4B_soap_dish"
const CABINET := "F04_4B_MIRROR_01"
const PILLS_NAME := "sleeping pills"
const TOILET := "4B_wc"
const ROLL := "4B_toilet_roll"
## The shelf's tumbler, in the shelf's own frame (DomesticObject79's 'glass_plain':
## domestic_objects_geometry.bathshelf, source x along the shelf, depth -> -Z, up -> Y).
const TUMBLER := Vector3(-0.109, 0.1058, -0.042)
const GESTURE_PX := 140.0
const LIFT := {"toothbrush": 0.11, "tooth_tube": 0.09, "soap": 0.07, "pills": 0.05, "paper": 0.16}
const GESTURE_SECONDS := 1.8
## How far in front of the eye, and below it, a held piece is shown during its gesture.
const MOUTH := Vector3(0.0, -0.10, -0.24)
const HANDS := Vector3(0.0, -0.30, -0.34)

var adapter: Variant
var errors: Array[String] = []
var ready_ok := false
var pieces: Dictionary = {}
var _rest: Dictionary = {}
var _travel: Dictionary = {}
var _hand := ""
var _gesture := ""
var _gesture_left := 0.0
var _gesture_done: Dictionary = {}
var _materials: Dictionary = {}
var _sheet: MeshInstance3D
## Counted for tests and captures; nothing reads them for play.
var counts := {"brushed": 0, "pasted": 0, "washed": 0, "pills_taken": 0, "sheets": 0, "pill_dream_armed": false, "drowsy_slips": 0}
## Lily's ruling p4b_pill_drowsy_line_20261204, exactly as she wrote it: printed
## once on the field slip each time a pill takes hold.
const DROWSY_SLIP := {"title": "", "body": "Heavy now. Better be near the bed."}
var _drowsy_slip_pending := false

signal manipulation_changed
signal routine_done(kind: String)


## The bathroom's owners are composed in no fixed order (the cabinet installs its
## native contents in its own _ready), so the pieces are bound once all of them
## stand in the tree, retried each frame for a few seconds before it gives up.
const BIND_FRAMES := 600
var _bind_frames := 0


func mount(world_adapter: Variant) -> bool:
	adapter = world_adapter
	return adapter != null


func _ready() -> void:
	set_process(true)


func _try_bind() -> bool:
	errors.clear()
	for id: String in [SHELF, SINK, CABINET, TOILET]:
		var node: Variant = adapter.resolve(id)
		if node is not Node3D or not (node as Node3D).is_inside_tree():
			return false
	if (adapter.resolve(SINK) as Node3D).get_node_or_null(SOAP_DISH) == null \
			or (adapter.resolve(TOILET) as Node3D).get_node_or_null(ROLL) == null:
		return false
	var cabinet := adapter.resolve(CABINET) as Node3D
	if cabinet.get_node_or_null("CabinetContents") == null:
		return false
	_build_shelf_pieces()
	_bind_soap()
	_bind_pills()
	_bind_paper()
	ready_ok = errors.is_empty()
	for e in errors: push_error("BATH ROUTINES 4B: " + e)
	return true


func _resolve(id: String) -> Node3D:
	var node: Variant = adapter.resolve(id) if adapter != null else null
	if node is Node3D:
		return node
	errors.append("owner missing: " + id)
	return null


# --- building -----------------------------------------------------------------

func _build_shelf_pieces() -> void:
	var shelf := _resolve(SHELF)
	if shelf == null:
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if data is not Dictionary or int(data.get("schema_version", 0)) != 1:
		errors.append("bath routine data missing")
		return
	var packed := load(str(data.asset)) as PackedScene
	if packed == null:
		errors.append("bath routine stock missing")
		return
	var model := packed.instantiate()
	# The shelf is a shared bath detail (every home's shelf is the same assembly),
	# so the pieces hang from this owner's own frame, placed where 4B's shelf is.
	var frame := Node3D.new()
	frame.name = "ShelfFrame"
	add_child(frame)
	frame.global_transform = shelf.global_transform
	for kind: String in ["toothbrush", "tooth_tube"]:
		var spec: Dictionary = data.props.get(kind, {})
		var root := model.find_child(str(spec.get("root", "")), true, false) as Node3D
		if root == null:
			errors.append("bath routine assembly missing: " + kind)
			continue
		var piece := Node3D.new()
		piece.name = "4B_" + kind
		for row: Dictionary in spec.parts:
			var source := root.get_node_or_null(NodePath(str(row.name))) as MeshInstance3D
			if source == null or source.mesh == null:
				errors.append("bath routine part missing: " + str(row.name))
				continue
			var draw := MeshInstance3D.new()
			draw.name = str(row.name)
			draw.mesh = source.mesh
			draw.material_override = _finish(str(row.material))
			draw.transform = source.transform
			piece.add_child(draw)
		frame.add_child(piece)
		piece.transform = _stand_in_tumbler(kind)
		_hold(kind, piece)
	model.free()


## Both stand in the tumbler, leaning on its rim: the brush head up and facing the
## room, as the merged brush stood; the tube cap down, crimp up, beside it.
func _stand_in_tumbler(kind: String) -> Transform3D:
	if kind == "toothbrush":
		# Model +X is the handle's length (head at +X), +Y the bristles' side.
		var lean := Vector3(0.010, 0.139, -0.007).normalized()
		var face := (Vector3(0, 0, -1) - lean * Vector3(0, 0, -1).dot(lean)).normalized()
		var basis := Basis(lean, face, lean.cross(face))
		return Transform3D(basis, TUMBLER + Vector3(0.006, 0.003, -0.004) + lean * 0.084)
	var down := Vector3(-0.012, -0.132, 0.004).normalized()
	var flat := Vector3(0, 0, -1)
	var up_face := (flat - down * flat.dot(down)).normalized()
	return Transform3D(Basis(down, up_face, down.cross(up_face)), TUMBLER + Vector3(-0.010, 0.004, 0.002) + (-down) * 0.068)


func _finish(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var result: Material = null
	if MatLib.SETS.has(key):
		var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		result = mat
	else:
		errors.append("unregistered bath routine finish: " + key)
	_materials[key] = result
	return result


## The soap is the third surface of 4B's soap dish (chrome, porcelain, then the
## bar). It is lifted on a pivot at its own centre.
func _bind_soap() -> void:
	var sink := _resolve(SINK)
	if sink == null:
		return
	var dish := sink.get_node_or_null(SOAP_DISH) as Node3D
	if dish == null or dish.get_child_count() < 3 or dish.get_child(2) is not MeshInstance3D:
		errors.append("soap bar missing from " + SOAP_DISH)
		return
	var bar := dish.get_child(2) as MeshInstance3D
	var pivot := Node3D.new()
	pivot.name = "4B_soap"
	dish.add_child(pivot)
	pivot.position = bar.get_aabb().get_center()
	dish.remove_child(bar)
	pivot.add_child(bar)
	bar.position = -pivot.position
	_hold("soap", pivot)


func _bind_pills() -> void:
	var cabinet := _resolve(CABINET)
	if cabinet == null:
		return
	for node: Node in cabinet.find_children("*", "MeshInstance3D", true, false):
		if str(node.get_meta("source_kept_name", "")) == PILLS_NAME:
			# The cabinet's kept item itself is the bottle, left where the cabinet
			# seated it: its contents stay the cabinet's own, in order.
			_hold("pills", node as MeshInstance3D)
			return
	errors.append("sleeping pills missing from " + CABINET)


func _bind_paper() -> void:
	var toilet := _resolve(TOILET)
	if toilet == null:
		return
	var roll := toilet.get_node_or_null(ROLL) as Node3D
	if roll == null:
		errors.append("toilet roll missing")
		return
	# The roll is a shared bath detail (one Blender assembly, no collision of its
	# own), so the sheet hangs from this owner's frame, placed where 4B's roll is.
	var frame := Node3D.new()
	frame.name = "RollFrame"
	add_child(frame)
	frame.global_transform = roll.global_transform
	var handle := Node3D.new()
	handle.name = "4B_paper_sheet"
	frame.add_child(handle)
	handle.position = Vector3(0.0, -0.065, -0.07)
	_sheet = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.01)
	_sheet.mesh = quad
	_sheet.material_override = _finish("paper")
	_sheet.visible = false
	handle.add_child(_sheet)
	# A grip target the hand can find on the roll's face, with the sheet hanging
	# from it. The box only sizes the grab area (manipulation_area.gd reads mesh
	# bounds); once the area holds its shape the box goes, so no undressed
	# surface stays in the world (RUL-012).
	var target := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.11, 0.03, 0.02)
	target.mesh = box
	target.visible = false
	handle.add_child(target)
	_hold("paper", handle)
	handle.remove_child(target)
	target.free()


func _hold(kind: String, piece: Node3D) -> void:
	pieces[kind] = piece
	_rest[kind] = piece.transform
	_travel[kind] = 0.0
	piece.set_meta("bath_routine", kind)
	preload("res://scripts/props/manipulation_area.gd").install(piece, func(): return grip(kind))


# --- grips ----------------------------------------------------------------------

func grip(kind: String) -> Dictionary:
	if not ready_ok or not pieces.has(kind):
		return {}
	var paper := kind == "paper"
	return {"owner": self, "part": pieces[kind], "frame": pieces[kind].get_parent(), "kind": "slide",
		"axis": Vector3.DOWN if paper else Vector3.UP, "minimum": 0.0, "maximum": float(LIFT[kind]),
		# A fixed hand stroke, so a lift reads the same when she looks down into
		# the tumbler (where the projected vertical all but vanishes).
		"gesture_screen_axis": Vector2.DOWN if paper else Vector2.UP, "gesture_travel_px": GESTURE_PX,
		# A piece in her hand rising out of the tumbler passes under the cabinet;
		# keep the hand as pickups do (reach and ownership still release it).
		"unobstructed_hold": true,
		"read": func(): return _travel[kind],
		"owns": func(): return _hand == kind,
		"begin": func():
			if not _hand.is_empty() or not _gesture.is_empty() or RealityState.save_write_blocked:
				return false
			if kind == "pills" and not _cabinet_open():
				return false
			_hand = kind
			_gesture_done.erase(kind)
			return true,
		"write": func(value: float):
			if _hand != kind or _gesture == kind:
				return
			_set_travel(kind, clampf(value, 0.0, float(LIFT[kind])))
			if _travel[kind] >= float(LIFT[kind]) - 0.002 and not _gesture_done.has(kind):
				_start(kind),
		"end": func():
			_hand = ""
			if _gesture != kind:
				_put_back(kind)
			manipulation_changed.emit()}


func manipulation_target(hit: Dictionary) -> Dictionary:
	var collider: Variant = hit.get("collider")
	for kind: String in pieces:
		if collider is Node and (pieces[kind] as Node).is_ancestor_of(collider):
			return grip(kind)
	return {}


func _set_travel(kind: String, value: float) -> void:
	_travel[kind] = value
	var piece: Node3D = pieces[kind]
	var rest: Transform3D = _rest[kind]
	if kind == "paper":
		_sheet.visible = value > 0.004
		(_sheet.mesh as QuadMesh).size = Vector2(0.11, maxf(0.01, value))
		_sheet.position = Vector3(0, -value * 0.5, 0)
		return
	piece.transform = Transform3D(rest.basis, rest.origin + Vector3.UP * value)


func _put_back(kind: String) -> void:
	_travel[kind] = 0.0
	if kind == "paper":
		_sheet.visible = false
		return
	pieces[kind].transform = _rest[kind]


## A routine's gesture: whether it plays at all is decided here; while it plays
## the piece is shown at the mouth or the hands and the held hand follows it.
func _start(kind: String) -> void:
	_gesture_done[kind] = true
	match kind:
		"soap":
			if not _water_running():
				return
		"pills":
			if pills_left() <= 0:
				return
			_take_pill()
		"paper":
			counts.sheets += 1
			_sheet.visible = false
			_put_back("paper")
			routine_done.emit("paper")
			return
	_gesture = kind
	_gesture_left = GESTURE_SECONDS


func _process(delta: float) -> void:
	if _drowsy_slip_pending:
		_print_drowsy_slip()
	if not ready_ok:
		_bind_frames += 1
		if adapter != null and _try_bind():
			if not ready_ok:
				set_process(false)
			return
		if _bind_frames > BIND_FRAMES:
			push_error("BATH ROUTINES 4B: the bathroom's owners never all stood in the tree")
			set_process(false)
		return
	if _gesture.is_empty():
		return
	var kind := _gesture
	_gesture_left -= delta
	var piece: Node3D = pieces[kind]
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var at := MOUTH if kind in ["toothbrush", "pills"] else HANDS
		var t := GESTURE_SECONDS - _gesture_left
		# The scrub, lather or squeeze: a short side-to-side beat in the view.
		var beat := sin(t * TAU * (3.0 if kind in ["toothbrush", "soap"] else 1.2))
		var offset := at + Vector3(beat * (0.020 if kind == "toothbrush" else 0.012), 0.0, 0.0)
		var target := camera.global_transform * offset
		var pose := piece.global_transform
		pose.origin = pose.origin.lerp(target, clampf(delta * 9.0, 0.0, 1.0))
		piece.global_transform = pose
	if _gesture_left > 0.0:
		return
	_gesture = ""
	match kind:
		"toothbrush": counts.brushed += 1
		"tooth_tube": counts.pasted += 1
		"soap": counts.washed += 1
	if _hand != kind:
		_put_back(kind)
	else:
		_set_travel(kind, float(LIFT[kind]))
	routine_done.emit(kind)


func _water_running() -> bool:
	var sink := adapter.resolve(SINK) as Node if adapter != null else null
	return sink != null and sink.has_method("get_flow_state") and float((sink.call("get_flow_state") as Dictionary).get("flow", 0.0)) > 0.05


func _cabinet_open() -> bool:
	var cabinet := adapter.resolve(CABINET) as Node if adapter != null else null
	return cabinet != null and bool(cabinet.get("_open"))


# --- the pills and their effect -----------------------------------------------

## A saved document is validated after its JSON round trip, where the count comes back a float.
static func valid(value: Variant) -> bool:
	if value is not Dictionary or value.size() > 2 or value.get("drowsy", false) is not bool:
		return false
	var pills: Variant = value.get("pills")
	return (pills is int or (pills is float and is_finite(pills) and pills == floorf(pills))) \
		and pills >= 0 and pills <= FULL_PILLS


static func state() -> Dictionary:
	var saved: Variant = RealityState.data.get(SAVE_KEY)
	return saved if valid(saved) else {"pills": FULL_PILLS, "drowsy": false}


func pills_left() -> int:
	return int(state().pills)


func _take_pill() -> void:
	var next := state().duplicate()
	next.pills = maxi(0, int(next.pills) - 1)
	next.drowsy = true
	RealityState.data[SAVE_KEY] = next
	RealityState.commit()
	counts.pills_taken += 1
	_drowsy_slip_pending = true
	_print_drowsy_slip()
	# Lily's ruling p4b_pill_in_prologue_20261204: the pill makes a dream possible from
	# the prologue onward. The campaign shell's DreamDirector arms the next print's
	# non-consuming preview; outside a campaign shell (or with a dream already armed)
	# the pill only makes her drowsy.
	var shell := get_tree().get_first_node_in_group("campaign_shell")
	if shell != null and shell.get("dream_director") != null:
		counts.pill_dream_armed = bool(shell.dream_director.arm_pill_dream())


## The slip waits for a free printer (a call, a page still printing) and is
## dropped if she is no longer drowsy by then; it never prints twice for a pill.
func _print_drowsy_slip() -> void:
	if not drowsy():
		_drowsy_slip_pending = false
		return
	var player := get_tree().get_first_node_in_group("player_controller") as PlayerController
	if player == null or player.call_locked or not is_instance_valid(player.carried_device) \
			or not player.carried_device.has_method("print_telegram_card"):
		return
	var device: Variant = player.carried_device.get("device")
	var teletype: Variant = device.get("teletype") if device is Node else null
	if teletype is Node and teletype.has_method("accepts_low_priority_copy") \
			and not bool(teletype.call("accepts_low_priority_copy")):
		return
	if bool(player.carried_device.call("print_telegram_card", DROWSY_SLIP.duplicate())):
		_drowsy_slip_pending = false
		counts.drowsy_slips += 1


## Read by sleep_pressure_director: a pill taken makes the next sleep warning
## come on sooner. Cleared there when the dream is entered.
static func drowsy() -> bool:
	return bool(state().drowsy)


static func clear_drowsy() -> void:
	var saved: Variant = RealityState.data.get(SAVE_KEY)
	if valid(saved) and bool(saved.drowsy):
		saved.drowsy = false


func routine_snapshot() -> Dictionary:
	return {"travel": _travel.duplicate(), "gesture": _gesture, "counts": counts.duplicate(), "state": state()}
