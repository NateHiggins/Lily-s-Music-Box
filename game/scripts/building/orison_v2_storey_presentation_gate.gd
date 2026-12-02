extends Node
## Cast bodies nobody on the player's storey can see (30 fps order "F03
## walking margin", 2026-12-01).
##
## A cast body (staff, performer, resident) keeps a stand pose, eyes, a face,
## attention, a skirt and hair moving every frame wherever it is. While the
## player stands on a storey of the building, a body is held
## (CastModel.set_storey_held) when it cannot be seen:
##   - inside the building's footprint, when the storey shadow band shows it
##     wholly beyond the player's storey (through the slabs, and more than a
##     storey away from an open stair or core), checked five times a second;
##   - outside the footprint (the Harukiya bar, the street), only when its box
##     lies wholly outside the camera's view, checked every frame before any
##     body draws, so one turning into view is released before its pose is
##     written that frame.
## Held, a body's pose clock still runs and its face takes the held time back
## in one step on release, so nothing pops, restarts or desyncs on return.
## Schedules, presence, routes, clips and conversations are not touched: they
## belong to their owners and keep going. A body that is speaking or in a
## conversation is never held. Off the building's storeys (the street, the
## roof) nothing is held.

const CHECK_INTERVAL_S := 0.2
const GROUP := &"cast_presentation"
## A body's box: the feet to above a tall head, half a metre about its origin,
## grown by VIEW_MARGIN_M for the view test.
const BODY_HALF_W := 0.5
const BODY_TALL := 2.0
const VIEW_MARGIN_M := 1.0

var band: Node = null
var enabled := true
var _due := 0.0
## Bodies outside the footprint, checked against the view every frame.
var _outside: Array = []
var held_count := 0


func setup(storey_band: Node) -> bool:
	band = storey_band
	# Before every cast body (they process at -100).
	process_priority = -200
	return band != null and band.has_method("excludes")


func _process(delta: float) -> void:
	_due -= delta
	if _due <= 0.0:
		_due = CHECK_INTERVAL_S
		apply_now()
		return
	var camera := get_viewport().get_camera_3d()
	for body in _outside:
		if is_instance_valid(body) and body.is_inside_tree():
			body.call("set_storey_held", _outside_unseen(body as Node3D, camera))


## Holds or releases every cast body for the band and view as they stand.
func apply_now() -> int:
	held_count = 0
	_outside = []
	var camera := get_viewport().get_camera_3d()
	var live: bool = enabled and is_instance_valid(band) and bool(band.on_storey())
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var body := node as Node3D
		if body == null or not body.is_inside_tree() or not body.has_method("set_storey_held"):
			continue
		var held := false
		if live:
			var box := body_box(body)
			if bool(band.in_footprint(box)):
				held = bool(band.excludes(box))
			else:
				_outside.append(body)
				held = _outside_unseen(body, camera)
		body.call("set_storey_held", held)
		if bool(body.get("storey_held")):
			held_count += 1
	return held_count


func _outside_unseen(body: Node3D, camera: Camera3D) -> bool:
	if not enabled or not is_instance_valid(band) or not bool(band.on_storey()) or camera == null:
		return false
	var box := body_box(body).grow(VIEW_MARGIN_M)
	if box.grow(1.0).has_point(camera.global_position):
		return false
	for i in 8:
		if camera.is_position_in_frustum(box.get_endpoint(i)):
			return false
	# A box can straddle the view with every corner outside it.
	return not camera.is_position_in_frustum(box.get_center())


static func body_box(body: Node3D) -> AABB:
	var at := body.global_position
	return AABB(at - Vector3(BODY_HALF_W, 0.0, BODY_HALF_W), Vector3(BODY_HALF_W * 2.0, BODY_TALL, BODY_HALF_W * 2.0))


## Releases every body at once, or re-applies (reviews and tests).
func set_enabled(value: bool) -> void:
	enabled = value
	_due = 0.0
	apply_now()
