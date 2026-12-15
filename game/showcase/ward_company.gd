extends RefCounted
## A toy railway, conservatory and miniature theatre share a travelling company.
## All positions live inside the instanced shop, with no actors on the street.
var room
var scene
var ledger
var car
var flower
var bird
var tip
var wing
var handle
var wheels = []
var bells = []
var age = 0.
var time = -1.
var direction = 1
var score
var beat = 0
var sign
var next_stop
var lamps = []
var height
var phase


func pivot(parent, at):
	var obj = Node3D.new()
	parent.add_child(obj)
	obj.position = at
	return obj


func build(host, site, book):
	room = host
	scene = room.lodging - 3
	ledger = book
	phase = site.seed % 11 * .32
	height = [1.03,.68,1.2][scene]
	room.keepsake_at = Vector3(-6.25,1.13,1.54)
	var x = -6.25
	# Counterweight console at the front, low enough to see over.
	room.block(x,.47,1.38,.98,.94,.49,6)
	room.guard(Vector3(x,0,1.38),Vector3(1.,1.,.53))
	room.block(x,.96,1.38,1.09,.09,.54,2)
	for i in 3:
		room.block(x+.26*(i-1),.61,1.636,.205,.36,.034,0)
		lamps.append(room.ball(room,x+.26*(i-1),.61,1.665,.126,.126,.049,"Pearl"))
	handle = pivot(room,Vector3(x,1.,1.45))
	room.bar(handle,Vector3.ZERO,Vector3(0,.29,.05),.048,"Gold")
	room.ball(handle,0,.29,.05,.27,.14,.145,"Pearl")
	room.box(handle,0,.29,.05,.065,.152,.153)
	room.block(x,height*.5,-.13,4.23,height,1.63,6)
	room.guard(Vector3(x,0,-.13),Vector3(4.23,height,1.63))
	room.block(x,height,-.13,4.3,.074,1.68,2)
	for i in 13:
		room.block(x+.31*(i-6),height*.5,.695,.27,height*.74,.04,1 if scene!=2 else 4)
		room.block(x+.31*(i-6),height*.5,.728,.035,height*.56,.026,2)
	for rail in [.08,.41]:
		room.block(x,height+.075,rail,4.17,.043,.041,0)
	for i in 22:
		room.block(x+(i-10.5)*.19,height+.05,.24,.086,.032,.59,1)
	# Framed pilasters and houselights line the two approaches.
	for side in [-1,1]:
		var wall = -8.53 if side<0 else -3.95
		for i in (6 if side<0 else 4):
			var z = -1.03+i*.93
			room.block(wall,1.74,z,.1,3.48,.867,6)
			room.block(wall-side*.06,1.83,z,.048,2.99,.79,2)
			room.block(wall-side*.091,1.83,z,.031,2.9,.73,1)
			room.block(wall-side*.11,1.73,z,.025,2.38,.54,4)
			if i%2==1:
				room.block(wall-side*.17,2.45,z,.14,.44,.17,5)
				for end in [-1,1]:
					room.block(wall-side*.17,2.45+end*.23,z,.19,.077,.26,2)
	room.block(x,3.39,.26,4.42,.47,.13,6)
	for edge in [-1,1]:
		room.block(x,3.39+edge*.228,.34,4.42,.028,.05,2)
	for i in 3:
		room.block(x,3.7,i*1.62,4.84,.17,.16,1)
	match scene:
		0:
			# A model block of flats lit for the last train.
			for i in 10:
				var floors = 1+posmod(site.seed+i*i+3*i,5)
				var bx = x+.398*(i-4.5)
				room.block(bx,height+.15*floors,-.62,.38,.3*floors,.49,0 if i%2 else 1)
				room.block(bx,height+.3*floors,-.62,.398,.06,.54,2)
				for j in floors:
					for side in [-.08,.08]:
						room.block(bx+side,height+.12+j*.3,-.368,.072,.139,.035,5 if (i+j)%3 else 4)
		1:
			room.block(x,1.96,-1.15,3.5,2.54,.12,6)
			# Light wells and tiered trays with climbing canes.
			for side in [-1,1]:
				for j in 3:
					var bx = x+side*(1.01+j*.4)
					room.block(bx,1.91,-.91,.043,2.47,.048,2)
					room.block(bx,1.01+.13*j,-.44,.38,.65+.26*j,.68,1)
					for k in 5:
						room.block(bx,1.46+.25*j+.19*k,-.49,.043,.38,.04,2)
						room.ball(room,bx+.088*(-1 if k%2 else 1),1.46+.25*j+.19*k,-.49,.26,.106,.146,"Pearl").rotation.z=.52 if k%2 else -.52
			for j in 6:
				room.block(x,3.38,-1.13+j*.44,4.5,.061,.047,2)
		2:
			# Proscenium, velvet returns, footlights and a ribbed sounding board.
			room.block(x,2.34,-1.04,4.3,2.35,.17,0)
			room.block(x,2.34,-.93,3.2,1.94,.09,6)
			for side in [-1,1]:
				for i in 7:
					room.block(x+side*(1.31+.133*i),2.32,-.68+.068*(i%2),.148,2.23,.24,4 if i%2 else 6)
			for i in 15:
				room.block(x+.28*(i-7),3.23,-.46,.286,.4+.12*cos(i*.9),.34,4)
				room.ball(room,x+.27*(i-7),1.27,.654,.088,.088,.088,"Gold")
	sign = room.signboard("",Vector3(x,3.39,.36),3.8)
	sign.pixel_size = .0041
	car = pivot(room,Vector3.ZERO)
	room.box(car,0,.21,0,.94,.31,.41)
	room.box(car,0,.23,.214,.83,.18,.025,"Pearl")
	room.box(car,-.28,.49,0,.32,.33,.385)
	room.box(car,-.28,.5,.194,.21,.206,.028,"Pearl")
	room.box(car,-.28,.68,0,.46,.067,.51)
	room.box(car,.27,.46,0,.11,.19,.143)
	room.box(car,.27,.56,0,.18,.059,.186)
	room.face(car,.1,.248,.248,1.26)
	for i in [-1,0,1]:
		var wheel = pivot(car,Vector3(.305*i,.127,.218))
		wheels.append(wheel)
		room.ball(wheel,0,0,0,.257,.257,.084)
		room.ball(wheel,0,0,.035,.19,.19,.049,"Pearl")
		room.box(wheel,0,0,.066,.024,.184,.019)
	flower = pivot(room,Vector3.ZERO)
	room.box(flower,0,.39,0,.041,.78,.041)
	for j in 2:
		room.ball(flower,.127*(1-j*2),.33+j*.15,0,.36,.134,.109).rotation.z=.53-j*1.06
	tip = pivot(flower,Vector3(0,.85,0))
	for i in 9:
		var a = TAU*i/9.
		room.ball(tip,.31*cos(a),.31*sin(a),0,.36,.18,.1,"Pearl").rotation.z=a
	room.ball(tip,0,0,0,.49,.49,.18)
	room.face(tip,0,.036,.105,1.45)
	bird = pivot(room,Vector3.ZERO)
	room.ball(bird,0,0,0,.66,.42,.4,"Black")
	room.ball(bird,.205,.225,0,.4,.41,.355,"Black")
	room.face(bird,.22,.25,.17,1.22)
	room.ball(bird,.427,.175,.033,.22,.093,.162,"Gold")
	wing = pivot(bird,Vector3(.065,.04,.16))
	for i in 3:
		room.ball(wing,-.252,.014+i*.061,.017*i,.53,.123,.082,"Pearl").rotation.z=-.23*i
	for hz in [293.66,369.99,440.,587.33]:
		bells.append(room.chime(handle,hz))
	refresh()
	advance(0.)


func refresh():
	for i in 3:lamps[i].visible = ledger.has(i)
	car.visible = scene==0 or ledger.has(0)
	flower.visible = scene==1 or ledger.has(1)
	bird.visible = scene==2 or ledger.has(2)
	sign.text = ["ALL ABOARD","FIRST BLOOM","THE NIGHTINGALE"][scene] if ledger.size()<3 else "THE TRAVELLING COMPANY"


func start():
	ledger[scene] = ledger.get(scene,0)+1
	direction = 1 if ledger[scene]%2 else -1
	refresh()
	time = 0.
	beat = 0
	score = [[0,0,2,1,2],[0,1,2,3,2],[3,1,2,1,0]][scene].duplicate()
	if direction<0:score.reverse()
	if ledger.size()==3:score.append_array([0,1,2,3])
	return sign.text+"   •   "+str(ledger.size())+"/3"


func advance(delta):
	age += delta
	var t = 0.
	if time >= 0.:
		time += delta
		t = clampf(time/3.6,0.,1.)
		if beat<score.size() and time>=.33*beat:
			bells[score[beat]].play()
			beat+=1
		if t>=1.:time = -1.
	var bow = sin(PI*t)
	handle.rotation.x = .43 - 1.04*sin(PI*minf(t*6.,1.))
	var travel = direction*1.5*sin(TAU*t)
	car.position = Vector3(-6.25+travel,height+.103,.239)
	for wheel in wheels:wheel.rotation.z=-travel/.127
	flower.position = Vector3(-6.86 if scene==1 else -7.32,height+.04,-.245)
	flower.scale = Vector3(1.,.73+bow*.69,1.)*(1.26 if scene==1 else .94)
	tip.rotation.z = .15*sin(age*2.+phase)+direction*TAU*t
	# The bird answers the flower across the stage. Keep its flight on
	# the opposite side once they have joined the same performance.
	var flight = 1.12*cos(TAU*t)
	if flower.visible:
		flight = (.96 if scene==1 else .56)+.48*cos(TAU*t)
	bird.position = Vector3(-6.25+flight,height+.92+.32*bow+.061*sin(age*3.+phase),.23)
	bird.rotation.z = .17*sin(age*2.)+.29*direction*sin(TAU*t)
	wing.rotation.z = -.34-.17*sin(4.*age)-.98*bow*absf(sin(17.*time))
