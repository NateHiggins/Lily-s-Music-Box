extends RefCounted
## Resolves a short trip between an existing staff station and a rehearsal mark
## through the installed room. The show motor still owns every physical step.
const Walk := preload("res://scripts/characters/harukiya_show_walk.gd")
const PROBE_STEP := .14
const JOIN_DISTANCE := 2.5

var _space: PhysicsDirectSpaceState3D
var _clearance := PhysicsShapeQueryParameters3D.new()


func find_path(bar: OrisonV2BarRegion, from: Vector3, to: Vector3) -> PackedVector3Array:
	if not is_instance_valid(bar) or not is_instance_valid(bar.destination) or not from.is_finite() or not to.is_finite():
		return PackedVector3Array()
	var nav := bar.destination.get_node_or_null("Navigation")
	if nav == null:
		return PackedVector3Array()
	_space = bar.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = .28
	capsule.height = 1.40
	_clearance.shape = capsule
	_clearance.collision_mask = 1
	if _passable(from, to):
		return PackedVector3Array([to])

	var graph := AStar3D.new()
	var ids := {}
	for row: Dictionary in bar.destination.spec.navigation.nodes:
		var marker := nav.get_node_or_null(str(row.id)) as Node3D
		if marker == null:
			continue
		var id := graph.get_available_point_id()
		ids[row.id] = id
		graph.add_point(id, marker.global_position)
	for edge: Array in bar.destination.spec.navigation.edges:
		if not ids.has(edge[0]) or not ids.has(edge[1]):
			continue
		var a: int = ids[edge[0]]
		var b: int = ids[edge[1]]
		var point_a := graph.get_point_position(a)
		var point_b := graph.get_point_position(b)
		if _passable(point_a, point_b):
			graph.connect_points(a, b, false)
		if _passable(point_b, point_a):
			graph.connect_points(b, a, false)
	var first := graph.get_available_point_id()
	graph.add_point(first, from)
	var last := graph.get_available_point_id()
	graph.add_point(last, to)
	for id: int in ids.values():
		var position := graph.get_point_position(id)
		if from.distance_to(position) <= JOIN_DISTANCE and _passable(from, position):
			graph.connect_points(first, id, false)
		if to.distance_to(position) <= JOIN_DISTANCE and _passable(position, to):
			graph.connect_points(id, last, false)
	var path := graph.get_point_path(first, last)
	return path.slice(1)


func _passable(from: Vector3, to: Vector3) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / PROBE_STEP))
	var floor_y := from.y
	for step: int in range(steps + 1):
		var point := from.lerp(to, float(step) / steps)
		point.y = floor_y
		var ground := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .34, point - Vector3.UP * .50, 1)
		var hit := _space.intersect_ray(ground)
		if hit.is_empty():
			return false
		var rise := absf(float(hit.position.y) - floor_y)
		if rise > Walk.STEP_LIMIT or ((hit.normal as Vector3).y < .45 and rise > .06):
			return false
		floor_y = hit.position.y
		_clearance.transform.origin = Vector3(point.x, floor_y + Walk.FLOOR_LIFT + .70, point.z)
		if not _space.intersect_shape(_clearance, 1).is_empty():
			return false
	return absf(floor_y - to.y) <= .08
