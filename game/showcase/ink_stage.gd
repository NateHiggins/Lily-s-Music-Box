extends Node3D
## Castings live in local metres. Each act owns its callbacks and dies with its set.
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

func face(parent,x,y,z,size:=1.) -> Node3D:
	var pair=cast(parent,"Eyes",Vector3(x,y,z),size)
	var offset=cues.size()*.67
	cues.append(func():
		pair.scale.y=size*(.12 if fposmod(age+offset,4.3)<.13 else 1.+.17*snap))
	return pair

func bar(parent, a: Vector3, end: Vector3, width: float, shade:="Black"):
	var stick=cast(parent,"Stem"+shade,a)
	connect_ends(stick,a,end,width)
	return stick

func connect_ends(stick,a: Vector3,end: Vector3,width: float):
	var dir=end-a
	stick.position=a
	stick.basis=Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(width,maxf(.001,dir.length()),width))

func arm(parent, origin: Vector3, side: int, size:=1.) -> Node3D:
	var glove=cast(parent,"Mitt",origin+Vector3(side*.5,0,0)*size,size,PI if side<0 else 0.)
	var rods=[]
	for i in 5: rods.append(cast(parent,"StemNickel",origin))
	cues.append(func():
		var prev=origin
		for i in 5:
			var u=(i+1)*.2
			var end=origin.lerp(glove.position,u)+Vector3.DOWN*(u*(1.-u)*.73*size)
			connect_ends(rods[i],prev,end.lerp(prev,-.06),size*.082)
			prev=end)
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
			cues.append(func():turbine.rotation.z=age*(1.+wind*5.))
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
				cues.append(func():mallet.rotation.x=-.32+.47*(pulse if side<0 else snap))
			var cymbal=cast(case,"Parasol",Vector3(0,1.536,.172),.64)
			cues.append(func():cymbal.rotation.z=.16*snap)
		"Orpheon":
			var crank=cast(case,"Wheel",Vector3(0,.54,.339),.57)
			bar(crank,Vector3(.31,0,0),Vector3(.31,0,.25),.084,"Pearl")
			cues.append(func():crank.rotation.z=-b*1.571)
	ball(case,0,1.275,.15,.51,.52,.46,"Black")
	face(case,0,1.334,.346,2.7)
	var mouth=ball(case,0,1.164,.37,.134,.07,.04)
	cues.append(func():
		head.rotation.z=.15*sin(PI*b)
		head.position.y=1.48+.08*snap
		mouth.scale.y=.025+.115*phrase
		case.scale.y=1.-.048*pulse+.042*snap)
	for j in 13:
		var x=(j-6)*.095
		var key=box(case,x,.88,.38,.09,.068,.225,"Pearl")
		if j%7 in [0,1,3,4,5] and j<12: box(case,x+.045,.931,.326,.042,.048,.14)
		var pipe=cast(case,"Pipe",Vector3(x,1.045,-.185))
		var height=.55+absf(x)*1.07
		cues.append(func():
			var strike=conductor.keys[j]
			key.position.y=.88-.053*strike
			pipe.scale=Vector3(.61,height+.24*strike,.61))
	for s in [-1,1]:
		var hand=arm(case,Vector3(.22*s,1.23,.22),-s,.54)
		cues.append(func():
			var h=conductor.hands[0 if s<0 else 1]
			hand.position=Vector3((h-6)*.095+s*.13,1.087-.105*conductor.keys[h],.426))
		notes(case,Vector3(s*.56,2.17,-.17),.8)

func guard(at: Vector3,extent: Vector3):
	var solid=StaticBody3D.new()
	add_child(solid)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=extent
	solid.add_child(shape)
	solid.position=at+Vector3.UP*extent.y*.5

func tick(delta: float):
	age+=delta
	b=conductor.beat
	pulse=conductor.kick
	snap=conductor.snare
	phrase=conductor.voice
	lift=sin(b*PI)
	weather=conductor.weather
	rain="rain" in weather or "storm" in weather
	wind=conductor.wind
	busy=conductor.busy
	var cam=get_viewport().get_camera_3d()
	eye=to_local(cam.global_position)
	watching=global_basis.inverse()*(-cam.global_basis.z)
	for i in range(cues.size()-1,-1,-1): cues[i].call()
