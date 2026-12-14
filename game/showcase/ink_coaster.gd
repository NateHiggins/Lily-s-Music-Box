extends "res://showcase/ink_stage.gd"
## A runaway drinks mat on a brass chair tray. It only takes a bow for
## Juno's first remark. No change to the resident rig or seat reservations.
var mat: Node3D
var feet := []
var mitt: Node3D
var voice
var last_line := 0
var clock := -1.
var squaring := false
var scuff: AudioStreamPlayer3D

func install(host, service := false) -> void:
	voice=host.post.banter
	conductor=host.get_parent().orchestra
	position=Vector3(3.32,-1.828,32.224 if service else 31.658)
	rotation.y=-PI*.5
	# Tray axes run along the row and out into the aisle.
	var bracket := .068 if service else -.068
	for z in [-.106,.106]:
		_fitting(self,Vector3(bracket,-.106,z),Vector3(.072,.174,.027),Color("795133"),.58)
		_fitting(self,Vector3(bracket,-.171,z),Vector3(.093,.023,.047),Color("cf9747"),.66)
	_fitting(self,Vector3(0,-.019,0),Vector3(.288,.034,.351),Color("bc8843"),.66)
	_fitting(self,Vector3(0,-.006,0),Vector3(.274,.012,.336),Color("4c2220"),.04)
	for side in [-1.,1.]:
		_fitting(self,Vector3(0,.002,side*.155),Vector3(.262,.003,.004),Color("f1c577"),.4)
	if service:
		set_process(false)
		for z in [-.078,.078]:
			_fitting(self,Vector3(0,.002,z),Vector3(.127,.004,.124),Color("a17e52"),.07)
			_fitting(self,Vector3(0,.005,z),Vector3(.114,.002,.111),Color("ead6a6"),.0)
		return
	mat=Node3D.new()
	add_child(mat)
	_fitting(mat,Vector3.ZERO,Vector3(.14,.009,.14),Color("ead6a6"),.0)
	_fitting(mat,Vector3(0,.005,0),Vector3(.128,.002,.128),Color("701831"),.0)
	_fitting(mat,Vector3(0,.006,0),Vector3(.119,.002,.119),Color("fff0c9"),.0)
	var stamp=title(mat,"H",Vector3(0,.008,0),.061)
	stamp.rotation.x=-PI*.5
	stamp.modulate=Color("721e34")
	stamp.outline_size=0
	for s in [-1.,1.]:
		feet.append(ball(mat,.036*s,-.012,.055,.044,.022,.055,"Black"))
	mitt=arm(self,Vector3(.132,-.027,-.066),-1,.157)
	scuff=AudioStreamPlayer3D.new()
	add_child(scuff)
	scuff.stream=preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
	scuff.max_distance=3.
	scuff.volume_db=-20.
	_rest()

func _fitting(parent: Node3D, at: Vector3, size: Vector3, tint: Color, metal: float) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size=size
	var paint := StandardMaterial3D.new()
	paint.albedo_color=tint
	paint.metallic=metal
	paint.roughness=.43
	part.mesh=shape
	part.material_override=paint
	parent.add_child(part)
	part.position=at

func _rest() -> void:
	mat.position=Vector3(0,.005,0)
	mat.rotation=Vector3.ZERO
	for foot in feet: foot.hide()
	mitt.hide()
	for cue in cues: cue.call()
	clock=-1.
	squaring=false

func _process(delta: float) -> void:
	var line: int=voice._said.get("juno_kells",0)
	if line!=last_line:
		last_line=line
		if line==1 and voice.speaking=="juno_kells":
			clock=0.
	if clock<0.:return
	if not voice.active or not voice.post.active or voice.post.encore or voice.post._open_exhibit()!=null:
		_rest()
		return
	if not squaring and voice.speaking!="juno_kells":
		squaring=true
		clock=0.
		mitt.show()
	clock+=delta
	var t := floorf(clock*12.)/12.
	if not squaring:
		var progress := smoothstep(.62,1.93,t)
		var steps := sin(PI*progress*4.)
		var lift_up := smoothstep(.32,.62,t)*(1.-smoothstep(1.93,2.24,t))
		mat.position=Vector3(-.05*progress,.005+lift_up*(.022+.01*absf(steps)),.054*progress)
		mat.rotation=Vector3(.14*lift_up,.54*progress,.091*steps)
		for i in feet.size():
			feet[i].visible=lift_up>.12
			feet[i].position.z=.055+steps*(.024 if i==0 else -.024)
		return
	if t>=1.5:
		_rest()
		return
	var push := smoothstep(.42,.83,t)
	var reach := smoothstep(.0,.42,t)*(1.-smoothstep(1.,1.48,t))
	mat.position=Vector3(-.05,.005,.054).lerp(Vector3(0,.005,0),push)
	mat.rotation=Vector3(0,.54*(1.-push),0)
	for foot in feet: foot.hide()
	var palm := mat.transform*Vector3(.042,.032,-.04)
	mitt.position=Vector3(.132,-.027,-.066).lerp(palm,reach)+Vector3.UP*.087*sin(reach*PI)
	mitt.rotation=Vector3(-1.18,mat.rotation.y,-.1)
	mitt.scale=Vector3.ONE*.157*maxf(.02,reach)
	for cue in cues: cue.call()
	if clock>=.83 and clock-delta<.83:scuff.play()
