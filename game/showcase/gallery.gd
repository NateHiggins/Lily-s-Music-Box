extends Node3D
## Shared street and arcade dressing. Keep the real clock, switched lamps, glazing
## geometry, collision and all of the shopfront actors in their original cells.
var previous := {}
var signs := []
var inspected: Label3D
var shine: Tween
var read_until := 0.
var enamel: Color

# Use the painted faces, including the two wayfinding plates above the rope.
# No extra collision bodies in the walkable passage.
func register_face(label: Label3D, owner_sign: ShopSignProp, span: Vector2) -> void:
	signs.append([label,owner_sign,span*.5])

func sightline(camera: Camera3D) -> int:
	var best := 6.5
	var found := -1
	var forward := -camera.global_basis.z
	if forward.y < .07:return found
	for i in signs.size():
		var label: Label3D = signs[i][0]
		var dot := -forward.dot(label.global_basis.z)
		if dot < .18:continue
		var origin := label.to_local(camera.global_position)
		var distance := origin.z/dot
		if distance<=0. or distance>=best:continue
		var hit := origin+(label.global_basis.inverse()*forward)*distance
		var half: Vector2 = signs[i][2]
		if absf(hit.x)>half.x or absf(hit.y)>half.y:continue
		best=distance
		found=i
	return found

func read_sign(i: int) -> void:
	if shine and shine.is_valid():
		shine.kill()
		inspected.modulate=enamel
	inspected=signs[i][0]
	enamel=inspected.modulate
	read_until=2.8
	shine=create_tween()
	shine.tween_property(inspected,"modulate",Color.WHITE,.09)
	shine.tween_property(inspected,"modulate",enamel,.42)

func sign_hint(i: int, hours: PassageHoursDirector, use: String) -> String:
	var shop: ShopSignProp = signs[i][1]
	if read_until>0. and inspected==signs[i][0]:
		var state := hours.sign_status_for_trade(shop.trade)
		return "%s   ·   %s   ·   %s" % [shop.sign_text,state.hours_state,state.light_state]
	return use+"   ·   Read "+shop.sign_text

var canopy: ShaderMaterial
var music: Node
var wet := false

func _glass(exposed := false, opal := false) -> ShaderMaterial:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://showcase/arcade_glass.gdshader")
	glass.set_shader_parameter("to_hall", Projection(global_transform.affine_inverse()))
	glass.set_shader_parameter("exposed", exposed)
	glass.set_shader_parameter("opal", opal)
	return glass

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
			if fields[1] == "milk_glass": part.material_override.emission_energy_multiplier = .36
			part.reparent(self,false)
		else:
			for mount in sockets[fields[0]]:
				var copy := part.duplicate() as MeshInstance3D
				mount.add_child(copy)
				if fields[1] == "milk_glass":
					copy.material_override = part.material_override.duplicate()
					shades[copy.material_override] = bulbs[mount]
	stock.free()
	canopy = _glass(true)
	music = get_tree().current_scene.get("orchestra")
	var pane := _glass()
	var clerestory := _glass(false, true)
	for panel in find_children("Hall_glass_drawn_expressive*", "MeshInstance3D", true, false):
		panel.material_override = clerestory
	preload("res://showcase/arcade_foundry.gd").new().build(self, clerestory)
	for leaf in passage.get_node("PassageActors/ArcadeDoors").find_children("*Glass","MeshInstance3D",true,false):
		_borrow(leaf,&"material_override",pane)
	for mesh: MeshInstance3D in passage.get_node("ResidentGeometry").find_children("*","MeshInstance3D",true,false):
		var id := str(mesh.name)
		if id == "ArcadePlaza_public_roof_glazing": _borrow(mesh,&"material_override",canopy)
		elif id.begins_with("ArcadePlaza_shop_") and id.ends_with("_glazing"): _borrow(mesh,&"material_override",pane)
		elif "_otis___son_carboy" in id and "__fill" in id:
			# The four stock bottles read as little neon signs at full emission.
			var syrup:=StandardMaterial3D.new()
			syrup.albedo_color=Color("9b6329")
			syrup.roughness=.21
			syrup.emission_enabled=true
			syrup.emission=Color("e2ad45")
			syrup.emission_energy_multiplier=.16
			_borrow(mesh,&"material_override",syrup)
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
		var reverse := Node3D.new()
		add_child(reverse)
		reverse.position = Vector3(14,4.075,38.62 if north else 59.02)
		reverse.rotation.y = PI if north else 0.
		_caption(reverse, "P E N N Y   •   A R C A D E" if north else "V A N T R Y   •   E X I T", Vector3.ZERO, .0027)
	preload("res://showcase/signwriting.gd").new().install(self,passage)
	_photo_walk()
	_polish()
	for z in [41.,46.,52.27,57.]:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = Vector3(14,5.91,z)
		light.light_color = Color("#ffcf94")
		light.light_energy = .76
		light.light_specular = .18
		light.omni_range = 5.6
	return true

# Two little exhibitions, one on each return wall. The same press
# negatives turn up as puzzles on the Mutoscope further along the aisle.
func _photo_walk() -> void:
	var prints := preload("res://showcase/encore_cabinet.gd").PRINTS
	var titles := ["The night editor","Accounts received","Cold storage","Passengers of the air","Last tram home","No passage"]
	var brass := _finish("brass")
	var iron := _finish("cast_iron")
	iron.normal_scale = .06
	iron.uv1_scale *= 1.8
	var mat := _finish("milk_glass")
	mat.emission_energy_multiplier = .45
	var velvet := StandardMaterial3D.new()
	velvet.albedo_color = Color("#321521")
	velvet.roughness = .89
	for side in [-1,1]:
		var wall := Node3D.new()
		add_child(wall)
		wall.position = Vector3(14.+side*3.12,0,32.95)
		wall.rotation.y = -side*PI*.5
		_trim(wall,Vector3(0,1.56,-.13),Vector3(8.24,3.12,.22),iron)
		for y in [.14,.52,2.57,3.12]:
			_trim(wall,Vector3(0,y,.015),Vector3(8.25,.045,.087),brass)
		_caption(wall,"VANTRY   •   PRESS   PHOTOGRAPHS" if side<0 else "VANTRY   •   THE   WORLD   IN   PICTURES",Vector3(0,2.85,.05),.0037)
		for i in 3:
			var index := i+(3 if side>0 else 0)
			var x := (i-1)*2.69
			_trim(wall,Vector3(x,1.54,0),Vector3(2.55,1.94,.04),velvet)
			_trim(wall,Vector3(x,1.65,.038),Vector3(2.05,1.49,.055),brass)
			_trim(wall,Vector3(x,1.65,.068),Vector3(2.,1.44,.02),iron)
			var plate := Sprite3D.new()
			wall.add_child(plate)
			plates[prints[index]] = plate
			plate.texture = load("res://assets/ui/newspaper/pictures/f_"+prints[index]+".webp")
			plate.position = Vector3(x,1.65,.085)
			plate.pixel_size = minf(1.91/plate.texture.get_width(),1.35/plate.texture.get_height())
			plate.modulate = Color("#f5dfbe")
			plate.double_sided = false
			plate.transparent = false
			_caption(wall,titles[index].to_upper(),Vector3(x,.75,.072),.00171)
			_trim(wall,Vector3(x,2.45,.12),Vector3(.84,.062,.21),brass)
			_trim(wall,Vector3(x,2.414,.16),Vector3(.77,.02,.095),mat)
	for z in [31.,36.]:
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = Vector3(14,3.1,z)
		lamp.light_color = Color("#ffbf7e")
		lamp.light_energy = 1.4
		lamp.light_specular = .04
		lamp.omni_range = 6.

func _trim(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	piece.mesh = box
	piece.material_override = material
	parent.add_child(piece)
	piece.position = at

func _caption(parent: Node3D, words: String, at: Vector3, scale_px: float) -> void:
	var lettering := Label3D.new()
	parent.add_child(lettering)
	lettering.text = words
	lettering.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	lettering.font_size = 58
	lettering.pixel_size = scale_px
	lettering.double_sided = false
	lettering.outline_size = 0
	lettering.modulate = Color("#ffdf9e")
	lettering.position = at

func _process(_delta: float) -> void:
	if is_instance_valid(music) and wet != music.raining:
		wet = music.raining
		canopy.set_shader_parameter("wet", wet)
	for mat in shades:
		var bulb: OmniLight3D = shades[mat]
		if is_instance_valid(bulb):
			var lit := bulb.is_visible_in_tree() and bulb.light_energy > .01
			if mat.emission_enabled != lit: mat.emission_enabled = lit


# A solved Mutoscope negative gains a printer's mark on the actual mat.
# The gallery lives on the street, so the mark survives a trip to the bar.
var plates := {}
var solved := {}

func stamp(print_id: String) -> void:
	if solved.has(print_id) or not plates.has(print_id): return
	var mark := MeshInstance3D.new()
	mark.name = "PrintersCat"
	var face := QuadMesh.new()
	face.size = Vector2(.212,.188)
	mark.mesh = face
	var gilt := ShaderMaterial.new()
	gilt.shader = preload("res://showcase/printers_cat.gdshader")
	gilt.set_shader_parameter("phase",float(solved.size())*1.37)
	mark.material_override = gilt
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plates[print_id].add_child(mark)
	mark.position = Vector3(.974,-.9,.004)
	solved[print_id] = mark

func _polish() -> void:
	# A thin wax highlight on the existing terrazzo, below the wet footprints.
	var wax := ShaderMaterial.new()
	wax.shader = preload("res://showcase/arcade_wax.gdshader")
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(5.4,31.94)
	var layer := MeshInstance3D.new()
	layer.mesh = floor_plane
	layer.material_override = wax
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	layer.position = Vector3(14,.011,44.76)
	# Join the cross aisle flush to the long runner, with no alpha overlap.
	for side in [-1.,1.]:
		var wing=MeshInstance3D.new()
		wing.mesh=PlaneMesh.new()
		wing.mesh.size=Vector2(10.,1.82)
		wing.material_override=wax.duplicate()
		wing.material_override.set_shader_parameter("origin",Vector2(side*7.7,15.))
		wing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wing)
		wing.position=layer.position+Vector3(side*7.7,0,15.)
