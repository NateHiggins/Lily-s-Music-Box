extends "res://showcase/ink_stage.gd"

var shock := 0.
func build():
	instrument(Vector3(8.85,.1,27.2),-2.82,1.03,"Orpheon")
	guard(lead.position,Vector3(1.63,1.7,.81))
	guard(Vector3(-7.62,.1,27.5),Vector3(1.31,1.5,.54))
	for x in [-5.34,-1.49,10.,11.28,16.6]:
		guard(Vector3(x,.1,26.96 if x>9. and x<12. else 25.96),Vector3(.32,1.05,.32))
	var floor_face=act("Nerves",Vector3.ZERO,1.,PI)
	var pair=face(floor_face,0,0,-1.62,8.)
	pair.rotation.x=-PI*.5
	var mouth=ball(floor_face,0,.096,-1.14,.83,.078,.31,"Black")
	var gasp=cast(floor_face,"Hoop",Vector3(0,.126,-1.14),Vector3(.85,.57,.46))
	gasp.rotation.x=-PI*.5
	var host=act("Lantern",Vector3(5.96,2.15,27.79),1.2,PI)
	bar(host,Vector3(0,.59,0),Vector3(0,1.,-.45),.027)
	face(host,0,.33,.221,1.89)
	cast(host,"Lip",Vector3(0,.177,.21),.256)
	var hat=cast(host,"Hat",Vector3(0,.59,0),.55)
	var welcome=arm(host,Vector3(.12,.23,0),1,.54)
	for s in [-1,1]:
		var glove=arm(floor_face,Vector3(s*1.5,0,-1.46),-s,1.4)
		var lamp=act("Standard",Vector3(10.64+s*.64,.12,26.96),1.08,PI)
		var shade=cast(lamp,"Lantern",Vector3.UP*2.)
		face(shade,0,.32,.22,2.)
		ball(shade,s*.18,.172,.153,.134,.08,.091,"Black")
		var umbrella=cast(shade,"Parasol",Vector3(.06,.78,0),1.15)
		cues.append(func():
			var person=1.-smoothstep(1.7,3.,eye.distance_to(lamp.position+Vector3.UP*1.5))
			lamp.rotation.z=s*(shock*.32-(1.-person)*(.142+.059*cos(b*PI*.5)))
			umbrella.visible=rain and s==1
			var brush=sin(19.*conductor.demo.street_scene.elapsed) if conductor.demo.street_scene.phase==2 else 0.
			glove.position=Vector3(s*(1.12-.63*shock+.13*brush),.18+shock*.37,-1.68+shock*.7+.19*brush)
			glove.rotation.z=s*(.38+shock*.86))
	cues.append(func():
		var scene=conductor.demo.street_scene
		var t=scene.elapsed
		shock=smoothstep(.47,1.55,t) if scene.phase==1 else (1.-smoothstep(.17,1.33,t)) if scene.phase==2 else 0.
		floor_face.visible=scene.phase in [1,2] and shock>.02
		floor_face.global_position=scene.landing+Vector3.UP*.065
		if scene.phase==2:
			var dent=scene.patch.get_blend_shape_value(0)
			var crest=scene.patch.get_blend_shape_value(1)
			floor_face.position.y+=-.78*dent+.4*crest
			pair.position.y=.05+.056*dent
		mouth.scale.z=.18+.43*shock
		gasp.scale.y=mouth.scale.z
		pair.scale.y=4.+5.*shock
		var bow=maxf(shock,1.-smoothstep(1.,3.,eye.distance_to(host.position)))
		host.rotation.x=bow*.41
		hat.position.y=.59+.21*bow
		hat.rotation.z=.54*bow
		welcome.position=Vector3(.48+.11*bow,.24+lift*.068-.29*bow,.14))
	_block()


func _block():
	var stoplight=act("Standard",Vector3(-5.34,.1,25.96),1.15,PI)
	box(stoplight,0,2.45,0,.45,1.,.36)
	for s in [-1,1]:
		var light=cast(stoplight,"DiscPearl",Vector3(0,2.45+s*.23,.197),.389)
		var talk=title(stoplight,"STOP" if s>0 else "GO",Vector3(0,2.45+s*.23-.064,.246),.29)
		talk.modulate=Color.BLACK
		face(stoplight,0,2.45+s*.23+.056,.22,1.86)
		cues.append(func():
			light.rotation.z=s*.22*lift
			talk.rotation.z=light.rotation.z
			talk.visible=signf(lift)==s or pulse>.7)
	var plug=act("Plug",Vector3(-1.49,.12,25.98),1.07,2.8)
	face(plug,0,.582,.132,1.86)
	for s in [-1,1]:
		var ear=ball(plug,s*.179,.629,0,.119,.274,.154,"Nickel")
		cues.append(func():ear.rotation.z=s*(.41+shock+.48*pulse))
	var tongue=ball(plug,0,.291,.255,.092,.17,.054)
	var drain=act("Grille",Vector3(-1.43,-.042,24.92),1.,PI)
	drain.rotation.x=-PI*.5
	face(drain,0,.18,.061,1.77)
	var leaf=ball(drain,0,0,0,.217,.08,.034)
	var vent=act("DiscBlack",Vector3(7.26,-.052,25.48))
	vent.rotation.x=-PI*.5
	var gentleman=act("Hat",Vector3(7.26,-.045,25.48),.96,PI)
	face(gentleman,0,-.11,.24,2.43)
	notes(gentleman,Vector3.UP*.46,.64)
	var steam=cast(gentleman,"Steam",Vector3.UP*.42)
	face(steam,0,.16,0,1.47)
	cues.append(func():
		var u=fposmod(b*.39,1.)
		steam.position=Vector3(.32*sin(PI*u),.48+u*1.22,0.)
		steam.scale=Vector3.ONE*(.11+sin(u*PI)))
	var puddle=act("DiscNickel",Vector3(9.23,-.025,24.8),Vector3(1.52,.83,.088))
	puddle.rotation.x=-PI*.5
	var mirror=cast(puddle,"Mitt",Vector3(0,0,.161),Vector3(.51,.8,.52))
	cues.append(func():
		var gulp=fposmod(b*.47,1.)
		leaf.position=Vector3(-.095+gulp*.45,-.89*gulp,.068)
		leaf.scale.y=.04+.102*gulp
		drain.scale.y=1.+.45*float(rain)+.23*pulse
		var traffic=conductor.demo.world.period_traffic
		var dodge=shock
		if is_instance_valid(traffic):
			for car in traffic._live:
				if car.phase=="street":
					var gap=absf(car.p*car.dir-traffic.to_local(plug.global_position).x)
					dodge=maxf(dodge,1.-smoothstep(1.,4.,gap))
		plug.scale.y=1.-.53*dodge+.053*pulse
		tongue.scale.y=.086+.21*float("heat" in weather or "sun" in weather)+.084*lift
		gentleman.position.y=-.455+.73*smoothstep(0.,.75,sin(age*1.5))
		gentleman.rotation.z=.166*lift
		mirror.rotation.z=.5+.64*lift
		puddle.visible=rain or eye.distance_to(puddle.position)<4.)
	var kiosk=act("News",Vector3(-7.62,.1,27.5),1.,PI)
	box(kiosk,0,.81,0,1.32,1.62,.53)
	title(kiosk,"EXTRA!",Vector3(0,1.41,.28),1.17)
	for i in 3:
		var paper=cast(kiosk,"Edition",Vector3(.416*(i-1),1.07,.32))
		for s in [-1,1]:
			var page=box(paper,s*.097,0,0,.188,.33,.018,"Pearl")
			for j in 4:box(page,0,.31-j*.17,.53,.79,.061,.22)
			cues.append(func():page.rotation.y=s*.68*sin(b*PI*2.+i))
		cues.append(func():
			var flight=fposmod(age*.19+i*.32,1.)
			paper.rotation.z=.39*sin(flight*PI)*sin(12.*age+i)
			paper.position.x=.416*(i-1)+.53*wind*sin(flight*PI*2.)
			paper.position.y=1.07+1.95*wind*sin(PI*flight)
			paper.position.z=.32+wind*sin(PI*flight))
	var plane=cast(kiosk,"AirMail",Vector3.ZERO)
	for s in [-1,1]:box(plane,.121*s,0,0,.242,.022,.446,"Pearl").rotation.z=.34*s
	var marquee=act("Chase",Vector3(14,3.16,27.76),1.,PI)
	for i in 17:
		var bulb=ball(marquee,(i-8)*.207,.14*cos((i-8)*.21),0,.08,.08,.08)
		cues.append(func():bulb.scale=Vector3.ONE*(.02+.064*smoothstep(-.64,.48,cos((i-4.*b)*TAU/5.))))
	var phone=act("Operator",Vector3(15.95,1.48,27.93),1.,PI)
	box(phone,0,0,0,.54,.82,.29)
	cast(phone,"Wheel",Vector3(0,-.088,.17),.38)
	var receiver=cast(phone,"Receiver",Vector3(0,.31,.154))
	face(receiver,0,.052,.037,2.1)
	var coils=[]
	for j in 13:coils.append(cast(phone,"Hoop",Vector3.ZERO,.097))
	var pail=act("Pipe",Vector3(-2.63,.13,27.48),Vector3(2.87,.36,2.87),PI)
	var mop=bar(pail,Vector3(0,.76,0),Vector3(0,5.,-.133),.05,"Pearl")
	cast(mop,"Grille",Vector3.UP,Vector3(3.8,.136,1.))
	var meter=act("Standard",Vector3(16.6,.11,25.87),.72,PI)
	cast(meter,"Clock",Vector3.UP*2.15,.69)
	var hand=bar(meter,Vector3(0,2.15,.067),Vector3(0,2.43,.067),.033)
	face(meter,0,1.841,.104,2.67)
	for i in 4:
		var window=act("Eyes",Vector3(-4.26+3.12*i,5.48,28.05),5.,PI)
		cues.append(func():window.visible=shock>.29)
	cues.append(func():
		plane.position=Vector3(2.5*sin(.72*age),2.41+.34*lift,.92+cos(.72*age)*.78)
		var ring=1.-smoothstep(1.,4.,eye.distance_to(phone.position))
		receiver.position.y=.31+.42*ring+.036*snap
		receiver.rotation.z=ring*1.2+.09*lift
		for j in coils.size():
			coils[j].position=Vector3(-.218,.02,.22).lerp(receiver.position+receiver.basis.x*-.224,j/12.)+Vector3(-.21,-.19,.2)*sin(PI*j/12.)
		mop.rotation.z=.143*sin(b*PI*.5)
		hand.rotation.z=1.42*sin(age*4.)+.29*lift)
