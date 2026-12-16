extends "res://showcase/ink_stage.gd"
## Four landlocked neighbours share the public entry on the adjacent lot.
## All dimensions are local to the mounted interior, never the mist volume.
const HOUSES = {"B161":0, "H91":1, "H94":2, "H114":3}
const NAMES = ["THE ODD SOCK", "BRASS ATTIC", "DEAD LETTER LOFT", "NIGHT WATCH"]
const CAST = [
	["Argyle", "Stripe", "Spot"], ["Tuba", "Bugle", "Horn"],
	["Parcel", "Letter", "Stamp"], ["Moon", "Star", "Sun"]]
const ENCORE = [
	"Three left feet and still in step.", "The bass takes a very small bow.",
	"Someone downstairs whistles back.", "The morning shift comes out early."]
const PAINT = ["346071","843639","446640","443767"]
var threshold
var house
var memory
var round_no = 0
var melody = []
var played = 0
var players = []
var bells = []
var board
var flashes = [0.,0.,0.]
var cheer = 0.
var response = ""
var reply_tune
var echo_count = 0
var request
var keepsake
var playbill
var marquee_line
var time_left = 0.
var mats = []
var batches = []


func plank(x,y,z,w,h,d,c):
	batches[c].append(Transform3D(Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z)))


func partition(x,z,w,d,h):
	guard(Vector3(x,0,z),Vector3(w,h,d))
	plank(x,h*.5,z,w,h,d,0)


func install(site,shared,errands):
	name = "Annex"
	house = HOUSES[site.address]
	memory = shared
	request = errands.next_request(house)
	round_no = shared.get(house,0)
	threshold = 3.8 if house==0 else 4.32
	var offset = -2.95 if house==0 else -1.4
	var length = 4.7 if house==0 else 4.8
	var ceiling = 4. if house==0 else 4.6
	position = Vector3(threshold+3.2,0,offset)
	rotation.y = -PI*.5
	for tint in [PAINT[house],"231b29","d89e4e","ffdf90","745049"]:
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.emission_enabled = true
		m.emission = Color(tint)
		m.emission_energy_multiplier = .92 if mats.size()==3 else .16
		mats.append(m)
		batches.append([])
	# Positive local Z points back to the host. Close both wall sections
	# around the passage, including the part outside the annex footprint.
	for side in [-1,1]:
		var run = length - side*offset - .84
		partition(side*(.84+run*.5),3.2,run,.18,ceiling)
		plank(.876*side,1.45,3.2,.11,2.9,.38,2)
		plank(side*.962,1.44,3.2,.064,2.87,.26,3)
		partition(3.1*side,0,.15,6.4,ceiling)
		for j in 7:
			plank(side*2.998,1.98,j-.3-2.7,.09,3.96,.093,2)
		for j in 5:
			plank(2.93*side,1.5+j*.31,0,.07,.245,5.94,4 if j%2 else 1)
			for col in 6:
				var z = col-2.5
				match house:
					0: # Numbered laundry slots with folded short piles.
						plank(2.83*side,1.51+j*.31,z,.22,.21,.85,1)
						plank(2.704*side,1.51+j*.31,z,.048,.085,.31,3 if (j+col)%4 else 2)
					1: # Banks of brass organ pipes in descending ranks.
						if j==0:
							var h = 1.2+col*.3
							plank(2.84*side,1.14+h*.5,z,.16,h,.2,2)
							plank(2.84*side,1.14+h,z,.22,.14,.26,3)
							plank(2.75*side,1.32,z,.05,.2,.14,1)
					2: # Pigeonholes, a few empty.
						plank(2.84*side,1.36+j*.31,z,.3,.037,.96,2)
						if (col+j*3)%5:
							plank(2.78*side,1.48+j*.31,z,.23,.165,.67,3)
							plank(2.65*side,1.48+j*.31,z,.045,.073,.1,1)
					3:
						var star = (j*7+col*3)%8
						plank(2.86*side,1.5+j*.31,z+sin(star)*.29,.08,.038+star*.008,.038+star*.008,3)
	partition(0,-3.12,6.22,.15,ceiling)
	plank(0,(ceiling+2.72)*.5,3.2,1.72,ceiling-2.72,.19,1)
	plank(0,2.69,3.2,2.1,.12,.38,2)
	playbill = title(self,request.title.to_upper() if request else NAMES[house],Vector3(0,2.985,3.32),2.55)
	title(self,"BACK",Vector3(0,2.98,3.08),1.05).rotation.y=PI
	guard(Vector3(0,-.25,0),Vector3(6.22,.25,6.4))
	plank(0,ceiling,0,6.25,.2,6.44,1)
	for j in 16:
		plank(0,-.066,(j-7.5)*.4,6.25,.12,.397,4 if j%4 else 1)
		plank((j-7.5)*.38,ceiling-.21,0,.053,.24,6.4,2)
	# Lit stage and a three-part company.
	plank(0,2.66,-2.98,5.7,.72,.093,1)
	board = title(self,"",Vector3(0,2.66,-2.91),4.8)
	board.pixel_size=.0038
	marquee_line = title(self,"",Vector3(0,3.27,-2.94),5.1)
	marquee_line.pixel_size = .0035
	for i in 3:
		var x = (i-1)*1.78
		guard(Vector3(x,0,-2.05),Vector3(1.66,1.1,1.52))
		plank(x,.51,-2.05,1.66,1.02,1.52,1)
		plank(x,.984,-2.05,1.72,.083,1.58,2)
		for j in 9:
			plank(x+(j-4)*.157,.32,-1.27,.055,.49,.04,2)
		title(self,CAST[house][i],Vector3(x,.77,-1.25),1.28)
		var actor = Node3D.new()
		add_child(actor)
		actor.position = Vector3(x,1.045,-1.88)
		actor.rotation.y = (1-i)*.46
		players.append(actor)
		make_player(actor,i)
		var bell = chime(actor,[220.,277.18,329.63][i]*[1.,.75,1.33,1.5][house])
		bell.volume_db = -14.
		bells.append(bell)
	for i in mats.size():
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.mesh.material = mats[i]
		mm.instance_count = batches[i].size()
		for j in batches[i].size():
			mm.set_instance_transform(j,batches[i][j])
		var draw = MultiMeshInstance3D.new()
		draw.multimesh = mm
		add_child(draw)
	var light = OmniLight3D.new()
	light.position = Vector3(0,3.19,-.46)
	light.light_color = Color("ffe6ca")
	light.light_energy = 1.64
	light.omni_range = 7.
	add_child(light)
	if request:
		display_item(errands.bag.models[request.item])
	next_phrase()


func display_item(model):
	# Carpetbag models are designed to be read from above. Hang them face out.
	if keepsake:
		keepsake.hide()
		keepsake.queue_free()
	keepsake = model.duplicate()
	add_child(keepsake)
	keepsake.position = Vector3(-1.67,3.19,-2.61)
	keepsake.scale = Vector3.ONE*.31
	keepsake.rotation = Vector3(PI*.5,0,0)
	keepsake.show()


func make_player(actor,i):
	match house:
		0:
			box(actor,0,.59,0,.47,.86,.32,"Pearl")
			ball(actor,.16,.179,0,.81,.36,.39,"Pearl")
			box(actor,0,1.02,0,.56,.13,.37)
			for j in 3:
				if i==1:
					box(actor,0,.37+j*.08,.169,.47,.036,.024)
				else:
					if i==2:
						ball(actor,(j-1)*.142,.443+.045*(j%2),.166,.098,.098,.029,"Black")
					else:
						box(actor,(j-1)*.142,.443+.045*(j%2),.166,.085,.085,.029).rotation.z=PI*.25
			face(actor,0,.751,.173,1.82)
		1:
			var r = [.44,.29,.37][i]
			ball(actor,0,.59,0,r*2,r*2,.52,"Gold")
			ball(actor,0,.59,.091,r*1.72,r*1.72,.45,"Black")
			face(actor,0,.62,.328,1.67)
			for j in i+1:
				var x = -.36+j*.139
				bar(actor,Vector3(x,.06,0),Vector3(x,.97,0),.05,"Gold")
				ball(actor,x,1.,0,.13,.08,.13)
			for j in 9:
				var a = Vector3(.32*cos(j*.5),.39+.32*sin(j*.5),-.19)
				var b2 = Vector3(.32*cos((j+1)*.5),.39+.32*sin((j+1)*.5),-.19)
				bar(actor,a,b2,.076,"Gold")
		2:
			box(actor,0,.535,0,1.-i*.19,.8,.45-i*.14,"Pearl")
			if i==0:
				box(actor,0,.53,0,.051,.82,.46)
				box(actor,0,.41,0,1.03,.057,.46)
			elif i==1:
				for s in [-1,1]:
					bar(actor,Vector3(.39*s,.93,.17),Vector3(0,.52,.17),.022)
			else:
				for j in 7:
					for s in [-1,1]:
						ball(actor,.31*s,.164+j*.124,0,.086,.086,.19,"Pearl")
			ball(actor,0,.69,.24,.52,.37,.075,"Black")
			face(actor,0,.69,.284,1.62)
		3:
			for j in [0,5,12][i]:
				var a = TAU*j/[1,5,12][i]
				box(actor,.411*sin(a),.57+.411*cos(a),0,.067,.236,.05,"Gold").rotation.z=-a
			ball(actor,0,.57,0,.751,.751,.46,"Pearl" if i==0 else "Gold")
			ball(actor,0,.57,.143,.591,.591,.32,"Black")
			face(actor,0,.58,.308,1.78)
	for side in [-1,1]:
		ball(actor,side*.169,.074,.13,.29,.145,.41,"Black")


func next_phrase():
	played = 0
	melody.clear()
	if request and not request.played:
		# An item determines the tune. The three base-three digits identify it.
		var code = request.item
		melody.append(house%3)
		for j in 3:
			melody.append(code%3)
			code = floori(code/3.)
		melody.append((house+1)%3)
		refresh_board()
		return
	var start = (round_no+house)%3
	var stride = 1 + floori(round_no/3.)%2
	for j in 3:
		melody.append((start+j*stride)%3)
	for j in mini(round_no,2):
		melody.append((start+round_no+j)%3)
	refresh_board()


func refresh_board():
	var text = PackedStringArray()
	for j in melody.size():
		text.append("•" if j<played else str(melody[j]+1))
	var leads = ["Sunday Best   •   B161", "Rent Party   •   H91", "Night Press   •   H94", "Night Press   •   H114"]
	marquee_line.text = "ALL FOUR HOUSES   /   ENCORE"
	for j in range(1,5):
		var k = (house+j)%4
		if not memory.has(k):
			marquee_line.text = "NEXT   /   " + leads[k] if k!=house else "PLAY THE LAST PART" if memory.size()==3 else "PLAY THE FIRST PART"
			break
	if request and not request.played:
		marquee_line.text = "FOR   "+request.who.to_upper()
		board.text = request.title.to_upper()+"   /   "+"  ".join(text)
		board.pixel_size = minf(.0038,4.19/(float(board.text.length())*52.))
	else:
		board.pixel_size=.0038
		board.text = NAMES[house] + "    /    " + "   ".join(text)


func point(camera):
	var local_eye = to_local(camera.global_position)
	var ray = global_basis.inverse() * -camera.global_basis.z
	var best = .82
	var result = -1
	for i in 3:
		var towards = players[i].position + Vector3.UP*.51 - local_eye
		var alignment = ray.dot(towards.normalized())
		if towards.length()<3.55 and alignment>best:
			best = alignment
			result = i+6
	return result


func hint(which,pad):
	var text = "Face a musician   •   1 left, 2 middle, 3 right"
	if which>=6:
		text = ("A   " if pad else "E / click   ") + "Play " + str(which-5) + "   " + CAST[house][which-6]
	return text + "    /    Next   " + CAST[house][melody[played]] + ("\n"+response if time_left>0. else "")


func answer_note(i):
	echo_count += 1
	flashes[i] = 1.
	bells[i].play()


func play_note(i):
	if reply_tune and reply_tune.is_valid():
		reply_tune.kill()
	flashes[i] = 1.
	bells[i].play()
	if melody[played]!=i:
		response = "Try again. Play the next note on the sign."
		time_left = 1.3
		return
	played += 1
	if played==melody.size():
		round_no += 1
		memory[house] = round_no
		response = ENCORE[house] + "   •   " + str(memory.size()) + "/4 houses in tune"
		if request and not request.played:
			request.played=true
			response = request.title+"   •   Find "+request.who+" again to hear how it went."
			playbill.text = NAMES[house]
			playbill.pixel_size = 2.55/(64.*playbill.text.length()*.81)
		time_left = 4.
		cheer = 1.54
		# Every room that has joined sends a short answer. Stop on new input.
		reply_tune = create_tween()
		for j in 4:
			var neighbour = (house+j+1)%4
			if memory.has(neighbour):
				for k in 2:
					reply_tune.tween_interval(.21)
					reply_tune.tween_callback(answer_note.bind((neighbour+round_no+k)%3))
		next_phrase()
	else:
		refresh_board()


func animate(delta):
	tick(delta)
	if keepsake:
		keepsake.position.y=3.19+.035*sin(age*3.)+.055*cheer
		keepsake.basis = Basis(Vector3.BACK,.16*sin(age*2.1))*Basis(Vector3.RIGHT,PI*.5).scaled(Vector3.ONE*.31)
	time_left -= delta
	cheer = maxf(0.,cheer-delta)
	for i in 3:
		flashes[i] = maxf(0.,flashes[i]-delta*2.5)
		var jump = flashes[i]+cheer*.32*absf(sin(age*7.+i))
		var a = players[i]
		a.position.y = 1.045+jump*.24
		a.rotation.z = sin(age*3.+i)*(.042+jump*.24)
		var h = 1.+jump*.14
		a.scale = Vector3(1./sqrt(h),h,1./sqrt(h))
