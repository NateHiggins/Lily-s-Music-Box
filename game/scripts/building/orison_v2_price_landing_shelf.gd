extends RefCounted
## Fixed corridor furniture. The adapter owns its installed body and lifetime.
const ID := "F04_PRICE_LANDING_SHELF"
const STOCK := preload("res://assets/props/price_landing_shelf.glb")
const FINISHES := {"ShelfOak": "oak_work_surface", "ShelfIron": "iron_blackened"}


static func mount(adapter: Variant) -> bool:
	var stock := STOCK.instantiate() as Node3D
	var body := StaticBody3D.new()
	body.add_child(stock)
	var seen := {}
	for node: Node in stock.find_children("*", "MeshInstance3D", true, false):
		var draw := node as MeshInstance3D
		if not FINISHES.has(str(draw.name)) or seen.has(draw.name) or draw.mesh == null \
				or draw.mesh.get_surface_count() != 1 or draw.get_parent() != stock:
			body.free()
			return false
		seen[draw.name] = true
		var key := str(FINISHES[str(draw.name)])
		var surface := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		surface.uv1_triplanar = false
		draw.set_surface_override_material(0, surface)
		draw.set_meta("v2_material_key", key)
		draw.set_meta("material_key", key)
		var shape := draw.mesh.create_trimesh_shape()
		if shape == null:
			body.free()
			return false
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = stock.transform * draw.transform
		body.add_child(collision)
	if seen.size() != FINISHES.size() or not adapter.mount_consumer(ID, body):
		body.free()
		return false
	return true
