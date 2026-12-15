extends "res://showcase/ink_stage.gd"
## Free neighbourhood sessions. Each address remembers its own arrangement.
const NAMES = ["GLASS GARDEN", "RENT PARTY", "NIGHT PRESS", "SHADOW HOUSE"]
const PARTS = [
	["Rain barrel", "Bell flowers", "Pea pods"],
	["Wash tub", "Upright", "Tea service"],
	["Flywheel", "Type bars", "News roll"],
	["Dawn", "Last tram", "Rain"]
]
const PALETTES = [
	["163431","477656","b8ce81","ffc578"],
	["382031","7c2c49","e9975b","fbd5a4"],
	["1b2932","3c5d66","e45835","f5ddb2"],
	["151728","572439","bd7442","ffdf99"]
]
const MARKS = [Vector3(-2.96,1.1,1.08), Vector3(0,1.1,-2.9), Vector3(2.96,1.1,1.08)]
const RHYTHMS = [[0,4,6], [0,3,5,7], [2,6,7]]
# A walking phrase sits on the middle instrument. The same two bars
# drive the bird on its perch, even after this room has been released.
const SYNCOPATION = [0,3,6,8,12]
var pocket = []
var singer
const DESK = Vector3(1.42, 1.39, -1.63)
var score = []
var sign_height = 3.48
var lindy
var address
var style
var parts = []
var bells = []
var accents = [0.,0.,0.]
var metallic = []
var clock_step = -1
var pulse_light
var marquee
var turn = 0.
var miniature
var sun
var shower
var rail_time = 0.
var wet_time = 0.
var daybreak = 0.


func welcome():
	if singer:return "A singing reply from "+address.reply.from+"   •   Look for the envelope on the right."
	if lindy:return "High Heels on Polished Oak   •   Approach the little stage on the left."
	if not pocket.is_empty() and address.get("tune",[])!=pocket:
		var use = "Rest and restart" if address.voices & 2 else "Start"
		return use+" the "+PARTS[style][1]+" to play your pavement tune."
	if address.voices:
		return "You left the room playing.   •   Pick up where you left off."
	return ["Wake the plants. Each one keeps a different beat.",
		"Three instruments. Nobody has to take the lead.",
		"The presses are waiting for a downbeat.",
		"Run the little city. Three switches, one silent picture."][style]


func nearest(pos, aim):
	if pos.z > 2.44 and absf(pos.x) < 1.65 and aim.z > .36:
		return 4
	if lindy:
		var to_stage=lindy.position-pos
		to_stage.y=0.
		if to_stage.length()<2.77 and aim.dot(to_stage.normalized())>.71:return 3
	if singer:
		var toward = DESK - pos
		toward.y = 0.
		if toward.length()<2.45 and aim.dot(toward.normalized())>.91:return 5
	var best = .45
	var which = -1
	for i in 3:
		var v = MARKS[i] - pos
		v.y = 0.
		var dot = aim.dot(v.normalized())
		if v.length() < 2.55 and dot > best:
			best = dot
			which = i
	return which


func prompt(which, pad):
	var use = "A   " if pad else "E / click   "
	if which == 5:return use+"Play the reply from "+address.reply.from+" on "+PARTS[style][1]
	if which == 3:
		return use+("Stop the record" if lindy.music.playing else "High Heels on Polished Oak")
	if which == 4:
		return use + "Return to street   •   " + address.address
	if which < 0:
		var invitation = "Walk up to a switch" if style==3 else "Walk up to an instrument"
		return NAMES[style] + "   •   " + address.address + "   /   " + invitation
	var verb = "Rest " if address.voices & (1 << which) else "Play "
	if which==1 and not pocket.is_empty() and not (address.voices & 2):
		return use+"Play your tune on the "+PARTS[style][1]
	return use + verb + PARTS[style][which]


func switch(which):
	if which==3:return lindy.toggle()
	if lindy and lindy.music.playing:lindy.toggle()
	if which==5:
		address.tune = address.reply.notes.duplicate()
		address.voices |= 2
		draw_score()
		strike(1)
		return "Listen over the door.   •   "+address.reply.from+" wrote back."
	address.voices ^= 1 << which
	if which==1:
		if address.voices & 2 and not pocket.is_empty():
			address.tune = pocket.duplicate()
		else:
			address.erase("tune")
		draw_score()
	if address.voices & (1 << which):
		strike(which)
	else:
		bells[which].stop()
	if which==1 and address.has("tune"):
		return "Your five notes   •   Listen for them over the door."
	if address.voices == 7:
		return ["All three in bloom.", "Rent’s paid. Keep dancing.", "The late edition is rolling.", "The first tram home beats the sunrise."][style]
	if address.voices == 0:
		return "A little quiet, at last."
	return PARTS[style][which] + (" joins in." if address.voices & (1 << which) else " sits out.")


func draw_score():
	for j in score.size():
		var n = score[j]
		n.visible = address.has("tune")
		if n.visible:
			n.position.y = sign_height-.393 + address.tune[j]*.018
			n.scale = Vector3.ONE*.19


static func pitch(site, i, step):
	if i!=1 or not site.has("tune"):return 1.
	var j = SYNCOPATION.find(posmod(step,16))
	# The middle sample is a fifth above the bass. Retain each room's key.
	return pow(2.,(site.tune[maxi(0,j)]-7.)/12.)


func strike(i, step = 0):
	accents[i] = 1.
	bells[i].pitch_scale = pitch(address,i,step)
	if i==1 and address.has("tune"):
		var j = SYNCOPATION.find(posmod(step,16))
		for k in score.size():
			score[k].scale=Vector3.ONE*(.37 if k==j else .19)
	bells[i].play()


static func plays(site, index, step):
	if index==1 and site.has("tune"):
		return (site.voices & 2) and posmod(step,16) in SYNCOPATION
	return (site.voices & (1<<index)) and posmod(step + (site.seed%3 if index==2 else 0),8) in RHYTHMS[index]


func advance(delta):
	if singer:
		var pulse = sin(turn*PI)
		singer.node.rotation.z = pulse*.12
		singer.node.position.y = DESK.y + .09*accents[1]
		for i in 2:
			var side = 2*i-1
			singer.hands[i].position = Vector3(side*.49,.08+side*pulse*.15+accents[1]*.14,.09)
	if lindy:lindy.animate(delta)
	tick(delta)
	# Stay in time with the street record. Keep a local pulse when it rests.
	turn += delta * 1.84
	var step = floori((b if busy else turn)*2.)
	if step != clock_step:
		clock_step = step
		for i in 3:
			if plays(address,i,step):
				if not lindy or not lindy.music.playing:strike(i,step)
	for i in 3:
		accents[i] = maxf(0., accents[i] - delta*3.6)
		var on = address.voices & (1<<i)
		var hit = accents[i]
		var sway = sin(turn*PI + i*2.1)
		var player = parts[i]
		player.rotation.z = sway * (.13 if on else .018)
		var stretch = 1. + hit*.22 - (.06 if on else 0.)
		player.scale = Vector3(1./sqrt(stretch),stretch,1./sqrt(stretch))
		metallic[i].modulate = Color("ffdd80") if on else Color("cbc3ab")
	pulse_light.light_energy = 1.2 + .54 * accents.max()
	if style == 3:
		run_picture(delta)
	marquee.position.y = sign_height+(.19 if address.has("tune") else 0.)
	marquee.rotation.z = .016 * sin(turn*PI) if address.voices == 7 else 0.


func build(site):
	if site.has("reply"):
		singer = paper_singer()
		singer.node.position = DESK
		singer.node.rotation.y = -.53
		singer.sender.text = site.reply.from
		box(self,DESK.x,.52,DESK.z,.08,1.04,.08)
		box(self,DESK.x,.055,DESK.z,.47,.11,.47)
		box(self,DESK.x,1.057,DESK.z,.86,.09,.48,"Pearl").rotation.y = -.53
	address = site
	style = site.venue
	var mats = []
	var batches = [[],[],[],[]]
	for tint in PALETTES[style]:
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.roughness = .63
		m.emission_enabled = true
		m.emission = Color(tint)
		m.emission_energy_multiplier = .65 if mats.size() == 3 else .095
		mats.append(m)
	var put = func(x,y,z,w,h,d,c):
		batches[c].append(Transform3D(Basis.IDENTITY.scaled(Vector3(w,h,d)),Vector3(x,y,z)))
	guard(Vector3(0,-.25,0),Vector3(8.8,.25,9.6))
	put.call(0,-.12,0,8.8,.22,9.6,0)
	for j in 25:
		put.call(0,-.012,(j-12)*.381,8.6,.024,.375,1 if j%5 else 0)
	for s in [-1,1]:
		var passage = s == 1 and has_node("Annex")
		if not passage:
			guard(Vector3(s*4.32,0,0),Vector3(.16,4.7,9.6))
			put.call(s*4.32,2.3,0,.16,4.6,9.6,0)
		guard(Vector3(0,0,s*4.7),Vector3(8.8,4.7,.16))
		put.call(0,2.3,s*4.7,8.8,4.6,.16,0)
		for y in [.18,.83,3.89,4.24]:
			if not passage or y>3.:
				put.call(s*4.19,y,0,.11,.076,9.28,2)
			put.call(0,y,s*4.59,8.41,.076,.11,2)
		for j in 6:
			var z = (j-2.5)*1.45
			if not passage or absf(z+1.4)>1.:
				put.call(s*4.14,2.28,z,.17,4.55,.12,1)
			if passage and absf(z+.65+1.4)<1.54:
				continue
			for k in 3:
				put.call(s*4.20,1.43+.85*k,z+.65,.035,.79,1.2,3 if (j+k+site.seed)%5==0 else 1)
		put.call(.43*s,1.31,4.49,.82,2.62,.17,1)
		put.call(.43*s,1.69,4.37,.61,1.48,.07,3)
		put.call(.14*s,1.04,4.33,.054,.28,.12,2)
	put.call(0,4.63,0,8.8,.11,9.6,0)
	title(self,"STREET    •    "+site.address, Vector3(0,2.86,4.46),2.21).rotation.y=PI
	if style==3:
		sign_height=3.73
	if not pocket.is_empty() or site.has("tune"):
		for j in 5:
			score.append(cast(self,"Quaver",Vector3((j-2)*.49,sign_height,-3.42)))
		draw_score()
	# A dark enamel bridge across the centre chain drops keeps the
	# lettering clear when approaching the middle instrument.
	put.call(0,sign_height,-3.61,4.64,1.022,.092,0)
	for sign_dir in [-1,1]:
		put.call(0,sign_height+.512*sign_dir,-3.55,4.73,.047,.059,2)
		put.call(2.31*sign_dir,sign_height,-3.55,.049,1.02,.059,2)
		for h in [-.18,0.,.18]:
			put.call(2.16*sign_dir,sign_height+h,-3.54,.068,.068,.061,3)
	marquee=title(self,NAMES[style],Vector3(0,sign_height,-3.48),3.62)
	for j in 9:
		var x=(j-4)*.92
		put.call(x,4.31,0,.078,.22,9.3,1)
		if absf(x)<2.3:
			put.call(x,4.1,-3.61,.052,.66,.052,2)
		else:
			put.call(x,3.65+.03*x*x,-3.94,.052,1.42-.06*x*x,.052,2)
			put.call(x,2.92+.06*x*x,-3.94,.17,.19,.16,3)
	match style:
		0: conservatory(put)
		1: ballroom(put)
		2: printworks(put)
		3: picture_house(put)
	for i in 3:
		var at=MARKS[i]
		guard(Vector3(at.x,0,at.z),Vector3(1.47,1.08,1.23))
		put.call(at.x,.43,at.z,1.45,.86,1.17,1)
		put.call(at.x,.89,at.z,1.55,.095,1.26,2)
		var frame = Node3D.new()
		add_child(frame)
		frame.position = Vector3(at.x,.94,at.z)
		frame.rotation.y = [PI*.5,0.,-PI*.5][i]
		var player=Node3D.new()
		frame.add_child(player)
		parts.append(player)
		metallic.append(title(frame,PARTS[style][i],Vector3(0,-.38,.749),1.2))
		var bell=chime(frame,[196.,293.66,493.88][i]*[1.,1.12246,1.33484][site.seed%3])
		bell.volume_db=-17.
		bell.max_distance=12.
		bell.unit_size=3.
		bells.append(bell)
		build_voice(player,i)
	for i in 4:
		var draw=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=BoxMesh.new()
		mm.mesh.material=mats[i]
		mm.instance_count=batches[i].size()
		for j in batches[i].size():
			mm.set_instance_transform(j,batches[i][j])
		draw.multimesh=mm
		add_child(draw)
	for z in [-2.2,2.1]:
		var bulb=OmniLight3D.new()
		bulb.position=Vector3(0,3.12,z)
		bulb.light_color=Color("ffdaae") if z<0 else Color("ceddff")
		bulb.omni_range=7.
		bulb.light_energy=1.85
		add_child(bulb)
		pulse_light=bulb


func conservatory(put):
	for side in [-1,1]:
		for row in 3:
			var x = side*(1.89+row*.82)
			var y = .41+row*.49
			put.call(x,y*.5,-3.47,.78,y,1.74,1)
			put.call(x,y,-3.47,.82,.06,1.8,2)
			for j in 4:
				var z=-4.17+.43*j
				put.call(x,y+.17,z,.38,.34,.34,2)
				put.call(x,y+.35,z,.43,.065,.4,0)
				var height=.27+.19*(1.+sin(j*3+row+address.seed))
				put.call(x,y+.35+.5*height,z,.034,height,.034,1)
				ball(self,x,y+.35+height,z,.22,.27,.22,"Pearl" if j%2 else "Gold")
		guard(Vector3(side*2.8,0,-3.48),Vector3(2.49,1.51,1.75))
		for j in 5:
			var x=side*(1.24+j*.56)
			put.call(x,4.52,0,.49,.045,8.4,3 if j%2 else 1)
	for j in 8:
		put.call(0,.01,(j-3.5)*.44,1.61,.02,.416,2 if j%2 else 0)


func ballroom(put):
	for side in [-1,1]:
		for j in 14:
			var x=side*(1.14+j*.22)
			var length=3.75-.21*(j%2)
			put.call(x,2.06,-4.29+.09*(j%2),.23,length,.22,1 if j%2 else 0)
			put.call(x,.21,-4.27,.24,.07,.41,2)
		if side==-1 and address.address=="H84":
			lindy=preload("res://showcase/ward_lindy.gd").new()
			lindy.mount(self,put)
			guard(Vector3(-2.67,0,-3.17),Vector3(2.57,1.14,1.19))
			continue
		for j in 3:
			var x=side*(1.81+.83*j)
			put.call(x,.45,-3.18,.71,.22,.95,1)
			put.call(x,.84,-3.62,.72,1.21,.21,2)
			for d in [-1,1]:
				put.call(x+d*.28,.2,-2.91,.078,.41,.085,0)
		guard(Vector3(2.65*side,0,-3.24),Vector3(2.55,1.14,1.19))
	for j in 8:
		for k in 8:
			put.call((j-3.5)*.48,.01,(k-3.5)*.48,.475,.02,.475,2 if (j+k)%2 else 0)
	for j in 17:
		var x=(j-8)*.45
		put.call(x,3.35+.056*x*x,.15,.42,.29,.055,3 if j%3==0 else 2)
		put.call(x,3.15+.056*x*x,.15,.24,.13,.055,3 if j%3==0 else 2)


func printworks(put):
	for side in [-1,1]:
		for j in 5:
			var x=side*(1.44+j*.55)
			for k in 10:
				put.call(x,.29+.29*k,-4.12,.54,.27,.81,1 if k%3 else 0)
				put.call(x,.29+.29*k,-3.68,.27,.08,.09,2)
		guard(Vector3(2.66*side,0,-4.09),Vector3(2.78,3.1,.91))
		for j in 6:
			var z=-3.12+j*1.27
			put.call(side*2.42,3.69,z,.07,1.53,.071,2)
			put.call(side*2.42,2.89,z,1.01,.15,.45,0)
			put.call(side*2.42,2.79,z,.86,.064,.36,3)
		for j in 9:
			put.call(side*3.58,.1+j*.12,3.45,.93,.105,1.29,3 if j%3 else 0)
		guard(Vector3(3.58*side,0,3.45),Vector3(1.,1.19,1.32))


func build_voice(player,i):
	if style==3:
		box(player,0,.175,0,.72,.31,.37)
		for k in [-1,1]:
			box(player,k*.19,.34,0,.067,.16,.19,"Pearl")
		box(player,0,.36,0,.62,.079,.09,"Gold")
		bar(player,Vector3(0,.34,0),Vector3(0,.69,.12),.05)
		ball(player,0,.69,.12,.21,.21,.21,"Pearl")
		return
	if style==0 and i>0:
		bar(player,Vector3.ZERO,Vector3(0,.65,0),.064)
		for side in [-1,1]:
			ball(player,side*.17,.23,0,.42,.15,.14,"Pearl").rotation.z=side*.57
		for j in (7 if i==1 else 3):
			var a=j*TAU/7.
			var spot=Vector3(.35*cos(a),.76+.35*sin(a),0) if i==1 else Vector3(.28*j-.28,1.-.05*j,0)
			ball(player,spot.x,spot.y,spot.z,.32,.36,.23,"Pearl")
		ball(player,0,.73,.02,.64,.63,.41)
		face(player,0,.79,.236,1.84)
		cast(player,"Lip",Vector3(0,.65,.235),.24)
		return
	if style==1 and i==2:
		ball(player,0,.37,0,.85,.68,.68,"Pearl")
		cast(player,"Hoop",Vector3(.43,.44,0),.61)
		box(player,-.4,.51,0,.19,.47,.21,"Pearl").rotation.z=.91
		ball(player,0,.73,0,.52,.09,.52)
		ball(player,0,.82,0,.12,.13,.12)
	elif style==2 and i==0:
		for j in 8:
			box(player,0,.5,0,.95,.081,.111,"Pearl").rotation.z=PI*j/8.
		ball(player,0,.5,.075,.62,.6,.43)
	elif i==0:
		box(player,0,.38,0,.83,.68,.64)
		for y in [.08,.66]:
			box(player,0,y,0,.91,.088,.73,"Pearl")
		bar(player,Vector3(.33,.71,0),Vector3(.15,1.16,0),.031)
		ball(player,.15,1.16,0,.16,.16,.16,"Gold")
	else:
		box(player,0,.46,0,.96,.91,.57)
		for j in 11:
			var x=(j-5)*.084
			box(player,x,.21,.345,.079,.192,.14,"Pearl")
			if j%7 not in [0,3]:
				box(player,x+.04,.27,.435,.031,.106,.057)
		if style==2:
			box(player,0,1.12,0,.74,.39,.044,"Pearl")
			for j in 4:
				box(player,0,1.24-j*.071,.028,.6 if j!=3 else .34,.028,.013)
	var z=.35 if i!=0 else .33
	face(player,0,.526,z,1.88)
	if i==0 or i==2:
		cast(player,"Lip",Vector3(0,.378,z+.017),.21)
	for side in [-1,1]:
		arm(player,Vector3(side*.41,.35,0),side,.6)


# Tabletop silhouette theatre. Real cutouts move in three depth planes.
func picture_house(put):
	for s in [-1,1]:
		for j in 7:
			put.call(s*(3.22+.14*j),2.17,-3.71+.08*(j%2),.17,4.1,.20,1 if j%2 else 0)
		put.call(s*3.74,1.48,-3.55,1.01,.135,.42,2)
		for z in [2.87,3.69]:
			for x in [1.95,2.68,3.41]:
				put.call(s*x,.52,z,.68,.17,.61,1)
				put.call(s*x,.86,z+.29,.64,.75,.11,1)
				put.call(s*x,.26,z,.16,.51,.22,2)
				put.call(s*x,1.19,z+.29,.65,.052,.14,2)
		guard(Vector3(s*2.69,0,3.32),Vector3(2.18,1.17,1.62))
	put.call(0,2.39,-4.32,6.61,2.94,.11,3)
	put.call(0,1.26,-3.88,6.58,.17,.72,0)
	for y in [1.16,3.66]:
		put.call(0,y,-3.73 if y>2. else -3.53,6.63,.06,.09,2)
		for j in 23:
			if y<2. or abs(j-11)>8:
				put.call((j-11)*.282,y,-3.45,.051,.049,.042,3)
	for j in 19:
		var x = (j-9)*.343
		var height = .38 + .96*absf(sin(j*17.+address.seed))
		put.call(x,1.35+height*.5,-4.01,.331,height,.058,0)
		put.call(x,1.34+height,-4.,.36,.066,.086,0)
		for k in floori(height/.21):
			for side in [-1,1]:
				if (k+j+side)%4:
					put.call(x+.077*side,1.47+k*.201,-3.966,.072,.105,.03,2 if k%3 else 3)
		if j%3==1:
			put.call(x,1.47+height,-4.,.085,.29,.06,0)
	sun = ball(self,-1.89,1.69,-4.16,1.05,1.05,.055,"Pearl")
	for x in [-3.,-1.5,1.5,3.]:
		put.call(x,1.96,-3.76,.04,1.28,.048,0)
		put.call(x,2.56,-3.76,.46,.046,.041,0)
	put.call(0,2.59,-3.78,6.29,.018,.018,0)
	miniature=Node3D.new()
	add_child(miniature)
	box(miniature,0,.34,0,1.38,.63,.14)
	box(miniature,0,.66,0,1.51,.078,.18)
	for j in 6:
		box(miniature,(j-2.5)*.21,.442,.079,.15,.254,.022,"Pearl")
	for side in [-1,1]:
		ball(miniature,side*.42,.074,.044,.22,.22,.084)
		ball(miniature,side*.42,.074,.092,.081,.081,.022,"Gold")
		bar(miniature,Vector3(0,.69,0),Vector3(side*.28,1.20,0),.027)
	face(miniature,0,.217,.105,1.38)
	shower=Node3D.new()
	add_child(shower)
	for i in 38:
		var drop=box(shower,0,0,0,.018,.147,.016,"Pearl")
		drop.rotation.z=-.21


func run_picture(delta):
	daybreak=move_toward(daybreak,1. if address.voices&1 else 0.,delta*.54)
	sun.position.y=1.79+1.27*daybreak
	sun.position.x=-2.11+.67*daybreak
	if address.voices&2:
		rail_time+=delta
	miniature.position=Vector3(2.39*sin(rail_time*.91+1.08),1.379+.018*accents[1],-3.63)
	shower.visible=bool(address.voices&4)
	if shower.visible:
		wet_time+=delta
		for j in shower.get_child_count():
			var fall=fposmod(j*.179+wet_time*(.85+.051*(j%5)),1.)
			shower.get_child(j).position=Vector3(-2.62+fposmod(j*2.72,5.59)-fall*.45,3.52-fall*2.05,-3.51)
	for j in 3:
		parts[j].rotation.x=lerpf(parts[j].rotation.x,.55 if address.voices&(1<<j) else -.35, minf(1.,12.*delta))
