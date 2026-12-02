extends Node
## Shadow casters on other storeys (30 fps order w836d04dd9eb9, 2026-11-29).
##
## Measured at the third-floor crossing (2560x1440): the 15 positional shadow
## lights there re-render every frame, and each pass draws every caster in its
## range, through the slabs, on every storey. Shadow passes take no occlusion
## culling. About 10,700 of the frame's 13,200 draw calls were shadow draws.
##
## A light on the player's storey and a receiver the player can see on that
## storey lie between the same two slabs, so the ray between them never leaves
## the storey; nothing wholly above its ceiling's underside or wholly below its
## walking surface can shadow it (that space is slab or beyond). While the player
## stands on a storey of the building, a static instance inside the building's
## footprint whose bounds lie wholly beyond those two planes stops casting shadows. It still draws, lights and
## collides as before. Slabs and walls always cast (they are the storey's own
## bounds). Anything outside the footprint (street, facade, fire escapes) keeps
## its shadow, because a street seen through a window is lit from outside.
## Within STAIR_REACH_M of an open stair or service core (spaces without a
## ceiling) the next storey up and down is seen, and lit, through the well, so
## casters there keep their shadow unless they lie more than a storey beyond.
## Movers (residents, the player, lift cars, bodies) are never touched.
## Outside the building, or on the roof, every instance is handed back.
##
## Only casters this node switched off are ever restored, and only if nothing
## else has written their shadow since.

const PLANE_MARGIN_M := 0.02
const FOOTPRINT_INSET_M := 0.4
const TALL_M := 12.0
const STAIR_REACH_M := 1.5
const PER_FRAME := 6000
const CHECK_INTERVAL_S := 0.2

var root: Node3D
var blockout: Node3D
var player: Node3D
var levels: Array[float] = []
var clear_height := 3.0
var floor_to_floor := 3.2
var footprint := Rect2()
var open_cores: Array[Rect2] = []
## Instance id -> [weakref, cached world AABB]
var _candidates: Dictionary = {}
## Instance id -> [weakref, original cast_shadow]
var _cut: Dictionary = {}
var _band := Vector2(INF, -INF)
var _target := Vector2(INF, -INF)
var _queue: Array = []
var _cursor := 0
var _due := 0.0
var _pending_nodes: Array[GeometryInstance3D] = []
var enabled := true
var last_sweep_cut := 0


func setup(owner_root: Node3D, owner_blockout: Node3D, owner_player: Node3D, layout: Dictionary) -> bool:
	root = owner_root
	blockout = owner_blockout
	player = owner_player
	if root == null or blockout == null:
		return false
	# The band test reads world Y directly; a tilted building would need more.
	if blockout.global_basis.y.normalized().dot(Vector3.UP) < 0.9999:
		return false
	var top_level := ""
	var top_y := -INF
	for level: Dictionary in layout.get("levels", []):
		levels.append(float(level.get("y", 0.0)))
		if float(level.get("y", 0.0)) > top_y:
			top_y = float(level.get("y", 0.0))
			top_level = str(level.get("id", ""))
	levels.sort()
	clear_height = float(layout.get("dimensions", {}).get("clear_height", 3.0))
	floor_to_floor = float(layout.get("dimensions", {}).get("floor_to_floor", 3.2))
	var bounds: Array = layout.get("dimensions", {}).get("outer_bounds", [])
	if levels.size() < 2 or bounds.size() != 4:
		return false
	for space: Dictionary in layout.get("spaces", []):
		var rect: Array = space.get("rect", [])
		# The top level's decks have no ceiling either, and cover the whole footprint.
		if bool(space.get("no_ceiling", false)) and rect.size() == 4 and str(space.get("level", "")) != top_level:
			open_cores.append(Rect2(Vector2(float(rect[0]), float(rect[1])), Vector2(float(rect[2]) - float(rect[0]), float(rect[3]) - float(rect[1]))).grow(STAIR_REACH_M))
	footprint = Rect2(Vector2(float(bounds[0]), float(bounds[1])), Vector2(float(bounds[2]) - float(bounds[0]), float(bounds[3]) - float(bounds[1]))).grow(-FOOTPRINT_INSET_M)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		_consider(node as GeometryInstance3D)
	return true


func _exit_tree() -> void:
	_restore_all()


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D:
		_pending_nodes.append(node as GeometryInstance3D)


## A static caster inside the footprint, or nothing.
func _consider(draw: GeometryInstance3D) -> void:
	if draw == null or not is_instance_valid(draw) or not draw.is_inside_tree() or not root.is_ancestor_of(draw):
		return
	if draw.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	var label := str(draw.name)
	if label == "Floor" or label == "Ceiling" or label.begins_with("Wall"):
		return
	var walk: Node = draw.get_parent()
	while walk != null and walk != root:
		if walk is CharacterBody3D or walk is RigidBody3D or walk is AnimatableBody3D or walk is PathFollow3D \
				or str(walk.name) == "PassengerElevator":
			return
		walk = walk.get_parent()
	var box := draw.global_transform * draw.get_aabb()
	if box.size.y > TALL_M or not box.size.is_finite():
		return
	var local := blockout.to_local(box.get_center())
	if not footprint.has_point(Vector2(local.x, local.z)):
		return
	var low := blockout.to_local(box.position)
	var high := blockout.to_local(box.end)
	var reach := Rect2(Vector2(minf(low.x, high.x), minf(low.z, high.z)), Vector2(absf(high.x - low.x), absf(high.z - low.z)))
	var near_core := false
	for core in open_cores:
		if core.intersects(reach, true):
			near_core = true
			break
	_candidates[draw.get_instance_id()] = [weakref(draw), box, near_core]


func _process(delta: float) -> void:
	if not _pending_nodes.is_empty():
		var fresh := _pending_nodes
		_pending_nodes = []
		for draw in fresh:
			if is_instance_valid(draw):
				_consider(draw)
				if _band.x < _band.y:
					_apply_one(draw.get_instance_id())
	_due -= delta
	if _due <= 0.0:
		_due = CHECK_INTERVAL_S
		if not is_instance_valid(player):
			player = root.get("player") as Node3D
		var band := band_for(player.global_position) if enabled and is_instance_valid(player) else Vector2(INF, -INF)
		if band != _target:
			_target = band
			_queue = _candidates.keys()
			_cursor = 0
			_band = band
	if _cursor < _queue.size():
		var stop := mini(_queue.size(), _cursor + PER_FRAME)
		for index in range(_cursor, stop):
			_apply_one(_queue[index])
		_cursor = stop
		if _cursor >= _queue.size():
			last_sweep_cut = _cut.size()


## [lowest, highest] world Y a caster must touch to keep its shadow, or an
## empty band (x > y) when the player is not on a storey of the building.
func band_for(feet: Vector3) -> Vector2:
	var local := blockout.to_local(feet)
	if not footprint.grow(FOOTPRINT_INSET_M).has_point(Vector2(local.x, local.z)):
		return Vector2(INF, -INF)
	var low := _storey_index(local.y + 0.3)
	var high := _storey_index(local.y + 1.7)
	# Below B1, above the top storey's ceiling, or on the roof: hand everything back.
	if low < 0 or high >= levels.size() - 1:
		return Vector2(INF, -INF)
	var origin_y := blockout.global_position.y
	return Vector2(origin_y + levels[low] - PLANE_MARGIN_M, origin_y + levels[high] + clear_height + PLANE_MARGIN_M)


func _storey_index(local_y: float) -> int:
	var found := -1
	for index in levels.size():
		if levels[index] <= local_y:
			found = index
	return found


func _apply_one(id: int) -> void:
	var row: Array = _candidates.get(id, [])
	if row.is_empty():
		return
	var draw := (row[0] as WeakRef).get_ref() as GeometryInstance3D
	if draw == null:
		_candidates.erase(id)
		_cut.erase(id)
		return
	var box: AABB = row[1]
	var reach := floor_to_floor if bool(row[2]) else 0.0
	var outside := _band.x < _band.y and (box.position.y > _band.y + reach or box.end.y < _band.x - reach)
	if outside:
		if not _cut.has(id) and draw.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_cut[id] = [row[0], draw.cast_shadow]
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif _cut.has(id):
		_restore(id)


func _restore(id: int) -> void:
	var row: Array = _cut[id]
	_cut.erase(id)
	var draw := (row[0] as WeakRef).get_ref() as GeometryInstance3D
	# Another owner wrote a shadow since: theirs stands.
	if draw != null and draw.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		draw.cast_shadow = row[1]


func _restore_all() -> void:
	for id in _cut.keys():
		_restore(id)


## Hands every caster back at once (reviews and tests).
func set_enabled(value: bool) -> void:
	enabled = value
	_target = Vector2(NAN, NAN)
	_due = 0.0
	if not value:
		_restore_all()
		_band = Vector2(INF, -INF)
		_queue = []
		_cursor = 0


## Applies the band for the player's present position in one pass (reviews).
func apply_now() -> int:
	if not is_instance_valid(player):
		player = root.get("player") as Node3D
	_band = band_for(player.global_position) if enabled and is_instance_valid(player) else Vector2(INF, -INF)
	_target = _band
	_queue = []
	_cursor = 0
	for id in _candidates.keys():
		_apply_one(id)
	last_sweep_cut = _cut.size()
	return _cut.size()


func cut_count() -> int:
	return _cut.size()


func candidate_count() -> int:
	return _candidates.size()


## Whether a box inside the building's footprint lies wholly beyond the
## player's present band: above its ceiling or below its floor, by a further
## storey where it comes within STAIR_REACH_M of an open stair or core, the
## same rule the shadow cut uses. False with no band (the player outside the
## building or on the roof) and for anything outside the footprint, which can
## be seen through a window. For owners holding work nobody on the player's
## storey can see (orison_v2_storey_presentation_gate.gd).
func excludes(box: AABB) -> bool:
	if not (_band.x < _band.y) or not is_instance_valid(blockout):
		return false
	var low := blockout.to_local(box.position)
	var high := blockout.to_local(box.end)
	var reach_rect := Rect2(Vector2(minf(low.x, high.x), minf(low.z, high.z)), Vector2(absf(high.x - low.x), absf(high.z - low.z)))
	var centre := reach_rect.get_center()
	if not footprint.has_point(centre):
		return false
	var reach := 0.0
	for core in open_cores:
		if core.intersects(reach_rect, true):
			reach = floor_to_floor
			break
	return box.position.y > _band.y + reach or box.end.y < _band.x - reach


## Whether the player stands on a storey of the building (the band is set).
func on_storey() -> bool:
	return _band.x < _band.y


## Whether a box's centre lies inside the building's footprint.
func in_footprint(box: AABB) -> bool:
	if not is_instance_valid(blockout):
		return false
	var local := blockout.to_local(box.get_center())
	return footprint.has_point(Vector2(local.x, local.z))
