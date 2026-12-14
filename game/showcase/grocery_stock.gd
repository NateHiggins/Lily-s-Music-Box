extends Node3D
## Fixed furnishings use one surface per finish. Keep the original shop's
## walkable floor, counter, cooler, shop door and delivery entrance intact.
const OAK := Color("422b24")
const DARK := Color("251e1d")
const GOLD := Color("b49459")
const TIN := Color("898684")
const IVORY := Color("e9dfc5")
const RED := Color("713829")
const GREEN := Color("364638")
const BLUE := Color("314451")
const PAINT := [RED,GREEN,BLUE,IVORY,OAK,TIN]
var brushes := {}
var forms := {}
var surfaces := []

func _form(kind: String) -> Array:
	if forms.has(kind): return forms[kind]
	var primitive: PrimitiveMesh
	if kind=="tin":
		var tube := CylinderMesh.new()
		tube.radial_segments = 12
		tube.rings = 0
		tube.height = 1.
		tube.top_radius = .5
		tube.bottom_radius = .5
		primitive = tube
	elif kind=="egg":
		var egg := SphereMesh.new()
		egg.radial_segments = 10
		egg.rings = 5
		primitive = egg
	else:
		primitive = BoxMesh.new()
	forms[kind] = primitive.get_mesh_arrays()
	return forms[kind]

func piece(at: Vector3,size: Vector3,tint: Color,shape:="box",rotation:=Basis.IDENTITY,finish:=0) -> void:
	if not brushes.has(finish):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		brushes[finish] = tool
	var st: SurfaceTool = brushes[finish]
	var arrays := _form(shape)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_color(tint.srgb_to_linear())
	for j in indices:
		st.set_normal(rotation*(normals[j]/size).normalized())
		st.add_vertex(at+rotation*(vertices[j]*size))

func label(words: String,at: Vector3,yaw: float,width: float,bright:=true) -> Label3D:
	var ink := Label3D.new()
	ink.font = preload("res://assets/fonts/abrilfatface/AbrilFatface-Regular.ttf")
	ink.text = words
	ink.font_size = 60
	ink.outline_size = 0
	ink.double_sided = false
	ink.pixel_size = width/maxf(1.,ink.font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,60).x)
	ink.modulate = IVORY if bright else DARK
	ink.position = at
	ink.rotation.y = yaw
	add_child(ink)
	return ink

func _sign(side: int, z: float, words: String, size: float) -> void:
	piece(Vector3(side*1.67,2.66,z),Vector3(.08,.32,size+.14),GOLD)
	piece(Vector3(side*1.626,2.66,z),Vector3(.016,.286,size+.104),DARK)
	label(words,Vector3(side*1.613,2.66,z),-side*PI/2.,size-.09)

func _bay(side: int,z: float,index: int) -> void:
	var front := side*1.72
	var panel := side*2.055
	piece(Vector3(panel,1.89,z),Vector3(.078,1.97,1.56),DARK)
	for j in [-1.,1.]:
		piece(Vector3(side*1.88,1.96,z+j*.764),Vector3(.38,2.04,.048),OAK)
		piece(Vector3(side*1.678,2.,z+j*.764),Vector3(.03,1.97,.016),GOLD)
	for i in 5:
		var y := 1.205+i*.318
		piece(Vector3(side*1.869,y,z),Vector3(.42,.05,1.55),OAK)
		piece(Vector3(side*1.65,y,z),Vector3(.018,.018,1.51),GOLD)
		if i==4: continue
		for j in 7:
			var pick := posmod(index*5+i*3+j/4+side,6)
			var p := Vector3(front+side*.111,y+.03,z+(j-3)*.201)
			var h := .174+.023*posmod(index+j/3+i,4)
			var kind := posmod(index+i,3)
			if kind==0:
				piece(p+Vector3.UP*h*.5,Vector3(.139,h,.135),PAINT[pick],"tin")
				for lip in [.012,h-.012]:
					piece(p+Vector3.UP*lip,Vector3(.144,.017,.141),TIN,"tin")
				piece(p+Vector3(-side*.066,h*.5,0),Vector3(.017,h*.53,.076),IVORY,"egg")
			elif kind==1:
				piece(p+Vector3.UP*h*.5,Vector3(.154,h,.177),PAINT[pick])
				piece(p+Vector3(-side*.079,h*.62,0),Vector3(.009,h*.32,.153),DARK if pick==3 else IVORY)
				piece(p+Vector3(-side*.084,h*.61,0),Vector3(.004,.014,.114),GOLD)
			else:
				piece(p+Vector3.UP*.081,Vector3(.096,.16,.096),PAINT[pick],"tin")
				piece(p+Vector3.UP*.181,Vector3(.046,.082,.046),PAINT[pick],"tin")
				piece(p+Vector3.UP*.224,Vector3(.057,.025,.057),GOLD,"tin")
				piece(p+Vector3.UP*.104,Vector3(.1,.074,.1),IVORY,"tin")
	piece(Vector3(side*1.86,2.892,z),Vector3(.53,.107,1.56),OAK)
	piece(Vector3(side*1.592,2.898,z),Vector3(.029,.035,1.56),GOLD)

func _produce() -> void:
	for s in [-1.,1.]:
		var x: float = s*1.58
		piece(Vector3(x,.34,.45),Vector3(.81,.68,.56),DARK)
		for i in 5:
			piece(Vector3(x,.082+.141*i,.752),Vector3(.84,.108,.042),OAK.lightened(i*.032))
		for j in [-1,1]:
			piece(Vector3(x+j*.37,.382,.78),Vector3(.051,.75,.053),OAK)
		for i in 18:
			piece(Vector3(x+(i%5-2)*.15,.715+.12*float(i>=15),.281+(i/5%3)*.155),Vector3(.156,.153,.149),RED.lightened(.06*(i%3)) if s<0 else GREEN.lightened(.08*(i%3)),"egg")
		piece(Vector3(x,.57,.791),Vector3(.6,.164,.022),IVORY)
		label("FRESH TODAY" if s<0 else "2 FOR 3¢",Vector3(x,.567,.806),0,.51,false)
		var crate := StaticBody3D.new()
		add_child(crate)
		crate.position=Vector3(x,.345,.45)
		var shape := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size=Vector3(.84,.69,.65)
		shape.shape=block
		crate.add_child(shape)

func _tools() -> void:
	# A brass runner on the back bays with an ash library ladder.
	piece(Vector3(-1.51,2.43,-5.86),Vector3(.043,.043,4.76),GOLD,"tin",Basis(Vector3.RIGHT,PI*.5))
	for i in [-1.,1.]:
		piece(Vector3(-1.371,1.28,-6.45+i*.237),Vector3(.069,2.54,.068),OAK,"box",Basis(Vector3.BACK,.118))
		piece(Vector3(-1.516,2.464,-6.45+i*.237),Vector3(.062,.122,.122),GOLD,"tin",Basis(Vector3.FORWARD,PI*.5))
	for j in 8:
		piece(Vector3(-1.248-j*.031,.225+j*.278,-6.45),Vector3(.084,.05,.5),OAK.lightened(.1))
	# The regulator hangs on the return wall outside the phone alcove.
	piece(Vector3(-2.01,1.92,-8.63),Vector3(.142,1.52,.69),OAK)
	piece(Vector3(-1.924,1.76,-8.63),Vector3(.049,1.,.54),DARK)
	for i in 2:
		var size := .61-.058*i
		piece(Vector3(-1.895+i*.044,2.322,-8.63),Vector3(size,.065,size),GOLD if i==0 else IVORY,"tin",Basis(Vector3.FORWARD,PI*.5))
	for i in 12:
		var a := i*PI/6.
		piece(Vector3(-1.812,2.322+.223*sin(a),-8.63+.223*cos(a)),Vector3(.018,.017,.054),DARK,"box",Basis(Vector3.LEFT,a))
	piece(Vector3(-1.789,2.4,-8.59),Vector3(.018,.181,.027),DARK,"box",Basis(Vector3.RIGHT,.46))
	piece(Vector3(-1.785,2.29,-8.57),Vector3(.019,.027,.133),DARK,"box",Basis(Vector3.RIGHT,.52))
	# Shallow angled display of candy beside the existing counter scale.
	for i in 3:
		var p := Vector3(-.651,1.012,-1.62-i*.29)
		piece(p,Vector3(.378,.073,.26),OAK)
		for j in 8:
			var stick := Vector3(.047*(j%4)-.07,.134+(j/4)*.01,.08-.16*(j/4))
			piece(p+stick,Vector3(.032,.196,.032),IVORY if j%2 else DARK,"tin",Basis(Vector3.BACK,(j-3)*.063))
		piece(p+Vector3(.182,.026,0),Vector3(.023,.105,.21),IVORY)
		label(["5¢","2 FOR 3¢","5¢"][i],p+Vector3(.197,.026,0),PI*.5,.159 if i==1 else .093,false)
		var jar := MeshInstance3D.new()
		var glass := CylinderMesh.new()
		glass.top_radius=.112
		glass.bottom_radius=.122
		glass.height=.246
		var mat := StandardMaterial3D.new()
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(.84,.93,.96,.24)
		mat.roughness=.19
		jar.mesh=glass
		jar.material_override=mat
		jar.position=p+Vector3.UP*.161
		add_child(jar)
		jars.append(jar)
		piece(p+Vector3.UP*.295,Vector3(.241,.027,.241),TIN,"tin")
		piece(p+Vector3.UP*.322,Vector3(.059,.05,.059),GOLD,"egg")

var jars: Array[MeshInstance3D] = []

func setup() -> void:
	piece(Vector3(-1.709,1.081,-5.31),Vector3(.748,.048,.482),OAK)
	piece(Vector3(1.75,1.116,-4.796),Vector3(.546,.048,.358),OAK)
	for card in 3:
		label(["1¢","3¢","5¢"][card],Vector3(1.737,.385,-1.57+(card-1)*.235),-PI*.5,.039,false)
	piece(Vector3(0,.006,-5.31),Vector3(4.17,.006,10.32),IVORY,"box",Basis.IDENTITY,1)
	piece(Vector3(0,3.123,-5.31),Vector3(4.19,.016,10.35),TIN,"box",Basis.IDENTITY,2)
	for s in [-1,1]:
		piece(Vector3(s*2.046,.478,-5.34),Vector3(.084,.935,10.25),OAK,"box",Basis.IDENTITY,3)
		piece(Vector3(s*1.99,.969,-5.34),Vector3(.093,.063,10.24),GOLD)
		for i in 3:
			var z := -3.87-i*1.56
			_bay(s,z,i)
			var words := ["TEA","BISCUITS","COFFEE"] if s<0 else ["TONICS","DRY GOODS","SOUP"]
			_sign(s,z,words[i],1.365)
		for z in [-2.99,-4.59,-6.15,-7.74]:
			piece(Vector3(s*1.987,1.93,z),Vector3(.14,2.18,.136),OAK)
	# A projecting oak telephone backboard clears the shelf and ladder.
	piece(Vector3(-1.81,1.42,-7.45),Vector3(.37,.69,.41),OAK)
	piece(Vector3(-1.635,1.42,-7.45),Vector3(.024,.61,.34),GOLD)
	piece(Vector3(1.38,.39,-1.42),Vector3(.356,.78,.356),OAK,"tin")
	for h in [.065,.708,.759]:
		piece(Vector3(1.38,h,-1.42),Vector3(.412,.039,.412),GOLD,"tin")
	# Recessed counter end panels visible from floor height.
	for j in 3:
		var z := -3.335+.263*j
		piece(Vector3(-.579,.467,z),Vector3(.026,.656,.237),OAK)
		piece(Vector3(-.558,.467,z),Vector3(.02,.581,.189),DARK)
		piece(Vector3(-.544,.467,z),Vector3(.013,.538,.152),OAK)
	for y in [.087,.826]:
		piece(Vector3(-.55,y,-3.072),Vector3(.089,.046,.839),GOLD)
	_produce()
	_tools()
	for key in brushes:
		var draw := MeshInstance3D.new()
		var shader := ShaderMaterial.new()
		shader.shader=preload("res://showcase/grocery_finish.gdshader")
		shader.set_shader_parameter("finish",key)
		draw.mesh=brushes[key].commit()
		draw.material_override=shader
		draw.extra_cull_margin=.16
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)
		surfaces.append(shader)
	brushes.clear()
	forms.clear()

func sample(t: float,pressure: float,train: float) -> void:
	for i in jars.size():
		jars[i].rotation.z=train*.034*sin(t*40.+i)
	for paint in surfaces:
		paint.set_shader_parameter("clock",t)
		paint.set_shader_parameter("dream",pressure)
		paint.set_shader_parameter("train",train)
