extends Node3D
## Castings live in local metres. Each act owns its callbacks and dies with its set.
var dt := 0.
var reply_key := -1
var reply_strength := 0.
var last_track := ""
var phase_offset := 0.
var conductor
var cues := []
var lead: Node3D
var age := 0.
var b := 0.
var pulse := 0.
var snap := 0.
var lift := 0.
var phrase := 0.
var busy := false
var rain := false
var wind := 0.
var weather := ""
var eye := Vector3.ZERO
var watching := Vector3.ZERO

func cast(parent: Node3D, id: String, at: Vector3, size=1., yaw:=0.) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.name=id
	pivot.position=at
	pivot.rotation.y=yaw
	pivot.scale=size if size is Vector3 else Vector3.ONE*size
	for mesh in conductor.parts.get(id,[]):
		var draw := MeshInstance3D.new()
		draw.mesh=mesh
		pivot.add_child(draw)
	return pivot

func act(id: String, at: Vector3, size=1., yaw:=0.) -> Node3D:
	return cast(self,id,at,size,yaw)

func box(parent,x,y,z,w,h,d,shade:="Black") -> Node3D:
	return cast(parent,"Case"+shade,Vector3(x,y,z),Vector3(w,h,d))

func ball(parent,x,y,z,w,h,d,shade:="Pearl") -> Node3D:
	return cast(parent,"Ball"+shade,Vector3(x,y,z),Vector3(w,h,d))

func title(parent, words, at, width):
	var label := Label3D.new()
	parent.add_child(label)
	label.font=preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	label.font_size=64
	label.text=words
	label.pixel_size=width/(64.*maxi(1,words.length())*.81)
	label.outline_size=5
	label.position=at
	return label

func face(parent,x,y,z,size:=1.,prior_cues:=0) -> Node3D:
	var pair=cast(parent,"Eyes",Vector3(x,y,z),size)
	pair.add_to_group("orison_ink_faces")
	var offset=(cues.size()+prior_cues)*.67
	var home=pair.position
	cues.append(func():
		var lid=smoothstep(.012,.102,absf(fposmod(age+offset,4.3)-.12))
		var since=(Time.get_ticks_msec()-int(pair.get_meta("visit_tap",-10000)))*.001
		if since<.62:
			lid=(.08+1.22*smoothstep(.035,.17,since))-.30*smoothstep(.18,.53,since)
		pair.scale.y=size*lerpf(.12,1.+.12*snap,lid)
		var look=parent.to_local(global_transform*eye)-home
		var attention=(1.-smoothstep(1.,4.,look.length()))*smoothstep(.1,.6,look.z)
		var glance=lerpf(.55*sin(.81*age+offset),clampf(look.x,-1.,1.),attention)
		pair.position.x=home.x+glance*.006*size)
	return pair

func bar(parent, a: Vector3, end: Vector3, width: float, shade:="Black"):
	var stick=cast(parent,"Stem"+shade,a)
	connect_ends(stick,a,end,width)
	return stick

func connect_ends(stick,a: Vector3,end: Vector3,width: float):
	var dir=end-a
	stick.position=a
	stick.basis=Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(width,maxf(.001,dir.length()),width))

func arm(parent, origin: Vector3, side: int, size:=1.,silver:=false) -> Node3D:
	var glove=cast(parent,"Mitt",origin+Vector3(side*.5,0,0)*size,size)
	# Turn the casting inside its pivot so both inked backs face the audience.
	if side<0:
		for draw in glove.get_children(): draw.scale.x=-1.
	# Solve after the hand puppeteer's cue, in the parent's local frame.
	var hose=MeshInstance3D.new()
	parent.add_child(hose)
	hose.mesh=conductor.sleeve
	if silver:hose.material_override=conductor.parts.StemGold[0].surface_get_material(0)
	hose.extra_cull_margin=.32*size
	cues.append(func():
		hose.visible=glove.visible
		if not glove.visible:return
		var wrist=glove.transform*Vector3(-side*.116,0,0)
		var span=wrist-origin
		var reach=span.length()
		if reach<.001:
			hose.visible=false
			return
		var width=size*.104*clampf(sqrt(.53*size/reach),.8,1.23)
		var frame=Basis(Quaternion(Vector3.UP,span/reach))
		var bow=frame.transposed()*Vector3(side*.065,-.164,.041)*minf(size,reach*2.)
		hose.transform=Transform3D(frame*Basis.from_scale(Vector3(width,reach,width)),origin.lerp(wrist,.5))
		hose.set_instance_shader_parameter("arc",Vector2(bow.x,bow.z)/width))
	return glove

func notes(parent,at,size:=1.,ring:=false):
	for i in 3:
		var note=cast(parent,"Hoop" if ring else "Quaver",at)
		cues.append(func():
			var u=fposmod(b*.34+i/3.,1.)
			note.visible=not busy and u>.02 and u<.98
			note.position=at+Vector3(sin(5.*u+i)*.31*u,u*1.32,0)*size
			note.rotation.z=sin(6.*u+i)*.37
			note.scale=Vector3.ONE*size*(.06+.38*sin(u*PI)))

func instrument(at: Vector3,yaw: float,size: float,kind: String):
	lead=act(kind,at,size,yaw)
	contact(lead,Vector3.ZERO,2.1,1.13)
	var case=cast(lead,"Organ",Vector3(0,.23,0))
	title(case,kind.to_upper(),Vector3(0,.125,.344),.92)
	for side in [-1,1]:
		var wheel=cast(lead,"Wheel",Vector3(.56*side,.254,.23),.51)
		if kind!="Orpheon":
			wheel.visible=false
			box(lead,.51*side,.126,0,.24,.277,.51,"Nickel")
		var bellows=cast(case,"Bellows",Vector3(.759*side,.26,0),Vector3(.19,.58,.4))
		cues.append(func():
			wheel.rotation.z=side*b*.41
			bellows.scale.y=.45+.16*side*sin(b*PI)+.06*pulse)
	var head=cast(case,"Hat",Vector3(0,1.48,.145),.77)
	# Each theatre retrofits the same player mechanism.
	match kind:
		"Aeolian":
			head.visible=false
			for side in [-1,1]:
				for j in 4:
					var feather=cast(case,"Pipe",Vector3(side*(.61+j*.058),1.01,-.04),Vector3(.69,1.31-j*.226,.69))
					feather.rotation.z=-side*(.13+j*.116)
			var turbine=cast(case,"Wheel",Vector3(0,1.73,.07),.51)
			cues.append(func():turbine.rotation.z+=dt*(1.+wind*5.))
		"Carillon":
			head.visible=false
			var crown=cast(case,"Clock",Vector3(0,1.92,.16),.77)
			var wand=bar(crown,Vector3(0,0,.078),Vector3(0,.427,.078),.036)
			cues.append(func():wand.rotation.z=-b*PI*.25)
			for i in 5:
				var bell=cast(case,"Pipe",Vector3((i-2)*.252,.748,.454),Vector3(1.25,.45,1.25))
				bell.rotation.x=PI
				cues.append(func():bell.rotation.z=.33*conductor.keys[i*3])
		"Nickel Revue":
			head.visible=false
			box(case,0,1.81,-.16,2.22,.11,.27,"Gold")
			for side in [-1,1]:
				box(case,side*1.036,1.21,-.16,.058,1.33,.076,"Pearl")
				var drum=cast(case,"DiscPearl",Vector3(.421*side,.54,.335),.39)
				cast(drum,"Wheel",Vector3(0,0,.08),.89)
				var mallet=bar(case,Vector3(.72*side,.28,.44),Vector3(.45*side,.53,.44),.047,"Nickel")
				ball(mallet,0,1.,0,2.7,.39,2.7)
				cues.append(func():mallet.rotation.z=side*(.86-.58*(pulse if side<0 else snap)+.18*lift))
			var cymbal=cast(case,"Parasol",Vector3(0,1.536,.172),.64)
			cues.append(func():cymbal.rotation.z=.16*snap)
		"Orpheon":
			var crank=cast(case,"Wheel",Vector3(0,.57,.363),.51)
			bar(crank,Vector3(.31,0,0),Vector3(.31,0,.25),.084,"Pearl")
			cues.append(func():crank.rotation.z=-b*1.571)
	var singer=cast(case,"Singer",Vector3(0,1.275,.15))
	ball(singer,0,0,0,.51,.52,.46,"Black")
	face(singer,0,.059,.196,2.7)
	var mouth=ball(singer,0,-.111,.22,.134,.07,.04)
	cues.append(func():
		var lean=.097*sin(PI*b-.32)
		singer.rotation.z=lean+.19*reply_strength
		singer.rotation.y=.11*sin(b*PI*.5)
		singer.position.y=1.275+.023*snap-.018*pulse+.09*reply_strength
		head.rotation.z=lean*1.46
		head.position.y=1.48+.08*snap
		var vowel=conductor.harmony if conductor.harmony.y>conductor.lips.y else conductor.lips
		mouth.scale.x=lerpf(mouth.scale.x,.152*vowel.x,1.-exp(-32.*dt))
		mouth.scale.y=lerpf(mouth.scale.y,.018+.11*vowel.y+.012*pulse,1.-exp(-34.*dt))
		case.scale.y=1.-.048*pulse+.042*snap)
	box(case,0,.915,.373,1.31,.19,.25)
	for j in 13:
		var x=(j-6)*.095
		var key=box(case,x,.88,.452,.083,.097,.231,"Gold")
		if j%7 in [0,1,3,4,5] and j<12: box(case,x+.045,.949,.444,.042,.054,.149)
		var pipe=cast(case,"Pipe",Vector3(x,1.045,-.185))
		var height=.55+absf(x)*1.07
		cues.append(func():
			var strike=reply_strength if j==reply_key else conductor.keys[j]
			key.position.y=.88-.074*strike
			pipe.scale=Vector3(.61,height+.24*strike,.61))
	for s in [-1,1]:
		var hand=arm(case,Vector3(.32*s,1.18,.18),-s,.54)
		hand.position=Vector3(.41*s,1.062,.426)
		cues.append(func():
			var h=conductor.hands[0 if s<0 else 1]
			if reply_key>=0 and (s<0)==(reply_key<6):h=reply_key
			var aim=(h-6)*.095+s*.161
			var glide=1.-exp(-dt*24.)
			var dx=aim-hand.position.x
			hand.position.x+=dx*glide
			var strike=reply_strength if h==reply_key else conductor.keys[h]
			var accent=maxf(0.,s*lift)
			hand.position.y=1.021-.079*strike+minf(.038,absf(dx)*.26)+.034*accent
			hand.position.z=.546
			hand.rotation.z=s*(.06+.21*strike-.19*accent)-.25*dx)
		notes(case,Vector3(s*.56,2.17,-.17),.8)

func contact(parent,at,width,depth):
	# Soft footprint for ink silhouettes. It never participates in picking.
	var spot=Decal.new()
	var ramp=Gradient.new()
	ramp.colors=PackedColorArray([Color(0,0,0,.66),Color.TRANSPARENT])
	var falloff=GradientTexture2D.new()
	falloff.gradient=ramp
	falloff.fill=GradientTexture2D.FILL_RADIAL
	falloff.fill_from=Vector2(.5,.5)
	falloff.fill_to=Vector2(1.,.5)
	falloff.width=48
	falloff.height=48
	spot.texture_albedo=falloff
	spot.size=Vector3(width,.21,depth)
	parent.add_child(spot)
	spot.position=at
	return spot

func guard(at: Vector3,extent: Vector3,yaw:=0.):
	var solid=StaticBody3D.new()
	add_child(solid)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=extent
	solid.add_child(shape)
	solid.position=at+Vector3.UP*extent.y*.5
	solid.rotation.y=yaw
	return solid

func tick(delta: float):
	dt=delta
	age+=delta
	# Keep cyclic gestures continuous through record changes and re-lock on the downbeat.
	if conductor.track!=last_track:
		phase_offset=b-conductor.beat if last_track!="" else 0.
		last_track=conductor.track
	var cycles=roundf(phase_offset/8.)*8.
	phase_offset=move_toward(phase_offset,cycles,delta*.78)
	b=conductor.beat+phase_offset
	pulse=conductor.kick
	snap=conductor.snare
	phrase=conductor.voice
	lift=sin(b*PI)
	weather=conductor.weather
	rain=conductor.raining
	wind=conductor.wind
	busy=conductor.busy
	var cam=get_viewport().get_camera_3d()
	eye=to_local(cam.global_position)
	watching=global_basis.inverse()*(-cam.global_basis.z)
	for i in range(cues.size()-1,-1,-1): cues[i].call()

func chime(parent,hz):
	var bell=preload("res://showcase/ink_band.gd").make_bell(parent,hz)
	bell.volume_db=-27.
	bell.max_distance=8.
	bell.unit_size=1.9
	if AudioServer.get_bus_index("Music")>=0:bell.bus="Music"
	return bell


func paper_singer():
	var puppet = Node3D.new()
	add_child(puppet)
	box(puppet,0,0,0,.68,.434,.055,"Black")
	box(puppet,0,0,.022,.649,.402,.04,"Pearl")
	for side in [-1,1]:
		box(puppet,.147*side,.105,.05,.354,.022,.023).rotation.z=.54*side
		ball(puppet,.139*side,-.239,.02,.184,.093,.139,"Black")
	ball(puppet,0,.014,.069,.275,.215,.06,"Black")
	face(puppet,0,.017,.117,.92)
	var hands = []
	for side in [-1,1]:
		hands.append(arm(puppet,Vector3(side*.303,0,0),side,.457))
	var sender = title(puppet,"",Vector3(0,-.153,.062),.45)
	sender.pixel_size=.00116
	sender.modulate=Color("29191b")
	sender.outline_size=0
	return {"node":puppet,"hands":hands,"sender":sender}
