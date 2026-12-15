extends RefCounted
const Thresholds := preload("res://showcase/arcade_thresholds.gd")
## Static ironwork in passage metres. Batch like castings by finish so the
## mouldings and fasteners do not each require their own draw call.
var batches := {}
var finishes := {}

func _part(key: String, at: Vector3, size: Vector3, frame := Basis.IDENTITY) -> void:
	if not batches.has(key): batches[key] = []
	batches[key].append(Transform3D(frame * Basis.from_scale(size), at))

func _rod(key: String, a: Vector3, b: Vector3, width: float) -> void:
	var axis := b-a
	var side := axis.cross(Vector3.BACK if absf(axis.normalized().z)<.95 else Vector3.RIGHT).normalized()
	_part(key,(a+b)*.5,Vector3(width,axis.length()+.004,width),Basis(side,axis.normalized(),side.cross(axis).normalized()))

func build(hall: Node3D, opal: Material) -> void:
	finishes = {"iron":hall._finish("cast_iron"),"gold":hall._finish("brass"),
		"stone":hall._finish("limestone"),"tile":hall._finish("arcade_terrazzo_dark"),
		"opal":opal,"lamp":hall._finish("milk_glass")}
	finishes.gold.emission_energy_multiplier = .39
	finishes.stone.emission_energy_multiplier = .52
	finishes.lamp.emission_energy_multiplier = .58
	# The eaves carry a narrow box gutter above the leaded lights.
	for side in [-1.,1.]:
		_porch(side)
		_shops(side)
	for z in [28.71,38.27,60.05]:
		_fanlight(z)
	_hardware(hall)
	Thresholds.new().build(self,hall)
	for key in batches:
		var unit := BoxMesh.new()
		unit.material = finishes[key]
		var parts := MultiMesh.new()
		parts.transform_format = MultiMesh.TRANSFORM_3D
		parts.mesh = unit
		parts.instance_count = batches[key].size()
		for i in parts.instance_count:
			parts.set_instance_transform(i,batches[key][i])
		var group := MultiMeshInstance3D.new()
		group.name = "Foundry_" + key
		group.multimesh = parts
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.add_child(group)

func _porch(s: float) -> void:
	var x := 14.+s*3.14
	for y in [3.22,4.12,6.52,7.22,9.27]:
		_part("iron",Vector3(x,y,33.47),Vector3(.26,.18,9.68))
		_part("gold",Vector3(x-.14*s,y,33.47),Vector3(.032,.038,9.7))
	_part("stone",Vector3(x,3.68,33.47),Vector3(.19,.82,9.64))
	_part("iron",Vector3(x,6.87,33.47),Vector3(.21,.59,9.64))
	for i in 6:
		var z := 28.66+i*1.926
		_part("iron",Vector3(x,6.24,z),Vector3(.23,6.21,.15))
		for y in [3.34,4.03,6.4,7.34,9.17]:
			_part("gold",Vector3(x,y,z),Vector3(.32,.079,.26))
		# Knee braces pick up the spring of each existing steel bow.
		_rod("iron",Vector3(x,7.48,z),Vector3(14.+s*1.32,9.62,z),.105)
		_rod("gold",Vector3(x,7.92,z),Vector3(14.+s*1.64,9.61,z),.04)
		_rod("iron",Vector3(x,8.13,z),Vector3(14.+s*3.47,9.4,z),.095)
		if i == 5: continue
		var middle := z+.963
		_part("opal",Vector3(x,5.32,middle),Vector3(.019,2.27,1.8))
		for j in range(-2,3):
			_part("iron",Vector3(x-.044*s,5.32,middle+j*.303),Vector3(.054,2.3,.035))
		for d in [-1.,1.]:
			var top := Vector3(x-.08*s,6.43,middle)
			var tip := Vector3(top.x,5.32,middle+d*.84)
			_rod("gold",top,tip,.047)
			_rod("gold",tip,Vector3(top.x,4.19,middle),.047)
			_rod("iron",Vector3(x,7.34,middle),Vector3(x,9.21,middle+d*.9),.054)
		_part("lamp",Vector3(x-.13*s,5.32,middle),Vector3(.07,.29,.29),Basis(Vector3.RIGHT,PI*.25))
		for j in range(-4,5):
			_part("gold",Vector3(x-.14*s,6.87,middle+j*.19),Vector3(.045,.32-.05*abs(j),.067))
	# T-section glazing bars. The lips lap under the steel at each bay.
	for i in range(-3,4):
		var offset := i*.875
		var y := 9.75-.029*offset*offset
		_part("iron",Vector3(14.+offset,y-.052,33.47),Vector3(.083,.041,9.62))
		_part("gold",Vector3(14.+offset,y-.078,33.47),Vector3(.029,.014,9.62))
	# Pilasters fall in the joints between the pictures.
	for z in [28.89,31.605,34.295,37.01]:
		_part("iron",Vector3(x-.08*s,1.55,z),Vector3(.15,3.1,.106))
		_part("gold",Vector3(x-.166*s,1.55,z),Vector3(.025,2.72,.032))
		for y in [.19,2.98]:
			_part("gold",Vector3(x-.083*s,y,z),Vector3(.21,.17,.16))
	# Terrazzo borders with inset lozenges, flush with the aisle.
	_part("tile",Vector3(14.+2.43*s,.004,33.6),Vector3(.35,.006,9.98))
	for offset in [-.19,.19]:
		_part("gold",Vector3(14.+(2.43+offset)*s,.005,33.6),Vector3(.022,.007,9.98))
	for i in 20:
		_part("stone",Vector3(14.+2.43*s,.009,28.85+.5*i),Vector3(.127,.006,.127),Basis(Vector3.UP,PI*.25))

func _fanlight(z: float) -> void:
	# Radiating glazing bars with a stepped brass sun at the spring line.
	var hub := Vector3(14.,4.39,z)
	_part("iron",hub,Vector3(6.43,.16,.16))
	for i in range(-6,7):
		var theta := i*PI/12.
		var ray := Vector3(sin(theta),cos(theta),0.)
		_rod("gold",hub,hub+ray*2.66,.043)
		_rod("lamp",hub,hub+ray*.57,.077)
		if i<6:
			var next := Vector3(sin(theta+PI/12.),cos(theta+PI/12.),0.)
			for radius in [1.16,2.63,2.76]:
				_rod("iron",hub+ray*radius,hub+next*radius,.074)
	for side in [-1.,1.]:
		_rod("iron",hub+Vector3(2.69*side,0,0),hub+Vector3(3.14*side,1.68,0),.11)

func _shops(s: float) -> void:
	var x := 14.+s*3.01
	# Shadow line and dentils below the upper windows, clear of shop names.
	_part("iron",Vector3(x,4.36,48.98),Vector3(.25,.094,20.82))
	for i in 105:
		_part("gold",Vector3(x-.048*s,4.267,38.69+i*.196),Vector3(.135,.105,.075))
	for i in 11:
		var z := 39.58+i*1.953
		for j in 4:
			_part("stone",Vector3(x-s*.035*j,6.57+j*.127,z),Vector3(.25+j*.076,.135,.17+j*.055))
		for d in [-1.,1.]:
			_rod("gold",Vector3(x-.14*s,6.49,z),Vector3(x-.14*s,5.83,z+d*.58),.035)
		_part("gold",Vector3(x-.16*s,6.22,z),Vector3(.06,.19,.19),Basis(Vector3.RIGHT,PI*.25))


func _hardware(hall: Node3D) -> void:
	# Recessed enamel paint chart on the solid pier beside the paired doors.
	var x := 11.18
	for y in [.13,.71,2.34]:
		_part("iron",Vector3(x,y,60.875),Vector3(1.85,.075,.085))
	for j in 5:
		_part("gold",Vector3(x+(j-2)*.435,.4,60.84),Vector3(.025,.54,.028))
	_part("iron",Vector3(x,1.34,60.835),Vector3(1.26,1.08,.075))
	_part("gold",Vector3(x,1.34,60.789),Vector3(1.2,1.02,.025))
	_part("tile",Vector3(x,1.34,60.769),Vector3(1.14,.96,.024))
	var sign := Node3D.new()
	hall.add_child(sign)
	sign.position = Vector3(x,1.67,60.74)
	sign.rotation.y = PI
	hall._caption(sign,"HOUSE ENAMELS",Vector3.ZERO,.00145)
	var shades := ["672437","c58249","e6c994","487573","244052","26332f"]
	for i in 6:
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = Color(shades[i])
		enamel.roughness = .27
		hall._trim(sign,Vector3((i%3-1)*.335,-.256-floorf(i/3.)*.289,0),Vector3(.291,.247,.018),enamel)
