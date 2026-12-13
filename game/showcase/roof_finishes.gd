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
		_front_practicals(stock, deck)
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
	light.light_energy = .48
	light.omni_attenuation = .65
	light.light_specular = .12
	light.omni_range = 2.5
	light.shadow_enabled = false
	return true


## A low run of guarded bulbs rakes the first few metres of the roof rolls.
## The wall lip is only 20 cm high. The original 16 cm diameter cage, socket
## and glass fit when seated horizontally against its inward masonry face.
static func _front_practicals(stock: Node3D, deck: Node3D) -> void:
	var faces := Node3D.new()
	faces.name = "FrontParapetPracticalLights"
	deck.add_child(faces)
	var source: Array[MeshInstance3D] = []
	var glass := StandardMaterial3D.new()
	for piece: MeshInstance3D in stock.find_children("*", "MeshInstance3D", true, false):
		if not piece.has_meta("native_fixed_light_part"):
			continue
		var component := str(piece.get_meta("native_fixed_light_part"))
		# Reuse the rigid head. Its hanging cord and projecting jamb bracket
		# belong only to the suspended installation.
		if "__Mount_" in component or component.ends_with("_rubber"):
			continue
		source.append(piece)
		if "__Bulb_" in component:
			glass = piece.material_override.duplicate() as StandardMaterial3D
			glass.emission_enabled = true
			glass.emission = Color(1., .72, .40)
			glass.emission_energy_multiplier = 1.35
	for x: float in [-3.6, .5, 4.6, 8.7, 12.8]:
		var head := Node3D.new()
		faces.add_child(head)
		# z=-12.225 is the inward face of the original 250 mm parapet wall.
		head.position = Vector3(x, 19.315, -12.223)
		head.rotation.x = -PI / 2.
		var bulb := Vector3.ZERO
		for original in source:
			var part := MeshInstance3D.new()
			head.add_child(part)
			part.mesh = original.mesh
			# The head's ceramic foot is at -0.415 m in fitted-light stock.
			part.position.y = .415
			part.material_override = original.material_override
			if "__Bulb_" in str(original.get_meta("native_fixed_light_part")):
				part.material_override = glass
				bulb = part.transform * part.mesh.get_aabb().get_center()
		var lamp := OmniLight3D.new()
		head.add_child(lamp)
		lamp.position = bulb + Vector3.DOWN * .07
		lamp.light_color = Color(1., .77, .53)
		lamp.light_energy = .68
		lamp.omni_range = 3.4
		lamp.omni_attenuation = .65
		lamp.light_specular = .14
		lamp.shadow_enabled = false
