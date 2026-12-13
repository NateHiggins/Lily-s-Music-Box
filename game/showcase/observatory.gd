extends Node3D
## Skywatch observatory. Mounted in the deck frame for the life of this world.
## The weather owner supplies wind and daylight even during reverse travel.
var sky: ShaderMaterial
var rotor: Node3D
var lamps: Array[OmniLight3D] = []
var lit: Array[StandardMaterial3D] = []
var update_left := 0.
var night := -1.
var mist := -1.
var bridge_steel: ShaderMaterial
var bridge_lights: StandardMaterial3D
const FINISHES := {
	"brass": Color("#835126"), "cast_iron": Color("#20222c"),
	"limestone": Color("#624939"), "copper_aged": Color("#1c494a"),
	"enamel": Color("#0e1d2d")
}

func install(weather: ShaderMaterial, bridge: Node3D) -> void:
	sky = weather
	var loader := GLTFDocument.new()
	var state := GLTFState.new()
	if loader.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/observatory.glb"),"",state) != OK:
		push_error("Observatory stock unavailable")
		return
	var stock := loader.generate_scene(state) as Node3D
	if not stock: return
	add_child(stock)
	rotor = Node3D.new()
	add_child(rotor)
	rotor.position = Vector3(1.6,24.78,-3.16)
	# Bind to the existing engineering frame. Keep its collision, LOD and
	# telescope identity intact. This world and its bridge retire together.
	if bridge:
		for member: MeshInstance3D in bridge.find_children("*__painted_steel","MeshInstance3D",true,false):
			if not member.material_override is ShaderMaterial: continue
			if not bridge_steel:
				bridge_steel = member.material_override.duplicate() as ShaderMaterial
				bridge_steel.set_shader_parameter("emission_color",Color("#8085ad"))
			member.material_override = bridge_steel
	var surfaces := {}
	for part: MeshInstance3D in stock.find_children("*","MeshInstance3D",true,false):
		var fields := str(part.name).split("_",true,1)
		var key := fields[1]
		var tint := Color("#ffd18c")
		match fields[0]:
			"Signnw3": tint = Color("#ff7643")
			"Signne2": tint = Color("#7fe4cf")
			"Signfarne": tint = Color("#ffc856")
			"Signfars": tint = Color("#ff8660")
			"Tank": tint = Color("#ff4126")
			"Bridge":
				if not bridge:
					part.hide()
					continue
				part.global_transform = bridge.global_transform * part.transform
				tint = Color("#ffca71")
			"Rotor": part.reparent(rotor,false)
		if key == "glass_drawn_expressive": tint = Color("#efb36b")
		var glow := key in ["milk_glass","glass_drawn_expressive"]
		var slot := key + (tint.to_html() if glow else "")
		if not surfaces.has(slot):
			var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
			mat.uv1_triplanar = false
			mat.uv1_scale = Vector3.ONE / float(MatLib.SETS[key][3])
			mat.normal_scale = .24
			mat.roughness = .48
			if key == "enamel": mat.albedo_color = Color("#15253b")
			if key == "copper_aged": mat.albedo_color = Color("#61b3a3")
			mat.emission_enabled = true
			mat.emission = tint if glow else FINISHES[key]
			if glow and fields[0]=="Bridge":
				# As with the city's far traffic, preserve these point lights in
				# ordinary haze. The selected fog stop still swallows the span.
				bridge_lights = mat
				mat.disable_fog = true
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				mat.albedo_color = Color("#ffdd88")
			elif glow: lit.append(mat)
			surfaces[slot] = mat
		part.material_override = surfaces[slot]
	# Sign centres follow the uprights in build_showcase_roof.py.
	_sign("P U B L I C   S T A I R",Vector3(-2.39,21.583,0),-PI/2,.00158,Color("#ffe3b5"))
	_sign("S E R V I C E",Vector3(9.31,21.583,3),-PI/2,.00192,Color("#ffe3b5"))
	_sign("W O R S   •   1610",Vector3(41.983,21.91,11.04),-PI/2,.011,Color("#ffad63"))
	_sign("V A N T R Y",Vector3(-36.883,24.21,12.63),PI/2,.011,Color("#90ffe3"))
	_sign("P E R F E C T O   R A D I O",Vector3(4,23.21,-76.883),0.,.0138,Color("#ffe2aa"))
	_sign("K E Y S T O N E   C O A L",Vector3(-53,22.51,49.883),PI,.0128,Color("#ffcf75"))
	for side in [-1,1]:
		_sign("T H E   O R I S O N",Vector3(1.6,21.404,side*4.09),0. if side>0 else PI,.0029,Color("#ffda94"))
		_lamp(Vector3(1.6,21.16,side*5.63),5.6,.95,Color("#ffbd78"))
		_lamp(Vector3(11.35,20.6,5.25+side*6.36),4.9,.7,Color("#ffce91"))
		_lamp(Vector3(-8.6+side*2.36,21.48,-6.8),4.6,.94,Color("#ffc784"))
	_lamp(Vector3(-1.54,20.54,-9.51),3.36,.78,Color("#ffd494"))
	_lamp(Vector3(-4.01,20.61,-.66),3.46,.93,Color("#f7c68b"))
	_lamp(Vector3(7.9,20.58,2.25),3.18,.84,Color("#f7c68b"))
	_lamp(Vector3(7.75,20.85,6.22),5.1,.92,Color("#ffd28a"))
	_lamp(Vector3(-10.84,20.54,8.79),6.,.58,Color("#f5c595"))
	# Reflected shop and billboard light grazing the brick cornices.
	for point: Vector3 in [Vector3(37,17,-3),Vector3(37,19,11),Vector3(-32,19,12),
			Vector3(-31,17,-35),Vector3(-52,18,40),Vector3(5,18,-67),Vector3(47,16,-26),
			Vector3(-19,16,58),Vector3(22,13,18),Vector3(0,13,-26),
			Vector3(-28,13,-27),Vector3(64,14,34),Vector3(22,13,-9),Vector3(-27,15,58)]:
		_lamp(point,13.,1.87,Color("#ffa361") if point.x>0 else Color("#ffc481"))
	_update_lights()

func _sign(words: String, point: Vector3, yaw: float, size: float, ink: Color) -> void:
	var label := Label3D.new()
	add_child(label)
	label.position = point
	label.rotation.y = yaw
	label.text = words
	label.font_size = 68
	label.pixel_size = size
	label.outline_size = 3
	label.outline_modulate = Color("#2a170d")
	label.modulate = ink
	label.double_sided = false

func _lamp(point: Vector3, reach: float, gain: float, tint: Color) -> void:
	var bulb := OmniLight3D.new()
	add_child(bulb)
	bulb.position = point
	bulb.omni_range = reach
	bulb.omni_attenuation = .79
	bulb.light_color = tint
	bulb.light_specular = .23
	bulb.set_meta("rated_energy",gain)
	lamps.append(bulb)

func _update_lights() -> void:
	if not sky: return
	var sun: Vector3 = sky.get_shader_parameter("sun_direction")
	var amount := 1.-smoothstep(-.12,.25,sun.y)
	var fog: float = sky.get_shader_parameter("showcase_fog")
	if absf(night-amount)<.003 and absf(mist-fog)<.003: return
	mist = fog
	night = amount
	if bridge_steel: bridge_steel.set_shader_parameter("emission_energy",night*.29)
	if bridge_lights:
		bridge_lights.disable_fog = fog<.8
		var intensity := night*(1.-smoothstep(0.,.78,fog))
		bridge_lights.albedo_color = Color(1.,.86,.54,intensity)
		bridge_lights.emission_energy_multiplier = intensity*3.8
	for bulb in lamps:
		bulb.visible = night>.003
		bulb.light_energy = float(bulb.get_meta("rated_energy"))*night
	for surface in lit: surface.emission_energy_multiplier = .23+1.19*night

func _process(delta: float) -> void:
	if not rotor or not sky: return
	var wind: float = sky.get_shader_parameter("cloud_wind_speed")
	rotor.rotate_y(delta*clampf(absf(wind)*.31,0.,6.))
	update_left -= delta
	if update_left <= 0.:
		update_left = .12
		_update_lights()
