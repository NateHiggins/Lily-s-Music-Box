extends Node3D
## The 5-cent local. World shell and public stair share the same forward
## axis (-Z). Only the little passengers have a route past the turnstiles.
const FONT = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BELL = preload("res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg")
const AIR = preload("res://assets/audio/freesound/processed/cellular/cellular_relay_hiss.ogg")
const CLICK = preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
const PAINT = ["0c0b13","353443","857f85","d3cfc4","fff8e4"]
var entrance = Node3D.new()
var station: Node3D
var train: Node3D
var road
var inside = false
var age = 0.
var plates = {}
var dies = {}
var doors = []
var faces = []
var rods = []
var riders = []
var street_rider
var signal_lamp
var mask = 0
var last_click = -1
var wheels = []
var hands = []
var liveries = [[],[]]
var moustache = []
var last_run = -1
var dial
var exit_ready = false
var refused = 0.
var flag
const Device = preload("res://showcase/input_device.gd")

func pivot(parent,at=Vector3.ZERO):
	var n = Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

# Treat the ironwork as printing plates. One draw per shape, ink and moving part.
func stamp(parent,kind,at,size,tone,rot=Vector3.ZERO):
	var k = kind*10+tone
	if not dies.has(k):
		var mesh
		match kind:
			0: mesh = BoxMesh.new()
			1:
				mesh = SphereMesh.new()
				mesh.radial_segments = 20
				mesh.rings = 10
			2:
				mesh = CylinderMesh.new()
				mesh.height = 1.
				mesh.radial_segments = 20
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://showcase/local_paint.gdshader")
		mat.set_shader_parameter("paint", Color(PAINT[tone]))
		mesh.material = mat
		dies[k] = mesh
	if not plates.has(parent): plates[parent] = {}
	if not plates[parent].has(k): plates[parent][k] = []
	plates[parent][k].append(Transform3D(Basis.from_euler(rot).scaled_local(size),at))

func print_plates():
	for parent in plates:
		for k in plates[parent]:
			var batch = MultiMeshInstance3D.new()
			var m = MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.mesh = dies[k]
			var transforms = plates[parent][k]
			m.instance_count = transforms.size()
			for i in transforms.size(): m.set_instance_transform(i,transforms[i])
			batch.multimesh = m
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(batch)
	plates.clear()

func box(p,x,y,z,w,h,d,c,rot=Vector3.ZERO):
	stamp(p,0,Vector3(x,y,z),Vector3(w,h,d),c,rot)

func egg(p,x,y,z,w,h,d,c):
	stamp(p,1,Vector3(x,y,z),Vector3(w,h,d),c)

func pipe(p,a,b,r,c=0):
	var dir = b-a
	stamp(p,2,(a+b)*.5,Vector3(r,dir.length(),r),c,Basis(Quaternion(Vector3.UP,dir.normalized())).get_euler())

func signboard(p,words,x,y,z,size,angle=0.):
	var l = Label3D.new()
	p.add_child(l)
	l.font = FONT
	l.text = words
	l.font_size = 96
	l.outline_size = 12
	l.pixel_size = size/96.
	l.modulate = Color(PAINT[4])
	l.position = Vector3(x,y,z)
	l.rotation.y = angle

func solid(p,at,size,tilt=0.):
	var body = StaticBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	p.add_child(body)
	body.position = at
	body.rotation.x = tilt

func post(p,x,y,z,h):
	pipe(p,Vector3(x,y,z),Vector3(x,y+h,z),.113)
	for band in [0.,.14,h-.16,h-.05]:
		pipe(p,Vector3(x,y+band,z),Vector3(x,y+band+.05,z),.19,2)
	egg(p,x,y+h+.12,z,.28,.32,.28,4)

func kiosk():
	var p = entrance
	for s in [-1,1]:
		var x = s*1.28
		box(p,x,1.21,0,.13,2.42,1.78,0)
		solid(p,Vector3(x,1.25,0),Vector3(.16,2.5,1.8))
		for j in 6:
			box(p,x,1.48,-.71+j*.283,.154,1.3,.24,3)
			box(p,x,.42,-.71+j*.283,.154,.53,.19,1)
		for z in [-.84,.84]:
			post(p,x,0,z,2.48)
		for i in 8:
			var a = i*PI/16.
			pipe(p,Vector3(x,2.22,.89),Vector3(x-s*.65*cos(a),2.22+.47*sin(a),.89),.043,2)
		for j in 3:
			box(p,x-s*(.09+j*.08),2.55+j*.12,0,.25,.125,2.04,1+j)
		egg(p,x,2.98,.86,.42,.52,.42,0)
		egg(p,x,2.99,.88,.39,.44,.43,4)
	box(p,0,2.5,0,2.99,.19,2.12,0)
	box(p,0,2.62,0,2.87,.07,2.06,3)
	box(p,0,2.9,1.02,2.23,.64,.13,0)
	for y in [2.65,3.16]: box(p,0,y,1.09,2.14,.024,.02,4)
	signboard(p,"SUBWAY",0,2.9,1.101,.34)
	box(p,0,1.26,-.87,2.52,2.52,.1,0)
	solid(p,Vector3(0,1.3,-.87),Vector3(2.56,2.6,.15))
	for i in 10:
		box(p,0,.12+i*.072,-.8,2.15-i*.115,.028,.024,2)
	signboard(p,"TOON TOWN",0,1.84,-.78,.22)
	signboard(p,"LOCAL    •    5¢",0,1.49,-.78,.16)
	for s in [-1,1]:
		pipe(p,Vector3(s*.94,1.1,.83),Vector3(s*.66,.68,-.74),.061,3)
	street_rider = porter(p)

func porter(p):
	# A walking ticket, with a punched corner and accordion legs.
	var body = pivot(p)
	for i in 2:
		box(body,0,.68,0,.56-i*.045,.69-i*.045,.14+i*.01,4*i)
	for s in [-1,1]:
		egg(body,s*.083,.75,.084,.094,.19,.055,0)
		egg(body,s*.078,.79,.112,.026,.044,.015,4)
		pipe(body,Vector3(s*.24,.62,0),Vector3(s*.405,.45,.065),.052)
		egg(body,s*.405,.45,.065,.16,.16,.16,4)
		var foot = pivot(body,Vector3(s*.13,.36,0))
		pipe(foot,Vector3.ZERO,Vector3(0,-.27,0),.075)
		egg(foot,0,-.28,.038,.205,.15,.3,0)
		hands.append([foot,s,body])
	for j in 8:
		egg(body,-.21+.06*j,.54,.076,.029,.029,.014,0)
	egg(body,.207,.94,.077,.085,.085,.02,0)
	egg(body,0,.645,.092,.13,.073,.11,0)
	box(body,0,1.04,0,.58,.075,.3,0)
	egg(body,0,1.093,-.035,.45,.17,.28,1)
	return body

func platform():
	var p = station
	# From the street landing to the mezzanine, a 24-riser flight.
	box(p,0,4.1,14.6,3.4,.2,3.2,1)
	solid(p,Vector3(0,4.1,14.6),Vector3(3.4,.2,3.2))
	solid(p,Vector3(0,5.7,16.15),Vector3(3.6,3.6,.15))
	box(p,0,5.7,16.15,3.6,3.6,.15,0)
	signboard(p,"↑   STREET",0,5.96,16.,.34,PI)
	box(p,0,6.,5.09,3.65,2.62,.2,1)
	box(p,0,7.18,10.4,3.65,.22,11.7,1)
	for i in 24:
		var y = (i+1)*.175
		var z = 5.+(i+.5)/3.
		box(p,0,y-.089,z,3.46,.178,.34,1)
		box(p,0,y-.022,z-.01,3.46,.044,.33,3)
		box(p,0,y-.013,z+.13,3.46,.026,.048,4)
	var slope = -atan(4.2/8.)
	solid(p,Vector3(0,2.1,9.)+Basis(Vector3.RIGHT,slope)*Vector3(0,-.033,0),Vector3(3.42,.22,Vector2(8,4.2).length()),slope)
	for s in [-1,1]:
		var x = s*1.74
		box(p,x,3.5,10.6,.18,7.4,11.3,1)
		solid(p,Vector3(x,3.5,10.6),Vector3(.18,7.4,11.3))
		for j in 17:
			var h = j*.41
			for k in 15:
				var z = 5.44+.75*k-(j%2)*.375
				if h < (z-5.)*.525-.4 or z<5.35: continue
				box(p,x-s*.1,h+.21,z,.04,.387,.724,2 if j%7==0 else 3)
		pipe(p,Vector3(s*1.44,.91,5.),Vector3(s*1.44,5.11,13.),.082)
		for i in 5:
			post(p,s*1.44,i*1.05,5.+2.*i,.92)
	for j in 4:
		var z = 6.+2.45*j
		for side in [-1,1]:
			pipe(p,Vector3(side*1.62,3.26+j*1.15,z),Vector3(side*1.25,3.26+j*1.15,z),.048)
			egg(p,side*1.25,3.26+j*1.15,z,.52,.22,.52,0)
			egg(p,side*1.25,3.18+j*1.15,z,.31,.28,.31,4)
	# Mosaic wainscot, riveted girders, station cartouches and cable runs.
	box(p,0,-.14,1.12,27,.25,7.8,0)
	solid(p,Vector3(0,-.105,1.12),Vector3(27,.21,7.8))
	for i in 54:
		for j in 15:
			box(p,i*.5-13.25,-.025,4.75-j*.5,.493,.05,.493,3 if (i+j)%2 else 2)
	box(p,0,-.02,-2.61,27,.04,.32,4)
	box(p,0,5.04,-2.,27,.3,14.,1)
	box(p,0,2.,-7.07,27,7.,.2,1)
	box(p,0,-1.19,-4.94,78,.18,4.5,0)
	for z in [-5.6,-4.16]:
		box(p,0,-.98,z,78,.14,.094,3)
	for j in 100:
		box(p,-35.+j*.7,-1.06,-4.94,.25,.1,3.3,1)
	for s in [-1,1]:
		box(p,s*7.65,2.5,5.09,11.75,5.3,.19,1)
		solid(p,Vector3(s*7.65,2.5,5.09),Vector3(11.75,6.,.19))
		box(p,s*13.5,2.,1.16,.15,6.,7.72,1)
		solid(p,Vector3(s*13.5,2.,1.16),Vector3(.2,7.,7.72))
		box(p,s*13.5,1.9,-4.89,.18,6.6,4.4,0)
		for j in 12:
			for k in 17:
				box(p,s*(2.08+.69*k),j*.4+.2,4.977,.677,.387,.035,3 if j%8 else 2)
		for y in [1.1,1.2,3.21,3.73]:
			box(p,s*7.65,y,4.94,11.72,.055,.036,0)
		box(p,s*7.65,2.43,4.9,4.95,.94,.09,0)
		signboard(p,"ORISON",s*7.65,2.43,4.838,.56,PI)
		for z in [-6.78,-6.61,-6.44]:
			pipe(p,Vector3(s*13.,3.89,z),Vector3(0,3.89,z),.13)
	for i in 7:
		var x = (i-3)*4.
		box(p,x,4.67,-1.,.27,.4,12.,0)
		box(p,x,4.5,-1.,.42,.06,12.,2)
		for z in [-2.,2.7]:
			pipe(p,Vector3(x,4.49,z),Vector3(x,3.82,z),.045)
			egg(p,x,3.81,z,.82,.28,.82,0)
			egg(p,x,3.69,z,.45,.39,.45,4)
		if i in [3,5]: continue
		box(p,x,2.25,-1.32,.24,4.5,.32,1)
		for s in [-1,1]:
			box(p,x,2.25,-1.32+s*.165,.41,4.5,.048,0)
			pipe(p,Vector3(x,3.59,-1.3),Vector3(x+s*.99,4.48,-1.3),.134)
			for j in 12: egg(p,x+s*.144,.22+.355*j,-1.121,.044,.044,.03,3)
		for y in [.1,.32,3.85,4.34]: box(p,x,y,-1.32,.49,.13,.49,2)
	# The full-height wicket spans the public platform, including the turnstiles.
	solid(p,Vector3(0,2.5,.48),Vector3(27.,5.,.21))
	for s in [-1,1]:
		for j in 44:
			var x = s*(1.86+j*.267)
			pipe(p,Vector3(x,0,.48),Vector3(x,1.02,.48),.05)
			egg(p,x,1.02,.48,.094,.14,.094,1)
		for y in [.19,.83,.946]:
			box(p,s*7.65,y,.48,11.7,.083,.083,0)
		for x in [2.,5.,8.,11.]: post(p,x*s,0,.48,1.08)
	for i in [-1,0,1]:
		box(p,i*1.68,.49,.48,.28,.98,.53,0)
		box(p,i*1.68,.94,.48,.32,.065,.57,3)
		if i!=0: post(p,i*1.68,0,.48,1.23)
		else:
			box(p,0,1.045,.48,.28,.143,.27,1)
			box(p,0,1.049,.619,.18,.024,.02,0)
	for s in [-1,1]:
		var rot = pivot(p,Vector3(s*1.63,.86,.48))
		rods.append(rot)
		for i in 3:
			var a = i*TAU/3.
			pipe(rot,Vector3.ZERO,Vector3(-s*1.49,.36*sin(a),.36*cos(a)),.079,1)
	box(p,0,3.09,.48,5.14,.98,.19,0)
	for x in [-2.29,2.29]: pipe(p,Vector3(x,3.5,.48),Vector3(x,4.94,.48),.043)
	signboard(p,"TOON TOWN",0,3.24,.587,.427)
	signboard(p,"PASS HOLDERS ONLY",0,2.85,.587,.192)
	signal_lamp = pivot(p,Vector3(0,1.042,.63))
	egg(signal_lamp,.113,0,0,.028,.028,.028,4)
	flag = pivot(p,Vector3(0,1.05,.57))
	box(flag,0,0,-.055,.048,.62,.046,1)
	box(flag,0,.32,0,.488,.18,.045,0)
	signboard(flag,"NO PASS",0,.32,.028,.078)
	flag.hide()
	# High-backed slat benches.
	for s in [-1,1]:
		for x in [4.,10.]:
			solid(p,Vector3(s*x,.46,4.41),Vector3(2.73,.92,.85))
			for j in 5:
				box(p,s*x,.48,4.08+j*.14,2.69,.088,.121,1)
				box(p,s*x,.62+j*.132,4.76,2.69,.108,.08,1)
			for dx in [-1.15,1.15]:
				for z in [4.15,4.7]:box(p,s*x+dx,.36,z,.078,.72,.103,0)
				box(p,s*x+dx,.74,4.43,.108,.085,.76,0)
	# Double-faced railway clock.
	pipe(p,Vector3(-3,4.92,1.2),Vector3(-3,3.28,1.2),.069)
	for i in 2:pipe(p,Vector3(-3,3.,1.),Vector3(-3,3.,1.31+i*.018),1.01-.13*i,4*i)
	for i in 12:
		var a = i*TAU/12.
		box(p,-3+.37*sin(a),3.+.37*cos(a),1.34,.029,.095,.02,0,Vector3(0,0,-a))
	dial = pivot(p,Vector3(-3,3.,1.36))
	box(dial,0,.135,0,.035,.34,.03,0)
	box(p,-3.1,3.,1.35,.26,.054,.02,0)
	for s in [-1,1]:
		var porter_body = porter(p)
		riders.append(porter_body)

func coach(index):
	var p = pivot(train,Vector3(-9.85*index,0,0))
	var commuter = pivot(p)
	liveries[0].append(commuter)
	box(p,0,-.18,0,9.59,.36,2.72,0)
	box(p,0,2.83,0,9.65,.21,2.84,0)
	# The barrel roof and raised lantern run the whole length.
	egg(p,0,2.93,0,10.22,.81,2.91,1)
	box(p,0,3.24,0,8.9,.36,1.56,0)
	box(p,0,3.46,0,9.09,.11,1.72,2)
	for s in [-1,1]:
		for j in 16:
			box(p,j*.54-4.05,3.28,s*.789,.45,.18,.023,3)
		var z = s*1.35
		for x in [-4.12,0.,4.12]:
			var length = 5.24 if x==0. else 1.32
			box(p,x,1.4,z,length,2.8,.106,1)
			for y in [.17,1.14,2.55,2.72]:
				box(p,x,y,z*1.05,length,.041,.047,3)
			for j in int(length/.166):
				egg(p,x-length*.5+.08+j*.166,.245,z*1.06,.036,.036,.03,3)
		for j in 6:
			var x = (j-2.5)*.86
			box(p,x,1.87,s*1.413,.803,1.225,.056,0)
			box(p,x,1.87,s*1.45,.683,1.094,.036,3)
			box(p,x,2.25,s*1.48,.75,.067,.045,0)
			box(p,x,.637,s*1.411,.77,.661,.051,0)
			box(p,x,.637,s*1.446,.71,.58,.029,1)
			if (index+j)%3!=0:
				var stature = [0.,.089,-.103,.042][(index+j)%4]
				var crown = 1.78+stature
				egg(commuter,x,1.42,s*1.499,.59,.27,.04,0)
				box(commuter,x,1.55,s*1.494,.124,.34,.04,0)
				egg(commuter,x,crown,s*1.499,.425-stature,.53,.043,0)
				for a in [-1,1]:
					if (index+j)%4==1: egg(commuter,x+a*.157,crown+.19,s*1.502,.102,.195,.042,0)
					if (index+j)%4==2: egg(commuter,x+a*.225,crown,s*1.502,.13,.156,.042,0)
					egg(commuter,x+a*.078,crown+.03,s*1.529,.098,.175,.019,4)
					egg(commuter,x+a*.088,crown+.01,s*1.542,.054,.082,.011,0)
		for x in [-3.04,3.04]:
			var leaf = pivot(p,Vector3(x,0,z))
			doors.append([leaf,x])
			box(leaf,0,1.37,0,.87,2.71,.076,2)
			box(leaf,0,1.83,s*.05,.626,1.14,.048,0)
			box(leaf,0,1.83,s*.081,.52,1.,.042,3)
			box(leaf,.27,.99,s*.084,.064,.24,.052,0)
			box(p,x,.046,z,.91,.077,.44,3)
			for y in [.93,1.84]:
				box(p,x,y,s*.51,.84,.075,.064,4)
		box(p,s*4.67,1.38,0,.18,2.74,2.72,1)
		for y in [.35,.96,2.44]:
			box(p,s*4.78,y,0,.089,.064,2.69,3)
		for x in [-3.68,-2.26,2.26,3.68]:
			var hub = pivot(p,Vector3(x,-.574,s*1.022))
			wheels.append(hub)
			pipe(hub,Vector3.ZERO,Vector3(0,0,s*.19),.88)
			pipe(hub,Vector3.ZERO,Vector3(0,0,s*.23),.68,2)
			pipe(hub,Vector3.ZERO,Vector3(0,0,s*.25),.34)
			egg(hub,0,.254,s*.255,.09,.09,.042,0)
		for x in [-3.,3.]:
			box(p,x,-.449,s*1.33,2.48,.166,.102,1)
			for j in 4: box(p,x,-.51-.064*j,s*1.344,.83-j*.08,.039,.119,2)
	# The same running gear takes a different body on the mail run.
	var parcel = pivot(p)
	liveries[1].append(parcel)
	for s in [-1,1]:
		for j in 5:
			box(parcel,0,.41+j*.139,s*1.51,5.11,.117,.063,3 if j%2 else 2)
		for x in [-1.93,1.93]:
			box(parcel,x,.69,s*1.56,.89,.55,.04,4)
			for side in [-1,1]:
				pipe(parcel,Vector3(x+side*.43,.945,s*1.59),Vector3(x,.637,s*1.59),.034)
		for j in 6:
			# Protective grilles above the letter slots.
			box(parcel,0,1.437+j*.136,s*1.58,5.12,.039,.043,1)
			var parcel_x = (j-2.5)*.86
			box(parcel,parcel_x,1.74,s*1.52,.52,.59,.042,2)
			box(parcel,parcel_x,1.74,s*1.55,.057,.59,.022,0)
			box(parcel,parcel_x,1.74,s*1.55,.52,.057,.022,0)
		for x in [-3.,0.,3.]:
			egg(parcel,x,3.51,0,.72,.29,.78,0)
	box(parcel,0,.66,1.582,1.84,.469,.044,0)
	signboard(parcel,"U.S. MAIL",0,.66,1.61,.211)
	# Side medallion and headboard.
	box(commuter,0,.66,1.495,1.74,.58,.061,0)
	signboard(commuter,"LOCAL   "+str(314+index),0,.66,1.54,.167)
	if index==1: return
	var head = pivot(p,Vector3(4.83,0,0))
	head.rotation.y = PI*.5
	if index==0: cab = head
	# Turn the second face to the platform at the rear observation window.
	if index==2:
		head.position = Vector3(4.12,0,1.531)
		head.rotation.y = 0.
		head.scale = Vector3(.5,.66,.54)
		head.position.y = .52
	egg(head,0,1.39,0,2.46,2.32,.33,0)
	egg(head,0,1.39,.044,2.37,2.22,.34,3)
	var eyes = pivot(head,Vector3(0,1.74,.179))
	for s in [-1,1]:
		egg(eyes,s*.41,0,0,.893,1.17,.25,0)
		egg(eyes,s*.41,0,.028,.816,1.08,.27,4)
		var iris = pivot(eyes,Vector3(s*.41,0,.176))
		egg(iris,0,0,0,.359,.675,.121,0)
		egg(iris,-.068,.141,.065,.124,.168,.035,4)
		faces.append([eyes,iris,s,index])
		pipe(head,Vector3(.23*s,2.29,.18),Vector3(.83*s,2.41,.18),.092)
		egg(head,s*1.098,.65,.066,.41,.41,.248,0)
		egg(head,s*1.098,.65,.139,.321,.321,.24,4)
	var mouth = pivot(head,Vector3(0,.894,.194))
	egg(mouth,0,0,0,1.49,.714,.175,0)
	for j in 8:
		var x = (j-3.5)*.153
		egg(mouth,x,.056+x*x*.38,.094,.148,.258,.066,4)
	egg(head,0,1.245,.314,.6,.38,.423,0)
	egg(head,-.109,1.321,.492,.145,.06,.052,4)
	heads.append(mouth)
	if index==0:
		# Rubber vestibule folds follow the cab as it leans off the chassis.
		for j in 7:
			var ring = pivot(p)
			egg(ring,0,1.41,0,2.17+.12*(j%2),2.24+.12*(j%2),.67,j%2)
			bellows.append(ring)
		var badge = pivot(head)
		egg(badge,0,2.696,.025,.55,.55,.28,0)
		liveries[0].append(badge)
		signboard(badge,"5",0,2.73,.16,.36)
		var inspector = pivot(head)
		liveries[1].append(inspector)
		egg(inspector,0,2.63,.11,2.53,.61,.45,0)
		egg(inspector,0,2.47,.266,2.36,.146,.56,1)
		signboard(inspector,"MAIL",0,2.69,.37,.25)
		for side in [-1,1]:
			var curl = pivot(inspector,Vector3(side*.075,1.171,.413))
			moustache.append(curl)
			egg(curl,side*.346,0,0,.794,.245,.197,0)
			egg(curl,side*.69,.066,0,.172,.216,.168,0)
		for j in 24:
			var a = TAU*j/24.
			var b = TAU*(j+1)/24.
			pipe(inspector,Vector3(.41+.43*cos(a),1.74+.43*sin(a),.43),Vector3(.41+.43*cos(b),1.74+.43*sin(b),.43),.043)
		for j in 8:
			egg(inspector,.838+.056*sin(j*.42),1.72-.09*j,.41,.055,.057,.054,1)

var heads = []
var cab
var bellows = []
func sound(stream,at,pitch,db):
	var fx = AudioStreamPlayer3D.new()
	station.add_child(fx)
	fx.stream = stream
	fx.position = at
	fx.pitch_scale = pitch
	fx.volume_db = db
	fx.max_distance = 32.
	fx.finished.connect(fx.queue_free)
	fx.play()

func open_turn(t):
	return smoothstep(6.48,8.62,t)*(1.-smoothstep(17.8,19.7,t))

func at_reader():
	if not inside:return false
	var spot = station.to_local(road.player.global_position)
	return absf(spot.x)<1.68 and spot.z<2.26 and road.player.global_basis.z.z>.35

func check_pass(event):
	if not at_reader() or not event.is_pressed() or event.is_echo() or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		return false
	if not (Device.is_use(event) or event.is_action_pressed("interact") or
			(event is InputEventKey and event.physical_keycode==KEY_E) or
			(event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)):
		return false
	if refused<=0.:
		refused = 1.76
		sound(CLICK,Vector3(0,1.,.48),.62,1.)
	return true

func service(delta):
	refused = maxf(0.,refused-delta)
	flag.visible = refused>0.
	if flag.visible:
		var up = smoothstep(0.,.19,1.76-refused)*smoothstep(0.,.22,refused)
		flag.position.y = .77+.34*up
		flag.rotation.z = sin(refused*33.)*.11*up

	var run = floori(age/28.)%2
	if run!=last_run:
		for i in 2:
			for part in liveries[i]:part.visible = i==run
		last_run = run
	var t = fposmod(age,28.)
	for i in moustache.size():
		moustache[i].rotation.z = (.11*sin(4.*t)+.27*open_turn(t))*(2*i-1)
	# Brake to a stop, exchange passengers, double-bell, accelerate away.
	var x = 1.31 - 43.*pow(maxf(0.,1.-t/7.),2.) + 48.*pow(maxf(0.,(t-19.)/8.),2.)
	train.position = Vector3(x,0,-4.92)
	cab.rotation.y = PI*.5 - open_turn(t)*1.23
	cab.position.z = open_turn(t)*1.57
	cab.position.x = 4.98+open_turn(t)*.96
	for j in bellows.size():
		var f = (j+1.)/8.
		var ring = bellows[j]
		ring.position = Vector3(4.28,0,0).lerp(cab.position-cab.basis.z*.25,f)
		ring.rotation.y = lerpf(PI*.5,cab.rotation.y,f)
	for wheel in wheels: wheel.rotation.z = -x/.44
	var open = smoothstep(7.2,8.1,t)*(1.-smoothstep(17.4,18.31,t))
	for row in doors:
		row[0].position.x = row[1] - signf(row[1])*.95*open
	for row in faces:
		var blink = absf(fposmod(t+row[3]*.72,3.64)-.16)
		row[0].scale.y = .055+.945*smoothstep(.025,.131,blink)
		row[1].position.x = row[2]*.41-.147+.051*sin(t*1.61)
		row[1].position.y = .054*cos(1.58*t)
	for mouth in heads:
		mouth.scale.y = .69+.23*cos(t*5.)+.36*open
		mouth.scale.x = 1. if run==0 else .56+.145*sin(6.*t)
	dial.rotation.z = -TAU*floor(age)/60.
	signal_lamp.visible = open<.95 or fmod(t,.48)<.29
	for cue in [6.85,7.32,16.8,17.12,18.95]:
		if t >= cue and t-delta < cue:
			sound(AIR if cue==7.32 or cue==18.95 else BELL,Vector3(1,1,-3),.81 if cue<17. else 1.18,-5.)
	var beat = floori(x*1.25)
	if beat!=last_click and x> -15. and x<25.:
		last_click = beat
		sound(CLICK,Vector3(clampf(x,-8.,8.),0,-4.),.56 if beat%2 else .8,-7.)
	for i in 2:
		var u = clampf((t-8.24-i*.84)/7.74,0.,1.)
		if i==1: u = 1.-u
		var body = riders[i]
		body.visible = u>.001 and u<.999
		var s = 1.-2.*i
		body.position = Vector3(s*.78+(1.-smoothstep(.069,.22,u))*(1.31+s*2.98),.08*absf(sin(age*9.)),lerpf(-4.1,5.,minf(1.,u*2.02)))
		if u>.495:
			body.position.z = 5.+(u-.495)*18.
			body.position.y += minf(4.2,(body.position.z-5.)*.525)
		body.rotation.y = PI*i
		rods[1-i].rotation.x = s*TAU/3.*smoothstep(.177,.319,u)

# Older packaged imports still carry the rotated stair in the arcade meshes.
# Newer imports have already retired it. Never edit the shared mesh or V1 cell.
static func clear_gateway(world):
	var gateway = world.get_node_or_null("VantryArcade/gateway")
	if not gateway: return
	var removed = 0
	for draw in gateway.find_children("*proxy_gateway_*","MeshInstance3D",true,false):
		var old = draw.mesh
		if not old is ArrayMesh or old.get_surface_count()!=1: continue
		var arrays = old.surface_get_arrays(0)
		var v = arrays[Mesh.ARRAY_VERTEX]
		var ids = arrays[Mesh.ARRAY_INDEX]
		if ids==null: ids = PackedInt32Array(range(v.size()))
		var keep = PackedInt32Array()
		var frame = world.bar_region.global_transform.affine_inverse()*draw.global_transform
		for i in range(0,ids.size(),3):
			var within = true
			for j in 3:
				var q = frame*v[ids[i+j]]
				if q.z<24.93 or q.z>26.66 or q.x<-.31 or q.x>5.31 or q.y>3.73 or q.y< -1.36:
					within = false
					break
			if not within:keep.append_array(ids.slice(i,i+3))
		if keep.size()==ids.size(): continue
		removed += (ids.size()-keep.size())/3
		if keep.is_empty():
			draw.get_parent().remove_child(draw)
			draw.queue_free()
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		var replacement = ArrayMesh.new()
		replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		replacement.surface_set_material(0,old.surface_get_material(0))
		var finish = draw.get_surface_override_material(0)
		draw.mesh = replacement
		if finish:draw.set_surface_override_material(0,finish)
		for hit in draw.find_children("*","CollisionShape3D",true,false):
			hit.shape = replacement.create_trimesh_shape()
	print("LOCAL retired kiosk triangles ",removed)

func install(host):
	road = host
	name = "InkLocal"
	host.add_child(self)
	add_child(entrance)
	entrance.global_transform = host.bar.global_transform*Transform3D(Basis.IDENTITY,Vector3(-6.5,.005,12.04))
	kiosk()
	print_plates()

func build():
	station = Node3D.new()
	train = Node3D.new()
	add_child(station)
	station.position = Vector3(0,-168,0)
	platform()
	station.add_child(train)
	for i in 3: coach(i)
	print_plates()

func _process(delta):
	if not road or road.phase!=3: return
	age += delta
	var t = fposmod(age,28.)
	var u = clampf((t-12.12)*.27,0.,1.)
	var a = smoothstep(0.,.44,u)
	street_rider.position = Vector3(lerpf(.74,-2.56,smoothstep(.36,1.,u)),.079*absf(sin(age*9.)),lerpf(-.59,1.83,a))
	street_rider.rotation.y = -PI*.5*smoothstep(.27,.64,u)
	street_rider.visible = u>0. and u<1.
	street_rider.scale = Vector3.ONE*maxf(.001,1.-smoothstep(.85,1.,u))
	for pair in hands:
		if pair[2].is_visible_in_tree():pair[0].rotation.x = .69*pair[1]*sin(age*9.)
	if inside: service(delta)

func enter():
	if not is_instance_valid(station):build()
	mask = road.player.camera.cull_mask
	road.player.camera.set_cull_mask_value(19,false)
	road.zoom = false
	road.zoom_pad = -1
	if is_instance_valid(road.escort):road.escort.through_door(true)
	road.house.place(station.to_global(Vector3(0,4.23,14.61)),0.)
	road.player.camera.rotation.x = -.37
	station.show()
	inside = true
	exit_ready = false
	age = floorf(age/28.)*28.
	service(0.)

func leave():
	road.house.place(entrance.to_global(Vector3(0,.06,1.23)),entrance.global_rotation.y+PI)
	road.player.camera.cull_mask = mask
	if is_instance_valid(road.escort):road.escort.through_door(false)
	inside = false
	refused = 0.
	station.hide()

func update(delta):
	var player = road.player
	if not inside:
		var at = entrance.to_local(player.global_position)
		if absf(at.x)<1.05 and absf(at.y)<.6 and at.z>-.7 and at.z<.48:
			enter()
			return true
		return false
	var spot = station.to_local(player.global_position)
	if spot.z<14.94: exit_ready = true
	if exit_ready and spot.z>15.23:
		leave()
		return true
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.apply_look_rate(Input.get_vector("look_left","look_right","look_up","look_down"),delta*preload("res://showcase/preferences.gd").gain())
	player.camera.fov = lerpf(player.camera.fov,35. if road.zoom else 76.,1.-exp(-8.*delta))
	if at_reader() and refused<=0.:
		road.hint.text = Device.pick("E / click","A")+"   Check travel pass    •    Viewing area open"
	elif spot.z<2.26:
		road.hint.text = "TOON TOWN    •    No travel authorization    /    Viewing only"
	elif spot.z>12. and player.global_basis.z.z<0.:
		road.hint.text = "↑    Return to 41st Avenue"
	else:
		road.hint.text = ""
	return true
