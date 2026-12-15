extends Node3D
## A street listening window on the east return to 41st.
var wheel: Node3D
var needle: Node3D
var card: Label3D
var player: AudioStreamPlayer3D
var linger = 0.
var heard = false


func roundel(w,parent,at,radius,shade):
	var disc = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.height = .018
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.radial_segments = 48
	cylinder.material = w.materials[shade]
	disc.mesh = cylinder
	disc.rotation.x = PI*.5
	disc.position = at
	parent.add_child(disc)


func turntable(w):
	wheel = Node3D.new()
	add_child(wheel)
	wheel.position = Vector3(0,1.64,.19)
	var depth = 0.
	for rim in [[.671,1],[.645,0],[.239,5],[.224,6],[.059,1],[.022,4]]:
		roundel(w,wheel,Vector3.BACK*depth,rim[0],rim[1])
		depth += .019
	w.row.title(wheel,"78",Vector3(0,.122,.08),.18)
	var arm = Vector3(.667,2.16,.29)
	roundel(w,self,arm,.096,1)
	needle = Node3D.new()
	add_child(needle)
	needle.position = arm
	w.row.bar(needle,Vector3.ZERO,Vector3(-.19,-.57,0),.035,"Pearl")
	w.row.ball(needle,-.19,-.57,0,.148,.148,.057,"Black")
	player = AudioStreamPlayer3D.new()
	player.position = wheel.position
	player.max_distance = 5.6
	player.unit_size = 2.2
	add_child(player)


func advance(w,delta,pos):
	if not wheel:return
	var distance = pos.distance_squared_to(position)
	visible = distance < 42.*42.
	if distance > 32. or w.row.busy or w.calls.room:
		if player.playing:player.stop()
		heard = false
		linger = 0.
		needle.rotation.z = .34
		return
	var record = w.calls.pressing
	if player.stream != record.stream:
		player.stream = record.stream
		card.text = record.label.to_upper()
		heard = false
	var offset = wheel.global_position - w.to_global(w.row.eye)
	var looking = offset.length_squared()<17. and offset.dot(global_basis.z)<-.1 and offset.normalized().dot(w.global_basis*w.row.watching)>.89
	linger = move_toward(linger,.5 if looking else 0.,delta)
	if player.stream and not heard and linger>=.5:
		if w.trace(w.row.eye,w.to_local(wheel.global_position)).is_empty():
			player.volume_db = -2.
			player.play()
			heard = true
	if player.playing:
		wheel.rotation.z -= delta*TAU*78./60.
		var t = player.get_playback_position()
		needle.rotation.z = -.33 * clampf(t/8.,0.,1.)
		player.volume_db = -2.-42.*smoothstep(7.,8.,t)
		if t>=8.:player.stop()
	else:
		needle.rotation.z = move_toward(needle.rotation.z,.34,delta*2.)
		wheel.rotation.z = rotate_toward(wheel.rotation.z,0.,delta*5.)

func frame_display(w,base):
	# Stepped brass reveals, black enamel and ivory speed lines.
	w.mark(base,0,1.6,.041,4.67,3.12,.092,2)
	w.mark(base,0,1.6,.089,4.51,2.96,.042,1)
	w.mark(base,0,1.6,.115,4.43,2.88,.032,6)
	for side in [-1,1]:
		for j in 3:
			w.mark(base,side*(2.06-j*.059),1.6,.151,.027,2.72-j*.12,.022,1)
			for band in [-1,1]:
				w.mark(base,side*1.32,1.64+band*(.39-j*.084),.154,.8-j*.18,.029,.019,5)
		for y in [.24,2.95]:
			w.mark(base,side*1.99,y,.16,.29,.08,.048,1)
		w.mark(base,side*2.25,1.64,.144,.143,2.55,.15,0)
		for y in [.49,2.79]:
			w.mark(base,side*2.25,y,.165,.21,.135,.182,1)
		w.mark(base,side*2.25,1.64,.21,.076,2.07,.037,4)
	for y in [.12,3.12]:
		w.mark(base,0,y,.157,4.83,.124,.344,0)
		w.mark(base,0,y,.331,4.71,.04,.018,1)
	w.row.title(self,"TEST PRESSINGS",Vector3(0,2.65,.16),3.76).modulate=Color("ffdf95")
	w.row.title(self,"ONE",Vector3(-1.35,1.64,.16),.89)
	w.row.title(self,"SIDE",Vector3(1.35,1.64,.16),.89)
	card = w.row.title(self,"WORK A RETURN SHIFT",Vector3(0,.67,.16),3.69)
	card.modulate = Color("ffdf95")
	w.row.title(self,"HARUKIYA   •   JUKEBOX   No. 9",Vector3(0,.364,.16),3.4)
	turntable(w)
	w.flush(42.)

func install(w):
	w.add_child(self)
	var b = w.blocks
	var wall = w.trace(Vector3(24,1.5,-14),Vector3(20,1.5,-14))
	if not wall or wall.normal.x<.99:return
	var facing = Basis(Vector3.UP,PI*.5)
	transform = Transform3D(facing,Vector3(wall.position.x,-.02,-14))
	frame_display(w,transform)
	# Existing street lamps and scaffold legs stand along the outer line.
	# Continue on the building side right up to the avenue.
	for z in range(-19,4,2):
		for x in ([22.] if z < -5 else [22.,24.]):
			var ground = b.ground(Vector3(x,0,z))
			if not ground:continue
			var flag = Transform3D(facing,ground.position)
			w.mark(flag,0,-.019,0,1.976,.074,1.984,3)
			if x==22.:
				w.mark(flag,0,.021,-.93,1.976,.017,.086,1)
			if x==24.:
				w.mark(flag,0,.02,.91,1.976,.019,.104,5)
	w.flush()
	for z in [-18.,-10.,-3.6,1.4]:
		var foot = b.ground(Vector3(21.41,0,z))
		if not foot or not b.green:continue
		b.planter(Transform3D(facing,foot.position),int(z))
		b.obstacles.append(foot.position)
	w.flush()
	for z in [-6.8,-2.5,1.]:
		var hit = w.trace(Vector3(23,1.5,z),Vector3(20,1.5,z))
		if not hit or hit.normal.x<.99:continue
		var base = Transform3D(facing,Vector3(hit.position.x,0,z))
		grocery(w,base,[-6.8,-2.5,1.].find(z))
	w.flush()
	b.routes.append([Vector3(22.74,0,-9.),Vector3.BACK])


func grocery(w,base,index):
	var words = ["COFFEE","DRY GOODS","MILK"]
	var offer = ["FRESH ROAST   •   19¢","SOAP   •   STARCH","BY THE QUART   •   8¢"]
	w.mark(base,0,1.53,.054,3.13,3.06,.13,2)
	w.mark(base,0,1.68,.13,2.91,1.91,.049,0)
	for s in [-1,1]:
		w.mark(base,1.455*s,1.63,.152,.063,2.69,.048,1)
		w.mark(base,.7*s,.404,.13,1.26,.48,.035,6)
		for j in 6:
			w.mark(base,s*(.126+j*.236),2.41,.167,.19,.314,.028,4 if j%3!=1 else 5)
	for y in [.72,2.21,2.67,3.05]:
		w.mark(base,0,y,.145,3.17,.066,.234,1)
	for i in 10:
		var x = (i-4.5)*.265
		var h = .195+.043*((i+index)%3)
		w.mark(base,x,.78+h*.5,.187,.176,h,.117,6 if index==0 else 2 if index==1 else 5)
		w.mark(base,x,.78+h,.187,.083,.087,.069,1)
		w.mark(base,x,.86,.249,.131,.073,.013,5 if index!=2 else 6)
	for i in 13:
		var canopy = base*Transform3D(Basis(Vector3.RIGHT,.36),Vector3((i-6)*.24,3.04,.13))
		var dye = 6 if i%2==0 else 5
		w.mark(canopy,0,0,.43,.24,.059,.86,dye)
		w.mark(base,(i-6)*.24,2.67,.926,.238,.153,.04,dye)
	var lettering = Node3D.new()
	w.add_child(lettering)
	lettering.transform = base
	w.row.title(lettering,words[index],Vector3(0,1.837,.2),2.84).modulate=Color("ffcf79")
	w.row.title(lettering,offer[index],Vector3(0,1.406,.2),2.8)
	for label in lettering.get_children():label.visibility_range_end=40.
