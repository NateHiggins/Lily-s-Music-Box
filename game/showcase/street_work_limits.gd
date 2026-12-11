extends Node3D

## Shipped Queens street-work stock, placed just beyond the walking boundary.
func install(world: Node, bar: Node3D, frontage: Rect2) -> void:
	name = "PavementWorks"
	bar.add_child(self)
	var city := world.get_node_or_null("Midground")
	if not city:
		queue_free()
		return
	var parts: Array[MeshInstance3D] = []
	for part_name in ["furn_sawhorse__site_softwood", "furn_lantern__iron_blackened", "furn_lantern__glass_cut"]:
		var source := city.find_child(part_name, true, false) as MeshInstance3D
		if not source:
			queue_free()
			return
		parts.append(source)
	for end in [-1, 1]:
		var x := frontage.position.x - 0.8 if end < 0 else frontage.end.x + 0.8
		for z in [13.15, 26.25]:
			var at := bar.to_global(Vector3(x, 0, z))
			var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.7, at + Vector3.DOWN * 0.9, 1)
			var hit := bar.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				_place(to_local(hit.position), end, parts)

func _place(at: Vector3, end: int, parts: Array[MeshInstance3D]) -> void:
	var barricade := Node3D.new()
	add_child(barricade)
	barricade.position = at
	barricade.rotation.y = -float(end) * PI / 2
	for source in parts:
		var draw := MeshInstance3D.new()
		draw.mesh = source.mesh
		draw.material_override = source.material_override
		barricade.add_child(draw)
	var label := Label3D.new()
	label.text = "SIDEWALK CLOSED"
	label.font_size = 40
	label.pixel_size = 0.0025
	label.outline_size = 0
	label.modulate = Color("#2b1d14")
	label.position = Vector3(0, 0.895, 0.054)
	barricade.add_child(label)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ff9965")
	lamp.light_energy = 0.85
	lamp.omni_range = 3.5
	lamp.position = Vector3(0, 1.18, 0.33)
	barricade.add_child(lamp)
