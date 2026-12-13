extends Node3D
## Dressing for the encore only. Keep the real clock, switched lamps, glazing
## geometry, collision and all of the shopfront actors in their original cells.
var previous := {}
var shades := {}
var dimmers := {}
var fittings: Array[Node3D] = []

func _borrow(node: Node, property: StringName, value: Variant) -> void:
	if not previous.has(node): previous[node] = {}
	previous[node][property] = node.get(property)
	node.set(property,value)

func _exit_tree() -> void:
	for node in previous:
		if is_instance_valid(node):
			for property in previous[node]:
				node.set(property,previous[node][property])
	previous.clear()
	for actor in dimmers:
		if is_instance_valid(actor): actor.set_state_gain(dimmers[actor])
	for fitting in fittings:
		if is_instance_valid(fitting): fitting.queue_free()

func _finish(key: String) -> StandardMaterial3D:
	var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
	mat.uv1_triplanar = false
	mat.uv1_scale = Vector3.ONE / float(MatLib.SETS[key][3])
	mat.normal_scale = .16
	mat.roughness = .52
	mat.emission_enabled = true
	mat.emission = Color("#201816")
	match key:
		"milk_glass": mat.emission = Color("#ffda97")
		"glass_drawn_expressive": mat.emission = Color("#2a4453")
		"brass": mat.emission = Color("#906032")
		"limestone": mat.emission = Color("#624c3a")
		"cast_iron": mat.emission = Color("#14161a")
		"arcade_terrazzo_dark":
			mat.albedo_color = Color("#392833")
			mat.emission_enabled = false
	return mat

func install(passage: Node3D) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/gallery.glb"),"",state) != OK: return false
	var stock := doc.generate_scene(state) as Node3D
	if not stock: return false
	var sockets := {"Pendant":[],"Sconce":[],"Axle":[]}
	var bulbs := {}
	for cart in passage.find_children("PassagePushcart_*","RigidBody3D",true,false):
		var mount := Node3D.new()
		cart.add_child(mount)
		fittings.append(mount)
		sockets.Axle.append(mount)
	for spill in passage.find_children("ShowGlobeLight*","Light3D",true,false):
		_borrow(spill,&"light_cull_mask",0)
	for actor in passage.get_node("PassageActors").get_children():
		var id := str(actor.name)
		var pendant := id.begins_with("PASSAGE_AISLE_LT_")
		if not pendant and not id.begins_with("SITE_SHOP_"): continue
		if actor.has_method("set_state_gain") and not pendant:
			dimmers[actor] = actor.get("_state_gain")
			actor.set_state_gain(.065 if id.ends_with("FUNERAL_PARLOUR") else .54)
		for bulb: OmniLight3D in actor.find_children("*","OmniLight3D",true,false):
			var point := passage.to_local(bulb.global_position)
			if point.z < 38.6 or point.z > 59.: continue
			_borrow(bulb,&"light_specular",.025)
			if not pendant: _borrow(bulb,&"omni_attenuation",.56)
			if not pendant and not id.begins_with("SITE_SHOP_LT_"): continue
			if absf(point.y-(3.22 if pendant else 2.15))>.02: continue
			var mount := Node3D.new()
			add_child(mount)
			mount.position = point
			sockets["Pendant" if pendant else "Sconce"].append(mount)
			bulbs[mount] = bulb
	for part: MeshInstance3D in stock.find_children("*","MeshInstance3D",true,false):
		var fields := str(part.name).split("_",true,1)
		part.material_override = _finish(fields[1])
		if fields[0] == "Hall":
			part.reparent(self,false)
		else:
			for mount in sockets[fields[0]]:
				var copy := part.duplicate() as MeshInstance3D
				mount.add_child(copy)
				if fields[1] == "milk_glass":
					copy.material_override = part.material_override.duplicate()
					shades[copy.material_override] = bulbs[mount]
	stock.free()
	var roof := _finish("glass_drawn_expressive")
	roof.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	roof.albedo_color = Color(.65,.78,.91,.51)
	roof.emission = Color("#435e82")
	roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pane := roof.duplicate() as StandardMaterial3D
	pane.emission_enabled = false
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.cull_mode = BaseMaterial3D.CULL_BACK
	for leaf in passage.get_node("PassageActors/ArcadeDoors").find_children("*Glass","MeshInstance3D",true,false):
		_borrow(leaf,&"material_override",pane)
	pane.albedo_color = Color(.34,.37,.40,.034)
	for mesh: MeshInstance3D in passage.get_node("ResidentGeometry").find_children("*","MeshInstance3D",true,false):
		var id := str(mesh.name)
		if id == "ArcadePlaza_public_roof_glazing": _borrow(mesh,&"material_override",roof)
		elif id.begins_with("ArcadePlaza_shop_") and id.ends_with("_glazing"): _borrow(mesh,&"material_override",pane)
		elif id.ends_with("clock_fixed__milk_glass"):
			var dial := _finish("milk_glass")
			dial.emission_energy_multiplier = .61
			_borrow(mesh,&"material_override",dial)
		elif id.begins_with("F01_retail_arcade_clock_") and id.ends_with("_hand"):
			# Follow the animated pivot. The old translucent dial enclosed its hands.
			var pointer := MeshInstance3D.new()
			pointer.mesh = mesh.mesh
			pointer.material_override = _finish("cast_iron")
			mesh.add_child(pointer)
			pointer.position.z = .027
			fittings.append(pointer)
	for north in [true,false]:
		var sign := Label3D.new()
		add_child(sign)
		sign.position = Vector3(14,4.075,38.8 if north else 58.84)
		sign.rotation.y = 0. if north else PI
		sign.pixel_size = .00245
		sign.font_size = 70
		sign.outline_size = 0
		sign.modulate = Color("#ffdb93")
		sign.text = "V A N T R Y   •   MCMXXVI" if north else "W O R S   •   1610"
	for z in [41.,46.,52.27,57.]:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = Vector3(14,5.91,z)
		light.light_color = Color("#ffcf94")
		light.light_energy = .76
		light.light_specular = .18
		light.omni_range = 5.6
	return true

func _process(_delta: float) -> void:
	for mat in shades:
		var bulb: OmniLight3D = shades[mat]
		if is_instance_valid(bulb):
			var lit := bulb.is_visible_in_tree() and bulb.light_energy > .01
			if mat.emission_enabled != lit: mat.emission_enabled = lit
