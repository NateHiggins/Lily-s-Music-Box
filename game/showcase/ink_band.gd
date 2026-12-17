extends Node3D
## Harukiya's second band. All stage poses are evaluated from the master clock.
## Only the free-running jukebox needs an analyzer, isolated from speech and FX.
const STOCK := {"Black":"bakelite_black","Gold":"brass","Nickel":"nickel_plated","Pearl":"porcelain"}
const PAINT := {"Black":"211e27","Gold":"a7a397","Nickel":"797883","Pearl":"fff7e6"}
const TYPE := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const DESK := -1.72
const SEATS := [-3.8,-2.75,-1.7,-.65,.4]
var bar: Node
var parts := {}
var groups := {}
var eyes := []
var shadows := []
var sounds := []
var scores := {}
var beats := PackedFloat64Array()
var tempo := 0.
var length := 0.
var live := false
var last := -1.
var source: AudioStreamPlayer3D
var channel := &""
var send := &""
var spectrum: AudioEffectSpectrumAnalyzerInstance
var levels := Vector3.ZERO
var stools := []
# room_meshes is an undo list shared by seating and porcelain.
# Only animate a stool when its post and cushion were both detached.
var seat_ready: Array[bool] = []
var room_meshes := []
var previous := -1
var enabled := false
var crest: Node3D
var foam: Node3D
var spray := []
var wave_cues := PackedFloat64Array()
var wave_gain := 0.
var coin := MeshInstance3D.new()

func setup(owner_bar: Node) -> void:
	bar = owner_bar
	global_transform = bar.room.global_transform
	if not load_castings("res://showcase/ink_band.glb",parts): return
	_counter()
	_sunrise()
	_seating()
	_rehome_cups()
	if "juno_kells" in bar.world.visiting_patrons:
		var tray := preload("res://showcase/ink_coaster.gd").new()
		tray.name="RunawayCoaster"
		add_child(tray)
		tray.install(bar)
	source = bar.post.jukebox.pickup
	enabled = true
	rest()
	print("INK BAND ",parts.size()," parts, ",room_meshes.size()," retained room batches")

static func load_castings(path: String, stock: Dictionary) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state)!=OK:
		push_error("Ink players unavailable: "+path)
		return false
	var model := doc.generate_scene(state)
	var materials := {}
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://showcase/ink_line.gdshader")
	for k in STOCK:
		var base: StandardMaterial3D = MatLib.get_mat(STOCK[k])
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://showcase/ink_band.gdshader")
		mat.set_shader_parameter("paint", Color(PAINT[k]))
		mat.set_shader_parameter("grain",base.albedo_texture)
		mat.set_shader_parameter("relief",base.normal_texture)
		mat.set_shader_parameter("tooth",base.roughness_texture)
		mat.set_shader_parameter("repeat_scale",1./float(MatLib.SETS[STOCK[k]][3]))
		mat.next_pass = ink
		materials[k]=mat
	for draw in model.find_children("*","MeshInstance3D",true,false):
		var tag := str(draw.name).split("_")
		draw.mesh.surface_set_material(0,materials[tag[1]])
		if not stock.has(tag[0]): stock[tag[0]]=[]
		stock[tag[0]].append(draw.mesh)
	model.free()
	return true

func _piece(key: String, parent: Node3D, at:=Vector3.ZERO) -> Node3D:
	var group := Node3D.new()
	parent.add_child(group)
	group.name = key
	group.position = at
	for mesh in parts[key]:
		var draw := MeshInstance3D.new()
		draw.mesh = mesh
		draw.extra_cull_margin = .12
		group.add_child(draw)
	groups[key] = group
	return group

func _face(parent: Node3D, at: Vector3, size: float) -> void:
	var pair := _piece("Eyes",parent,at)
	eyes.append([pair,size])

func _type(parent: Node3D, at: Vector3, title: String, size: float, colour: Color) -> void:
	var label := Label3D.new()
	label.font=TYPE
	label.text=title
	label.pixel_size=size
	label.font_size=64
	label.outline_size=0
	label.modulate=colour
	parent.add_child(label)
	label.position=at

func _contact(x: float,z: float,width: float,depth: float) -> void:
	var stain := Decal.new()
	add_child(stain)
	stain.size=Vector3(width,.018,depth)
	stain.position=Vector3(x,DESK,z)
	var grad := Gradient.new()
	grad.colors=PackedColorArray([Color(0,0,0,.72),Color.TRANSPARENT])
	var map := GradientTexture2D.new()
	map.gradient=grad
	map.fill=GradientTexture2D.FILL_RADIAL
	map.fill_from=Vector2(.5,.5)
	map.fill_to=Vector2(1.,.5)
	map.use_hdr=false
	map.width=64
	map.height=64
	stain.texture_albedo=map
	shadows.append(stain)

func _counter() -> void:
	var till := _piece("Till",self,Vector3(-4.58,DESK,30.025))
	for key in ["Drawer","Flag","Keys0","Keys1","Keys2"]: _piece(key,till)
	_face(till,Vector3(0,.316,.022),1.03)
	_type(groups.Flag,Vector3(0,.39,-.046),"NO SALE",.00045,Color.FLORAL_WHITE)
	_contact(-4.58,30.025,.72,.54)
	var tall := _piece("Tall",self,Vector3(-3.79,DESK,30.09))
	var coupe := _piece("Coupe",self,Vector3(-3.553,DESK,30.09))
	_piece("Ice",tall)
	_piece("IceEcho",tall)
	_piece("Ripple",tall)
	for i in 6:_piece("Slip"+str(i),groups.Drawer)
	_piece("Cherry",coupe)
	_face(tall,Vector3(0,.121,.058),.71)
	_face(coupe,Vector3(0,.154,.08),.63)
	for x in [-3.79,-3.553]: _contact(x,30.09,.26,.21)
	var soda := _piece("Soda",self,Vector3(-2.245,DESK,30.01))
	_piece("Spout",soda,Vector3(0,.35,0))
	_piece("Note",soda,Vector3(.15,.4,0))
	_face(soda,Vector3(0,.262,.08),.8)
	_contact(-2.245,30.01,.32,.34)
	var tray := _piece("Tray",self,Vector3(-.855,DESK,30.045))
	for i in 8: _piece("Paper"+str(i),tray)
	for key in ["Coal","Vapour","Spirit"]: _piece(key,tray)
	_contact(-.855,30.045,.36,.36)
	var permit := _piece("Permit",self,Vector3(.885,DESK,29.99))
	_type(permit,Vector3(0,.355,.042),"PROHIBITION",.00044,Color.BLACK)
	var maestro := _piece("Maestro",permit,Vector3(0,0,.054))
	_piece("Baton",maestro,Vector3(.045,.139,.055))
	_face(maestro,Vector3(0,.216,.056),.61)
	_contact(.885,29.99,.5,.26)
	var pendant := _piece("Pendant",self,Vector3(-1.51,-.976,29.97))
	var motor := _piece("Motor",pendant,Vector3(0,-.17,0))
	_piece("Blades",motor)
	_face(motor,Vector3(0,-.026,.118),.84)
	for side in [-1,1]:
		var lamp := _piece("Lamp",self,Vector3(-4.97 if side<0 else 1.12,-.89,30.517))
		groups["Lamp"+str(side)] = lamp
		_face(lamp,Vector3(0,.119,.225),.72)
	_chime(till,1174.66)
	for hz in [784.,987.77,1174.66]: _chime(coupe,hz)

func _chime(parent: Node3D, hz: float) -> void:
	sounds.append(make_bell(parent,hz))

# Only the PCM is shared. Each lamp, machine and instrument still owns a
# separate spatial player, so the same note can overlap at different points.
static var _bell_samples := {}


static func _bell_wave(hz: float) -> AudioStreamWAV:
	if _bell_samples.has(hz):
		return _bell_samples[hz]
	var wav := AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var samples := PackedByteArray()
	samples.resize(15876)
	for i in 7938:
		var t := i/22050.
		var a := TAU*t*hz
		var y := (sin(a)+.32*sin(2.69*a)+.19*sin(4.17*a))*exp(-14.*t)*minf(t*600.,1.)
		samples.encode_s16(i*2,roundi(y*15800))
	wav.data=samples
	# Bound retained samples to 2 MiB even if a new instrument varies pitch.
	if _bell_samples.size() >= 128:
		_bell_samples.erase(_bell_samples.keys()[0])
	_bell_samples[hz] = wav
	return wav


static func make_bell(parent: Node3D, hz: float) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.stream=_bell_wave(hz)
	audio.volume_db=-21.
	audio.max_distance=6.
	audio.unit_size=1.4
	parent.add_child(audio)
	return audio

# Split only the visible seat and post triangles from the retained batches.
# All five collision supports, seating reservations and paths stay with the room.
func _seating() -> void:
	for x in SEATS:
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.position=Vector3(x,-2.80,30.85)
		var shoes := []
		for s in [-1,1]:
			shoes.append(_piece("Shoe",hinge,Vector3(.047*s,0,.035)))
		stools.append([hinge,shoes])
	for kind in ["chrome","vinyl_oxblood"]:
		var target := bar.room.find_child("*furnish_"+kind+"*",true,false) as MeshInstance3D
		if not target or target.mesh.get_surface_count()!=1: continue
		var a := target.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if ids.is_empty(): continue
		var split := [[],[],[],[],[],[]]
		var relative := global_transform.affine_inverse()*target.global_transform
		for j in range(0,ids.size(),3):
			var p := relative*vertices[ids[j]]
			var pick := 5
			if absf(p.z-30.85)<.21 and p.y<=-2.02 and p.y>=-2.81:
				for i in 5:
					if absf(p.x-SEATS[i])<.21:
						pick=i
						break
			split[pick].append_array([ids[j],ids[j+1],ids[j+2]])
		if split[0].is_empty(): continue
		room_meshes.append([target,target.mesh,target.visible])
		var material := target.get_active_material(0)
		# Vinyl consists entirely of the five cushions. If there is no
		# stationary remainder, the original batch would draw them twice.
		if split[5].is_empty(): target.hide()
		for i in 6:
			if split[i].is_empty():continue
			a[Mesh.ARRAY_INDEX]=PackedInt32Array(split[i])
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(0,material)
			if i==5:
				target.mesh=mesh
			else:
				var piece := MeshInstance3D.new()
				stools[i][0].add_child(piece)
				piece.name="Seat_"+kind
				piece.global_transform=target.global_transform
				piece.mesh=mesh
				piece.layers=target.layers
	for stool in stools:
		seat_ready.append(stool[0].has_node("Seat_chrome") and stool[0].has_node("Seat_vinyl_oxblood"))

# Both old banquette tops were retired by the destination layout.
# The two porcelain mugs remained in a shared batch at the old height.
# Translate only those two islands in a local copy, retaining UVs and
# material overrides. Keep the dance route empty.
func _rehome_cups() -> void:
	var target := bar.room.get_node_or_null("RetainedBarGeometry/F01_OWN_SHOP_BAR_furnish_porcelain") as MeshInstance3D
	if not target or target.mesh.get_surface_count()!=1:return
	var arrays := target.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var relative := global_transform.affine_inverse()*target.global_transform
	var inverse := relative.affine_inverse()
	var centers := [Vector3(2.45,-2.19,32.1),Vector3(2.45,-2.19,33.2)]
	var islands := [[],[]]
	for i in vertices.size():
		var point := relative*vertices[i]
		for j in 2:
			if AABB(centers[j]-Vector3(.045,.001,.041),Vector3(.116,.103,.082)).has_point(point):
				islands[j].append(i)
	if islands[0].is_empty() or islands[1].is_empty():return
	var tray := preload("res://showcase/ink_coaster.gd").new()
	tray.name="LoungeService"
	add_child(tray)
	tray.install(bar,true)
	for j in 2:
		var anchor := tray.transform*Vector3(0,.006,-.078 if j==0 else .078)
		for index in islands[j]:
			vertices[index]=inverse*(relative*vertices[index]-centers[j]+anchor)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var fixed := ArrayMesh.new()
	fixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	fixed.surface_set_material(0,target.get_active_material(0))
	room_meshes.append([target,target.mesh,target.visible])
	target.mesh=fixed

func _vacant(hinge: Node3D) -> bool:
	var at := hinge.global_position
	if bar.player.global_position.distance_to(at)<.64:return false
	for id in bar.world.visiting_patrons:
		var owner: Node = bar.world.resident_routes.get(id)
		if is_instance_valid(owner) and is_instance_valid(owner.actor) and owner.actor.global_position.distance_to(at)<.75:
			return false
	return true

func begin(session: Node) -> void:
	if not enabled:return
	_detach()
	live=true
	last=-1.
	var score = session._transport.score
	length=score.duration
	beats=session._feel.beats
	tempo=session._feel.bpm
	scores.clear()
	for key in ["kick","snare","hihat","piano","bass","voice"]:
		scores[key]=PackedFloat64Array()
	for cue in score.attacks: scores[cue.instrument].append(cue.time)
	for note in score.bass_notes: scores.bass.append(note.seconds)
	for who in ["adela_voss","lily"]:
		var end := -1.
		for cue in score.voices[who]:
			if cue.start-end>.19: scores.voice.append(cue.start)
			end=cue.end
	scores.voice.sort()
	# Choose actual downbeats after fills, including quieter acoustic arrangements.
	wave_cues.clear()
	for i in range(4,beats.size(),4):
		var at=beats[i]
		var count=0
		for drum in ["snare","hihat"]:
			count+=scores[drum].bsearch(at+.03)-scores[drum].bsearch(at-.85)
		if count>=3 or i%16==0:
			if wave_cues.is_empty() or at-wave_cues[-1]>3.8:wave_cues.append(at)

func _hit(key: String,t: float,decay: float) -> float:
	var list: PackedFloat64Array = scores[key]
	var idx := list.bsearch(t,false)-1
	var release := exp(-decay*(t-list[idx])) if idx>=0 else 0.
	var attack := smoothstep(-.065,0.,t-list[idx+1]) if idx+1<list.size() else 0.
	return maxf(release,attack)

func sample(t: float, shot: String) -> void:
	if not live:return
	var i := beats.bsearch(t,false)-1
	var beat := float(i)+(t-beats[i])/(beats[i+1]-beats[i]) if i>=0 and i+1<beats.size() and beats[i+1]>beats[i] else t*tempo/60.
	if i>=0 and i+1==beats.size(): beat=i+(t-beats[i])*tempo/60.
	var gain := smoothstep(0.,.22,t)*(1.-smoothstep(length-.46,length,t))
	_pose(t,beat,_hit("kick",t,15.),_hit("snare",t,12.),_hit("hihat",t,23.),
		_hit("bass",t,6.),_hit("piano",t,10.),_hit("voice",t,3.2),gain,shot)

func _attach() -> void:
	send=source.bus
	channel=StringName("InkPickup"+str(get_instance_id()))
	AudioServer.add_bus()
	var index := AudioServer.bus_count-1
	AudioServer.set_bus_name(index,channel)
	AudioServer.set_bus_send(index,send)
	AudioServer.add_bus_effect(index,AudioEffectSpectrumAnalyzer.new())
	source.bus=channel
	spectrum=AudioServer.get_bus_effect_instance(index,0)

func _detach() -> void:
	if channel==&"":return
	if is_instance_valid(source):source.bus=send
	var index := AudioServer.get_bus_index(channel)
	if index>0:AudioServer.remove_bus(index)
	channel=&""
	spectrum=null
	levels=Vector3.ZERO

func _process(delta: float) -> void:
	if not enabled or live:return
	if not is_instance_valid(source) or not source.playing:
		if channel!=&"":rest()
		return
	if channel==&"":_attach()
	if not spectrum:return
	var energy := Vector3.ZERO
	for i in 3:
		var band: Vector2 = [Vector2(25,140),Vector2(350,2200),Vector2(4500,11000)][i]
		energy[i]=minf(1.,spectrum.get_magnitude_for_frequency_range(band.x,band.y).length()*[22.,36.,48.][i])
	levels=energy.max(levels*exp(-10.*delta))
	var t := source.get_playback_position()
	_pose(t,t*2.,levels.x,levels.z,levels.z,levels.x,levels.y,levels.y,smoothstep(0.,.34,t),"record")

func rest() -> void:
	if not enabled:return
	live=false
	_detach()
	_pose(0.,0.,0.,0.,0.,0.,0.,0.,0.,"")
	for sound in sounds:sound.stop()
	last=-1.
	previous=-1

func _exit_tree() -> void:
	_detach()
	for saved in room_meshes:
		if is_instance_valid(saved[0]):
			saved[0].mesh=saved[1]
			saved[0].visible=saved[2]

func _spring(part: Node3D, amount: float) -> void:
	var height := 1.+amount
	var width := 1./sqrt(height)
	part.scale=Vector3(width,height,width)

func _bend(part: Node3D, curve: float) -> void:
	for draw in part.get_children():
		if draw is MeshInstance3D:draw.set_instance_shader_parameter("curl",curve)

func _pose(t: float,beat: float,kick: float,snare: float,hat: float,bass: float,piano: float,vocal: float,gain: float,shot: String) -> void:
	var step := t
	var foot := exp(-6.*absf(wrapf(beat,-.5,.5)))
	var down := posmod(roundi(beat),2)==0
	var pulse := (.15 if not down else -.18)*foot
	var wave := sin(PI*beat)
	var turn := fposmod(beat,8.)
	var focus := posmod(floori(beat/4.),3)
	var drums := gain*(1. if shot=="till" or focus==0 else .36)
	var low := gain*(1. if shot in ["smoke","dance"] or focus==1 else .42)
	var tune := gain*(1. if shot in ["toast","fizz","permit"] or focus==2 else .36)
	var g := groups
	_surf(t,beat,gain,hat)
	_spring(g.Till,drums*clampf(pulse-.10*kick+.085*snare,-.18,.15))
	g.Drawer.position.z=drums*.105*maxf(snare,foot if not down else 0.)
	var paper_tip=Vector3(.087,.102,.198)
	var spool=fposmod(beat+.32,2.)
	var feed=drums*maxf(smoothstep(.015,.095,g.Drawer.position.z),smoothstep(.03,.39,spool)-smoothstep(1.11,1.7,spool))
	var wrap=smoothstep(.41,.91,spool)-smoothstep(1.22,1.69,spool)
	for j in 6:
		var slip: Node3D=g["Slip"+str(j)]
		slip.visible=feed>.035
		slip.position=paper_tip
		slip.rotation.x=-1.48+(.32+.69*wrap)*j+.12*wave
		slip.scale.y=maxf(.01,feed)
		paper_tip+=slip.basis*Vector3(0,-.024,0)
		if j==2:
			coin.position=paper_tip+Vector3(.118*(1.-wrap),.009,.009)
			coin.rotation.x=TAU*spool
			coin.visible=feed>.19
			coin.scale=Vector3.ONE*clampf(feed*2.,.01,1.)
	for i in 3:
		g["Keys"+str(i)].position.y=drums*(.019*hat+.009*foot)*sin(step*28.+i*2.)
	var flag := smoothstep(6.86,7.12,turn)*(1.-smoothstep(7.64,7.98,turn))
	if shot=="till":
		flag=maxf(flag,smoothstep(.2,.8,t)*smoothstep(.12,.32,fposmod(beat,2.))*(1.-smoothstep(1.44,1.9,fposmod(beat,2.))))
	g.Flag.visible=gain>.05 and flag>.02
	g.Flag.position.y=-.09*(1.-flag)
	var tick := floori(beat)
	if tick!=previous and last>=0. and t>last and t-last<.25 and gain>.85:
		if posmod(tick,8)==7 and (focus==0 or shot=="till"):sounds[0].play()
		if posmod(tick,16) in [8,9,10] and (piano>.18 or shot=="toast"):
			sounds[1+posmod(tick,16)-8].play()
	previous=tick
	last=t
	var clink := tune*(.44+.56*maxf(piano,foot))
	for key in ["Tall","Coupe"]:
		var signum := 1. if key=="Tall" else -1.
		var bend := signum*clink*.99
		_bend(g[key],bend)
		_spring(g[key],tune*(pulse+.06*signum*wave))
		var bob: Node3D = g.Ice if signum>0 else g.Cherry
		var flight=pow(maxf(0.,sin(TAU*beat)),2.)
		bob.position=Vector3(.039*bend,.038*tune*flight,0.)
		if signum>0:
			g.IceEcho.position=Vector3(.039*bend,.029*tune*pow(maxf(0.,sin(TAU*beat-1.08)),2.),0.)
			var ripple=fposmod(beat+.5,1.)
			g.Ripple.position=Vector3(.039*bend,.215,0.)
			g.Ripple.scale=Vector3.ONE*(.14+.91*ripple)
			g.Ripple.visible=tune>.2 and ripple<.88
		var face: Node3D = eyes[1 if signum>0 else 2][0]
		face.position.x=bend*face.position.y*face.position.y
	var puff := maxf(vocal,piano)
	_spring(g.Soda,tune*(pulse*.56+.08*puff))
	g.Spout.rotation.z=tune*(puff*.52-.12)
	var float_up := fposmod(beat,2.)/2.
	g.Note.visible=gain>.05 and (shot=="fizz" or focus==2 or puff>.32)
	g.Note.position=Vector3(.14+.056*float_up,.432+.152*float_up,0.)
	g.Note.scale=Vector3.ONE*maxf(.01,tune*sin(PI*float_up))
	g.Note.rotation.z=-.28*wave
	var tap := exp(-6.*fposmod(beat-3.,4.))
	var tip := Vector3(.127,.056,0)
	for i in 8:
		var paper: Node3D=g["Paper"+str(i)]
		paper.position=tip
		paper.rotation.z=-.19+low*(.37*sin(.84*i+wave)+.39*tap)
		tip+=paper.transform.basis*Vector3(-.018,0,0)
	g.Coal.position=tip
	g.Vapour.position=tip
	g.Vapour.rotation.z=low*.24*wave
	g.Spirit.visible=low>.09
	g.Spirit.position=tip+Vector3(-.054*wave,.184+.021*bass,0)
	g.Spirit.rotation.z=low*.34*sin(3.*step)
	g.Spirit.scale=Vector3.ONE*maxf(.01,low*(.76+.18*bass))
	var entrance := tune*maxf(vocal,.54+.44*wave)
	g.Maestro.position.z=.054+.112*entrance
	g.Maestro.position.x=.05*entrance
	g.Baton.rotation.z=tune*(-.35+1.04*sin(6.*step)+.44*foot)
	g.Motor.position.y=-.17+gain*.018*wave
	g.Blades.rotation.y=beat*(2.4 if tempo>95. else 1.35)+wave_gain*.72
	for blade in g.Blades.get_children():
		blade.set_instance_shader_parameter("droop",gain*(.15 if tempo>95. else .42)*(.8+.2*wave))
	for side in [-1,1]:
		g["Lamp"+str(side)].rotation.z=side*gain*(.14+.112*wave+.13*vocal)
	for i in eyes.size():
		var pair: Node3D=eyes[i][0]
		var lid := smoothstep(.015,.11,absf(fposmod(step+.71*i,3.75)-.135))
		pair.visible=gain>.045
		pair.scale=Vector3(1.,lerpf(.09,1.,lid),1.)*eyes[i][1]*maxf(.01,gain)
	for stain in shadows:stain.modulate.a=.64+gain*.36*foot
	var free := []
	for i in stools.size():
		free.append(low>.01 and seat_ready[i] and _vacant(stools[i][0]))
	for i in stools.size():
		var hinge: Node3D=stools[i][0]
		var side := 1 if i%2==0 else -1
		var partner: bool = i<4 and free[i] and free[i+side]
		var lean := maxf(0.,sin(PI*.5*beat)) if partner else 0.
		hinge.rotation.z=low*(-.46*side*pow(lean,4.)+.025*wave*(1.-lean)) if free[i] else 0.
		hinge.position.y=-2.80+low*.022*bass if free[i] else -2.80
		for j in 2:
			var shoe: Node3D=stools[i][1][j]
			shoe.visible=free[i]
			shoe.position.y=low*.046*maxf(0.,wave*(1. if j else -1.))
			shoe.rotation.x=low*(-.24*absf(wave))

func _sunrise():
	var brass=CylinderMesh.new()
	brass.top_radius=.018
	brass.bottom_radius=.018
	brass.height=.006
	brass.radial_segments=24
	brass.material=parts.Drawer[-1].surface_get_material(0)
	coin.mesh=brass
	groups.Drawer.add_child(coin)
	coin.visible=false
	for tube in bar.world.find_children("EmblemWave","MeshInstance3D",true,false):
		var mount=tube.get_parent()
		if not mount.has_node("NameBand") or not mount.has_node("EmblemFoam"):continue
		crest=tube
		foam=mount.get_node("EmblemFoam")
		var glass=StandardMaterial3D.new()
		glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_color=Color("98eaff")
		glass.emission_enabled=true
		glass.emission=Color("478fff")
		glass.emission_energy_multiplier=1.45
		var bubble=SphereMesh.new()
		bubble.radius=.014
		bubble.height=.028
		bubble.radial_segments=12
		bubble.rings=6
		bubble.material=glass
		for i in 16:
			var bead=MeshInstance3D.new()
			bead.mesh=bubble
			bead.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bead)
			spray.append(bead)
		break

func _surf(t,beat,gain,hat):
	if not is_instance_valid(crest):return
	var phase=fposmod(beat*.5+1.,8.)-1.
	if live:
		var index=wave_cues.bsearch(t+.74,false)-1
		phase=t-wave_cues[index] if index>=0 else -1.
	var surge=smoothstep(-.74,0.,phase)-smoothstep(0.,.81,phase)
	wave_gain=gain*surge
	if live and is_instance_valid(bar.director):bar.director.crest=crest.get_parent()
	var shear=Basis(Vector3.RIGHT,Vector3(.117*wave_gain,1.+.085*wave_gain,.032*wave_gain),Vector3.BACK)
	crest.basis=shear
	foam.basis=shear
	var mount=crest.get_parent()
	var r=mount.get_parent().radius
	for j in spray.size():
		var bead=spray[j]
		var u=(phase-.021*j)/.89
		bead.visible=gain>.1 and u>0. and u<1.
		if not bead.visible:continue
		var arc=sin(PI*u)
		var local=Vector3(-.24+.63*u+.08*sin(j*1.82),.81-.41*u+arc*(.13+.09*cos(j)),.083+.29*arc)
		bead.global_position=mount.to_global(local*r)
		bead.scale=Vector3.ONE*(.13+arc*(.61+.24*hat+.15*sin(j*3.)))
