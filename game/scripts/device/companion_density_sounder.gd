extends RefCounted
## A single horizontal beam. Depth is camera-forward metres; strength is a
## stylized echo, not a physical bulk-density or structural-safety estimate.
const RANGE_M := 5.0
const HALF_FAN_DEG := 24.0
const EXIT_PAD_M := 0.002
const THIN_M := 0.24
const RETURN := {"metal": 1.0, "masonry": 0.83, "plaster": 0.55, "wood": 0.56, "glass": 0.36, "unknown": 0.43}
const THROUGH := {"glass": 0.66, "wood": 0.44, "plaster": 0.39}

func sample_pixel(space: PhysicsDirectSpaceState3D, camera: Camera3D, exclude: Array[RID], x: int, y: int, grid := Vector2i(20,12), transmit := true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if space == null or not is_instance_valid(camera) or x < 0 or x >= grid.x or y < 0 or y >= grid.y:
		return result
	var eye := camera.get_camera_transform().orthonormalized()
	var forward := -eye.basis.z
	var side := ((float(x)+0.5)/float(grid.x)*2.0-1.0)*tan(deg_to_rad(HALF_FAN_DEG))
	var rise := (1.0-(float(y)+0.5)/float(grid.y)*2.0)*tan(deg_to_rad(15.0))
	var ray := (forward + eye.basis.x*side + eye.basis.y*rise).normalized()
	var end := eye.origin + RANGE_M * ray
	var query := PhysicsRayQueryParameters3D.create(eye.origin, end, 0xffffffff, exclude)
	query.hit_from_inside = true
	var hit := space.intersect_ray(query)
	var kind := _kind(hit)
	if kind.is_empty(): return result
	var point: Vector3 = hit.position
	result.append(_echo(kind, point, eye.origin, forward, 1.0))
	if not transmit or not THROUGH.has(kind): return result
	var body := hit.collider as StaticBody3D
	var owner_id := body.shape_find_owner(int(hit.shape))
	var shape_owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
	# Excluding this body on the overlap check is safe only for a single-shape
	# owner. Compound and concave walls cannot certify thickness this way.
	if body.get_shape_owners().size() != 1 or body.shape_owner_get_shape_count(owner_id) != 1: return result
	if shape_owner == null or not shape_owner.shape is BoxShape3D: return result
	var normal: Vector3 = hit.normal
	if normal.dot(ray) >= -0.01: return result # Inside or grazing.
	var transform := body.global_transform * body.shape_owner_get_transform(owner_id)
	if absf(transform.basis.determinant()) < 0.000001: return result
	var exit_m := _box_exit(transform, (shape_owner.shape as BoxShape3D).size, point, ray)
	if exit_m < EXIT_PAD_M or exit_m > THIN_M: return result
	var restart := point + ray * (exit_m + EXIT_PAD_M)
	if (end - restart).dot(ray) <= EXIT_PAD_M: return result
	# Check the entire prefix for overlapping peers, including bodies that
	# enclose the exit. Never drop the collider RID from the final echo query.
	var peers: Array[RID] = exclude.duplicate()
	peers.append(body.get_rid())
	query.exclude = peers
	query.to = restart
	if not space.intersect_ray(query).is_empty(): return result
	query.exclude = exclude
	query.from = restart
	query.to = end
	var second := space.intersect_ray(query)
	var second_kind := _kind(second)
	if not second_kind.is_empty() and second.collider != body:
		result.append(_echo(second_kind, second.position, eye.origin, forward, float(THROUGH[kind])))
	return result

static func _echo(kind: String, point: Vector3, eye: Vector3, forward: Vector3, transmission: float) -> Dictionary:
	var depth := clampf((point - eye).dot(forward), 0.0, RANGE_M)
	return {"kind": kind, "depth": depth, "strength": float(RETURN[kind]) * transmission * (1.0 - depth / (2.0 * RANGE_M))}

static func _box_exit(frame: Transform3D, size: Vector3, point: Vector3, direction: Vector3) -> float:
	var inv := frame.affine_inverse()
	var p := inv * point
	var v := inv.basis * direction # Leave unnormalized; t remains world metres.
	var half := size * 0.5
	var t := INF
	for axis in 3:
		if absf(p[axis]) > half[axis] + 0.0001: return -1.0
		if absf(v[axis]) > 0.000001:
			t = minf(t, (signf(v[axis]) * half[axis] - p[axis]) / v[axis])
	return t

static func _kind(hit: Dictionary) -> String:
	var body := hit.get("collider") as StaticBody3D
	if body == null or body is AnimatableBody3D: return ""
	var node: Node = body
	while node != null:
		if node is CharacterBody3D or node.is_in_group("animated_residents") or node.is_in_group("player_controller") or node.is_in_group("dream_lineage_bodies"): return ""
		node = node.get_parent()
	var owner_id := body.shape_find_owner(int(hit.shape))
	var owner := body.shape_owner_get_owner(owner_id) as Node
	if owner == null: return "unknown"
	var key := _material_key(owner)
	var draw := body.get_parent() as MeshInstance3D
	if key.is_empty() and body.get_shape_owners().size() == 1:
		key = _material_key(body)
		if key.is_empty() and draw != null and draw.mesh != null and draw.mesh.get_surface_count() == 1:
			key = _material_key(draw)
			if key.is_empty():
				var material := draw.get_active_material(0)
				if material != null: key = str(material.resource_name).trim_prefix("M_")
	if key.is_empty(): return "unknown"
	var tokens := key.to_lower().split("_", false)
	for token: String in tokens:
		if token in ["iron", "steel", "metal", "copper", "brass", "bronze", "galvanized"]: return "metal"
		if token in ["concrete", "brick", "masonry", "stone", "limestone", "marble", "terrazzo"]: return "masonry"
		if token in ["wood", "timber", "oak", "walnut", "pine", "mahogany"]: return "wood"
		if token == "plaster": return "plaster"
		if token == "glass": return "glass"
	return "unknown"

static func _material_key(node: Node) -> String:
	for tag: StringName in [&"v2_material_key", &"material_key"]:
		if node.has_meta(tag): return str(node.get_meta(tag))
	return ""
