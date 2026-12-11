extends RefCounted
## Showcase lighting for the fitted roof membrane and two exterior door jambs.
## The roof rolls already carry UVs, measured lap geometry and native wetness.
static func install(world: OrisonV2RuntimeRoot) -> void:
	var deck: Node3D = world.adapter.root
	var membrane := deck.get_node_or_null("RoofMembrane")
	var beds := 0
	if membrane != null:
		for draw: MeshInstance3D in membrane.find_children("*", "MeshInstance3D", true, false):
			var finish := draw.material_override as ShaderMaterial
			if finish == null or finish.get_shader_parameter("component_roof") != true:
				continue
			# Existing source albedo is very dark (median sRGB 47). Bring the
			# stone granules and lap bonds out of the toe of the dusk exposure.
			# The owner constructs a separate fitted material for each sheet.
			finish.set_shader_parameter("component_tone", 2.8)
			beds += 1
	var stock := world.find_child("SITE_SHOP_LT_MODEL_LAUNDRY", true, false) as Node3D
	var lamps := 0
	if stock != null:
		for point: Vector3 in [Vector3(-2.51, 21.24, 1.0), Vector3(9.19, 21.24, 4.0)]:
			if _mount(stock, deck, point):
				lamps += 1
	print("SHOWCASE ROOF native roll panels ", beds, " caged service lamps ", lamps)

static func _mount(stock: Node3D, deck: Node3D, point: Vector3) -> bool:
	var mount := Node3D.new()
	mount.name = "CagedRoofServiceLamp"
	deck.add_child(mount, true)
	mount.position = point
	# Its existing 200 mm back bracket seats against the west bulkhead face.
	mount.rotation.y = PI * .5
	var bulb := Vector3.ZERO
	var parts := 0
	for original: MeshInstance3D in stock.find_children("*", "MeshInstance3D", true, false):
		if not original.has_meta("native_fixed_light_part"):
			continue
		var part := MeshInstance3D.new()
		part.mesh = original.mesh
		part.transform = stock.global_transform.affine_inverse() * original.global_transform
		part.material_override = original.material_override
		if "Bulb" in str(original.name) and part.material_override is StandardMaterial3D:
			var glass := part.material_override.duplicate() as StandardMaterial3D
			glass.emission_enabled = true
			glass.emission = Color(1., .66, .33)
			glass.emission_energy_multiplier = 1.4
			part.material_override = glass
			bulb = part.transform * part.mesh.get_aabb().get_center()
		mount.add_child(part)
		parts += 1
	if parts == 0:
		mount.queue_free()
		return false
	var light := OmniLight3D.new()
	mount.add_child(light)
	light.position = bulb + Vector3(0., 0., -.04)
	light.light_color = Color(1., .75, .47)
	light.light_energy = .95
	light.omni_range = 2.5
	light.shadow_enabled = false
	return true
