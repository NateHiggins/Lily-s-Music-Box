extends "res://showcase/ink_stage.gd"

func build():
	instrument(Vector3(-5.24,19.355,-6.7),2.46,1.04,"Aeolian")
	# Include the sweeping gloves, horns and the rain stand, in organ space.
	var shell=guard(lead.position+lead.basis.z*.14,Vector3(2.31,2.48,1.51),lead.rotation.y)
	conductor.demo.organ_case=shell
	guard(lead.transform*Vector3(1.65,0,0),Vector3(1.13,.81,.43),lead.rotation.y)
	contact(lead,Vector3(0,0,.175),2.45,1.64)
	var telescope=conductor.demo._scope
	var iris=act("Objective",Vector3.ZERO)
	iris.global_transform=telescope.global_transform
	var white=ball(iris,0,1.53,.69,.229,.229,.072)
	var pupil=ball(iris,0,1.53,.728,.128,.128,.041,"Black")
	ball(pupil,.18,.21,.43,.22,.22,.24)
	var rooster=act("Vane",Vector3(-8.6,23.95,-5.7),1.46)
	bar(rooster,Vector3.ZERO,Vector3.UP*.78,.038)
	var bird=cast(rooster,"Cock",Vector3.UP*.77)
	box(bird,0,0,0,1.31,.033,.035,"Pearl")
	ball(bird,0,.21,0,.52,.37,.27,"Black")
	ball(bird,.2,.41,0,.27,.29,.22)
	for i in 3:
		ball(bird,.11+i*.062,.554,0,.074,.13,.065,"Black")
		ball(bird,-.25-i*.073,.324,0,.1,.31+i*.04,.077).rotation.z=.55+i*.21
	face(bird,.22,.435,.103,1.28)
	var beak=box(bird,.377,.378,0,.14,.052,.084,"Gold")
	# [was scoping, lowered at, last sight line, where the player stood].
	var sight=[false,-99.,Vector3.FORWARD,Vector3.ZERO]
	cues.append(func():
		iris.visible=telescope.visible
		var blink=lerpf(.07,1.,smoothstep(.01,.115,absf(fposmod(age,3.6)-.13)))
		white.scale.y=.229*blink
		pupil.scale.y=.128*blink
		pupil.position.x=clampf(iris.to_local(get_viewport().get_camera_3d().global_position).x*.02,-.04,.04)
		pupil.position.y=1.53
		# On lowering, the lens keeps looking where the player just looked.
		var demo=conductor.demo
		if demo._scoping:
			sight[2]=-get_viewport().get_camera_3d().global_basis.z
		elif sight[0]:
			sight[1]=age
			sight[3]=demo.player.global_position
		sight[0]=demo._scoping
		if not demo._scoping and age-sight[1]<4. and demo.player.global_position.distance_to(sight[3])<1.5:
			var line=iris.global_basis.inverse()*sight[2]
			pupil.position.x=clampf(line.x*.05,-.04,.04)
			pupil.position.y=1.53+clampf(line.y*.05,-.03,.03)
		bird.rotation.y=PI+wind*2.*sin(age*3.)
		bird.rotation.z=.32*wind*sin(age*11.)
		beak.rotation.z=-.51*phrase)
	_weather_cast()
	_cascade()


func _weather_cast():
	var host=conductor.demo
	var spin=[0.,0.]
	var dance=act("Dervish",Vector3(1.6,24.83,-3.16))
	bar(dance,Vector3.ZERO,Vector3.UP*.59,.049)
	cast(dance,"Parasol",Vector3.UP*.65,.51)
	face(dance,0,.968,.027,2.)
	for i in 3:
		var spoke=cast(dance,"Axis",Vector3.UP*.84,1.,TAU*i/3.)
		bar(spoke,Vector3.ZERO,Vector3.RIGHT*.53,.035)
		ball(spoke,.54,0,0,.175,.169,.21)
	var gauge=cast(lead.get_node("Organ"),"Clock",Vector3(0,.568,.374),.416)
	for side in [-1,1]:
		var pointer=bar(gauge,Vector3(0,0,.094*side+.18),Vector3(0,.406,.094*side+.18),.038)
		cues.append(func():pointer.rotation.z=side*(.49+.68*sin(b*PI*.5+side)+wind))
	var catcher=cast(lead,"Pipe",Vector3(.91,.326,0),Vector3(1.4,.85,1.4))
	var gong=cast(lead,"DiscGold",Vector3(1.13,.56,.008),.326)
	bar(lead,Vector3(1.13,.13,0),Vector3(1.13,.56,0),.026)
	var bell=chime(gong,1046.50)
	var last_pour=[-1.]
	var hammer=bar(lead,Vector3(.91,.326,0),Vector3(.91,.663,0),.025)
	ball(hammer,0,1.,0,2.82,.21,2.82)
	var straw=bar(catcher,Vector3(0,.88,0),Vector3(.14,1.23,0),.026,"Black")
	var drop=ball(catcher,.15,1.42,0,.071,.093,.071)
	var bolt=act("Lightning",Vector3(4.,19.355,-9.))
	cast(bolt,"Standard",Vector3.ZERO)
	bar(bolt,Vector3.UP*2.,Vector3.UP*3.3,.038,"Pearl")
	face(bolt,0,2.,.054,2.5)
	cast(bolt,"Lip",Vector3(0,1.85,.068),.31)
	var smoke=cast(bolt,"Singe",Vector3.UP*3.3)
	notes(smoke,Vector3.ZERO,.54,true)
	var maestro=act("Aerial",Vector3(-6.74,19.355,-6.33),1.,2.6)
	cast(maestro,"Standard",Vector3.ZERO)
	face(maestro,0,1.94,.096,2.4)
	# [watched since, flourish at, may play again, looked away since].
	var regard=[-1.,-99.,true,-1.]
	cues.append(func():
		var demo=conductor.demo
		var own=demo.ready_for_input and preload("res://showcase/input_device.gd").player_view(demo.player.camera) and not demo._scoping and not demo._roof_panel.visible and not (is_instance_valid(demo.pause_card) and demo.pause_card.visible)
		var head=maestro.position+Vector3.UP*1.7
		var held=own and eye.distance_to(head)<14. and watching.dot(eye.direction_to(head))>.978
		if held:
			regard[3]=-1.
			if regard[0]<0.:regard[0]=age
			if regard[2] and age-regard[0]>3.:
				regard[1]=age
				regard[2]=false
		else:
			regard[0]=-1.
			if regard[3]<0.:regard[3]=age
			if age-regard[3]>5.:regard[2]=true
		# One flourish to the watcher, then back to the organ.
		var play=(age-regard[1])/1.2
		var to=eye-maestro.position
		maestro.rotation.y=2.6+(sin(PI*play)*.6*wrapf(atan2(to.x,to.z)-2.6,-PI,PI) if play<1. else 0.))
	for side in [-1,1]:
		var glove=arm(maestro,Vector3(.034*side,1.69,0),side,.54)
		bar(glove,Vector3(.14,0,0),Vector3(.53,1.,0),.048,"Pearl")
		var gargoyle=act("Sentinel",Vector3(-3.+4.*side,19.83,-12.25),.54)
		ball(gargoyle,0,.22,0,.68,.69,.66,"Black")
		face(gargoyle,0,.29,.33,3.)
		for s in [-1,1]:
			ball(gargoyle,s*.25,.47,0,.135,.334,.18,"Nickel").rotation.z=-s*.42
		var feeler=arm(gargoyle,Vector3.ZERO,-side,.74)
		# [unseen since, may move again]. The pose only changes off screen.
		var vigil=[-1.,true]
		cues.append(func():
			var demo=conductor.demo
			var cam=get_viewport().get_camera_3d()
			var own=demo.ready_for_input and cam==demo.player.camera and not demo._scoping and not demo._roof_panel.visible and not (is_instance_valid(demo.pause_card) and demo.pause_card.visible)
			var facing=watching.dot(eye.direction_to(gargoyle.position+Vector3.UP*.2))
			if not own or facing>.15 or cam.is_position_in_frustum(gargoyle.global_position):
				# Seen, or a cut, scope or panel is up. Hold still and re-arm
				# only on a clear look from the player's own eye.
				vigil[0]=-1.
				if own and facing>.5:vigil[1]=true
			elif vigil[1]:
				if vigil[0]<0.:vigil[0]=age
				if age-vigil[0]>3.:
					var to=eye-gargoyle.position
					gargoyle.rotation.y=atan2(to.x,to.z)
					gargoyle.rotation.z=.24*side*(1. if is_zero_approx(gargoyle.rotation.z) else 0.)
					vigil[1]=false
			glove.position=Vector3(side*(.54+.17*lift),1.85+.24*sin(b*PI+side)+.29*snap,.09)
			glove.rotation.z=side*(.38*lift-.3)-.83*cover+.68*sin((age-release_at)*16.)*exp(-4.*(age-release_at))
			var play=(age-regard[1])/1.2
			if play<1.:
				glove.position+=Vector3(side*.12,.34,.38)*sin(PI*play)
				glove.rotation.z+=side*.9*sin(TAU*play)
			var edge=smoothstep(9.,12.,-eye.z)
			gargoyle.rotation.x=.68*edge-.56*float("eclipse" in weather)
			feeler.visible="fog" in weather or edge>.4
			feeler.position.y=.37+lift*.32)
	var ladder=act("MoonLadder",Vector3(-9.5,19.355,-6.54),1.,2.97)
	for s in [-1,1]:box(ladder,s*.266,2.,0,.047,4.,.07)
	for i in 13:box(ladder,0,.18+i*.31,0,.52,.062,.078,"Pearl")
	face(ladder,0,4.,0,2.3)
	for i in 5:
		var pigeon=act("Alderman",Vector3(-6.3+i*.42,19.87,-12.23),.38,(-1 if i%2 else 1)*.66)
		ball(pigeon,0,.23,0,.42,.59,.67,"Nickel")
		ball(pigeon,0,.58,.22,.39,.41,.38,"Black")
		face(pigeon,0,.63,.375,1.89)
		box(pigeon,0,.53,.464,.126,.074,.2,"Gold")
		var cap=cast(pigeon,"Hat",Vector3(0,.742,.207),.43)
		var wing=ball(pigeon,.18,.29,0,.135,.28,.65)
		var home=pigeon.position
		var sing=ball(pigeon,0,.471,.489,.096,.027,.053,"Black")
		cues.append(func():
			var alarm=0.
			if is_instance_valid(host._bot):alarm=1.-smoothstep(1.,3.7,to_local(host._bot.global_position).distance_to(home))
			pigeon.position=home+Vector3((i-2)*.49,2.+.19*sin(13.*age+i),-1.4)*alarm
			pigeon.rotation.x=.12*sin(b*PI+i)-.43*float("meteor" in weather)
			cap.position.y=.742+.14*pulse
			var answer=conductor.harmony.y if i%2 else conductor.lips.y
			sing.scale.y=.011+answer*.109
			pigeon.rotation.z=.19*answer*sin(i+PI*b)
			wing.rotation.z=alarm*sin(age*16.)*1.47+.31*answer)
	var snow=cast(lead,"Parasol",Vector3(0,2.61,0),1.72)
	var aurora=cast(lead,"Ribbon",Vector3(0,2.3,-.42))
	for j in 14:
		var ribbon=cast(aurora,"Bellows",Vector3((j-7)*.135,0,0),Vector3(.117,.7,.083))
		cues.append(func():ribbon.scale.y=.73+.31*sin(b*1.54+j*.63))
	var moon=act("Polisher",Vector3.ZERO,.86)
	face(moon,0,0,0,2.)
	var wipe=arm(moon,Vector3(.18,-.11,0),-1,.43)
	ball(wipe,-.23,0,0,.44,.47,.22,"Nickel")
	var tailor=act("Tailor",Vector3(-49,41,-70),4.)
	for j in 6:ball(tailor,j*.45,.18*sin(j),0,.93,.74,.56)
	var needle=arm(tailor,Vector3(.05,0,0),1,.8)
	bar(needle,Vector3(.19,-.38,0),Vector3(.19,.63,0),.033)
	for i in 10:
		var stitch=bar(tailor,Vector3(i*.217,-.12,.3),Vector3(.094+i*.217,.105,.3),.034)
		cues.append(func():
			stitch.visible=fposmod(b*.23,2.3)>i*.217)
	var shadow=act("Tomorrow",Vector3(-2.14,19.39,-7.3),1.)
	face(shadow,0,.053,.37,2.45).rotation.x=-PI*.5
	ball(shadow,0,0,0,.57,.015,1.43,"Black")
	var wave=arm(shadow,Vector3.ZERO,1,.61)
	cues.append(func():
		var speed=conductor.speed
		var rush=4. if absf(speed)>=3600. or host._travel_age>=0 else 1.
		snow.visible="snow" in weather or "hail" in weather
		aurora.visible="aurora" in weather
		spin[0]+=(age-spin[1])*signf(speed)*(.8+wind*4.)*rush
		spin[1]=age
		dance.rotation.y=spin[0]
		dance.rotation.z=.16*wind*sin(age*4.) if speed!=0 else 0.
		drop.visible=rain or "snow" in weather or speed<0
		drop.position.y=1.23+.49*fposmod(age*-signf(speed)*1.5,1.)
		straw.rotation.z=.19*lift
		var pour=fposmod(b,4.)
		var tip=(smoothstep(3.25,3.92,pour) if pour>2. else 1.-smoothstep(.09,.82,pour)) if rain else 0.
		if rain and pour<last_pour[0] and last_pour[0]>3.5 and not host._scoping and not host._touring:bell.play()
		last_pour[0]=pour
		catcher.rotation.z=-.71*tip
		hammer.rotation.z=-.74*tip
		gong.rotation.y=sin(23.*pour)*exp(-4.*pour)*.53 if rain else 0.
		smoke.visible="lightning" in weather or "storm" in weather
		bolt.rotation.z=.19*float(smoke.visible)*sin(7.*age)
		ladder.scale.y=1.+.61*float("moon" in weather or "lunar" in weather)*(.5+.5*lift)
		shadow.visible=speed<0 or (speed==0 and fposmod(age,8.)<1.5)
		wave.position.y=.21+.13*lift
		wave.rotation.z=sin(7.*age)
		tailor.visible="cloud" in weather or "pileus" in weather or "nacreous" in weather
		needle.position=Vector3(fposmod(b*.23,2.3),.39*lift,.47)
		moon.visible=false
		if host._scoping and host.manager.sky:
			var direction=global_basis.inverse()*host.manager.sky.get_shader_parameter("moon_direction")
			moon.visible=direction.y>.01 and watching.dot(direction)>.999 and fposmod(age,11.)<2.
			moon.position=eye+direction*42.
			if moon.visible:moon.look_at(global_transform*eye,Vector3.UP,true)
			wipe.position=Vector3(.11+.177*lift,-.066,.053))

var cover := 0.
var canopy := Vector2.ZERO
var release_at := -10.

# The exposed lip spits one bead at the puddle every other beat.
# A covered gauge drains along the ribs instead, leaving the eyes open.
func _puddle(rack: Node3D) -> void:
	var pool := Node3D.new()
	pool.name="BlinkPool"
	rack.add_child(pool)
	pool.position=Vector3(2.07,.016,.274)
	var edge=ball(pool,.006,-.004,0,.49,.009,.29)
	var body=ball(pool,0,0,0,.46,.014,.264,"Black")
	ball(pool,-.153,0,.057,.235,.012,.172,"Black")
	ball(pool,.221,0,-.042,.067,.01,.055,"Black")
	ball(pool,.129,.009,.059,.078,.006,.013)
	ball(pool,.184,.009,.024,.032,.006,.012)
	var lids := Node3D.new()
	lids.name="Lids"
	pool.add_child(lids)
	lids.position=Vector3(-.035,.011,0)
	for side in [-1.,1.]:
		ball(lids,side*.049,0,0,.091,.016,.137)
		ball(lids,side*.049-.012,.01,-.017,.047,.011,.082,"Black")
		ball(lids,side*.049-.016,.017,-.041,.018,.009,.024)
	var bead=ball(pool,0,.38,0,.034,.073,.034)
	bead.name="Drip"
	var wake=cast(pool,"Hoop",Vector3(.043,.019,0))
	wake.rotation.x=-PI*.5
	pool.hide()
	cues.append(func():
		if not rain:
			if pool.visible:pool.hide()
			return
		pool.show()
		var phase=fposmod(b+.18,2.)
		var pulse_left=1.-smoothstep(.4,.9,cover)
		var hit=smoothstep(.46,.57,phase)*(1.-smoothstep(.66,.95,phase))*pulse_left
		var travel=minf(phase/.57,1.)
		bead.visible=phase<.57 and cover<.6
		if bead.visible:
			bead.position=Vector3(-.32,.63,-.16).lerp(Vector3(.043,.025,0),travel)
			bead.position.y+=.56*travel*(1.-travel)
			bead.scale.y=.041+.061*travel
		lids.scale=Vector3(1.21,1.,1.21-1.16*hit)
		body.scale.x=.46+.044*hit
		edge.scale.x=body.scale.x+.03
		wake.visible=phase>.55 and phase<1.16 and cover<.9
		if wake.visible:
			var wave=(phase-.55)/.61
			wake.scale=Vector3(.04+.316*wave,.034+.18*wave,.078*(1.-wave)+.004))


func _cascade():
	# First gauge overturns on beat four. Each downstream cup answers later.
	var rack=cast(lead,"Cascade",Vector3.ZERO)
	_puddle(rack)
	contact(lead,Vector3(1.74,0,0),1.48,.53)
	bar(rack,Vector3(.54,.12,0),Vector3(2.05,.12,0),.041,"Nickel")
	for i in 3:
		var pivot=Vector3(1.425+.28*i,.677-.242*i,0)
		var cup=cast(rack,"Cup",pivot)
		if i==1:
			for j in 8:
				var spray=ball(rack,0,0,0,.043,.073,.043)
				cues.append(func():
					var f=(age-release_at-.13-.027*j)/.64
					spray.visible=rain and cover<.5 and f>0. and f<1.
					if spray.visible:
						var ray=Vector3(.25+.039*(j%3),0,0).rotated(Vector3.UP,j*TAU/8.)
						spray.position=pivot+ray*f+Vector3.UP*(.17+1.47*f*(1.-f)-.24*f)
						spray.scale.y=.039+.06*absf(2.*f-1.))
		var water=cast(cup,"DiscPearl",Vector3.UP*.14,.197)
		water.rotation.x=-PI*.5
		bar(rack,Vector3(pivot.x,0,0),pivot,.048,"Gold")
		bar(rack,Vector3(pivot.x-.17,.12,0),pivot,.022,"Nickel")
		cast(rack,"DiscBlack",Vector3(pivot.x,.012,0),.189).rotation.x=PI*.5
		cast(rack,"DiscGold",pivot+Vector3.BACK*.09,.085)
		var lip=Vector3(1.456,1.,0.) if i==0 else pivot+Vector3(-.09,.384,0)
		var drops=[]
		for j in 5:drops.append(ball(rack,0,0,0,.036,.087,.038))
		cues.append(func():
			var t=fposmod(b+.13-.37*i,4.)
			var tip=smoothstep(.24,.44,t)*(1.-smoothstep(.55,.96,t))
			var flow=1. if i==0 else 1.-cover
			cup.rotation.z=-.99*tip*flow if rain else .047*sin(.9*b+i)
			if i==1 and rain:
				var impact=maxf(0.,age-release_at-.13)
				cup.rotation.z+=.54*sin(impact*18.)*exp(-4.*impact)
			water.visible=rain and flow>.35
			water.position.y=.045+.162*(smoothstep(.015,.32,t)-smoothstep(.36,.59,t))
			for j in drops.size():
				var f=(t-.036*j)/.26
				var bead=drops[j]
				bead.visible=rain and flow>.35 and f>0. and f<1.
				if bead.visible:
					bead.position=lip.lerp(pivot+Vector3.UP*.19,f*f)+Vector3(.039*sin(PI*f),.023*sin(PI*f),0.)
					bead.scale.y=.032+.054*f)
	# A visitor can hold their umbrella over the second cup. Keep the
	# upstream gauge in time and let the rain run off the two ribs.
	var answer=chime(rack,783.99)
	answer.position=Vector3(1.705,.55,0)
	for j in 6:
		var bead=ball(rack,0,0,0,.034,.065,.034)
		bead.hide()
		runoff_beads.append(bead)
		births.append(-1.)
		launches.append(Vector3.ZERO)
	for side in 2:
		var stain=contact(rack,Vector3.ZERO,.48,.34)
		stain.hide()
		wet_marks.append(stain)
		var glint=ball(rack,0,0,0,.1,.004,.018)
		glint.hide()
		glints.append(glint)
	cues.append(func():
		var host=conductor.demo
		var camera=host.player.camera
		var target=rack.to_global(Vector3(1.705,.54,0))
		var to=target-camera.global_position
		var ready=rain and camera.current and not host._scoping and not host._touring and not host._roof_panel.visible and host.gloves.gesture=="umbrella"
		var close=ready and to.length()<1.94 and -camera.global_basis.z.dot(to.normalized())>.971
		if close:
			canopy=camera.unproject_position(target)/camera.get_viewport().get_visible_rect().size
		var previous=cover
		cover=move_toward(cover,1. if close else 0.,dt*3.7)
		if previous>=.5 and cover<.5 and ready:
			release_at=age
			answer.play())


# Sample the same two outer rib pixels used by the glove overlay. Once
# launched, each bead belongs to the room and cannot follow a camera pan.
var runoff_beads: Array[Node3D]=[]
var wet_marks: Array[Decal]=[]
var glints: Array[Node3D]=[]
var wet_at := [-10.,-10.]
var births := PackedFloat64Array()
var launches := PackedVector3Array()
var airborne := 0
var last_bead := -1

func runoff(camera:Camera3D, canvas:Transform2D, open:bool) -> void:
	if runoff_beads.is_empty():return
	var pouring:=open and rain and cover>.9 and camera.current
	if not pouring and airborne==0 and not wet_marks[0].visible and not wet_marks[1].visible:return
	var tick:=floori(age*12.)
	if pouring and tick!=last_bead:
		last_bead=tick
		var slot:=tick%runoff_beads.size()
		var bead:=runoff_beads[slot]
		var rim:=canvas*Vector2(-81. if slot%2 else 81.,-94.)
		var centre=lead.to_global(Vector3(1.705,.54,.19))
		var depth:float=-camera.to_local(centre).z
		bead.global_position=camera.project_position(rim,depth)
		births[slot]=age
		launches[slot]=bead.position
		bead.show()
	airborne=0
	for j in runoff_beads.size():
		var bead:=runoff_beads[j]
		if not bead.visible:continue
		if not rain:
			bead.hide()
			continue
		var t:float=age-births[j]
		var side:=j%2
		var start:=launches[j]
		bead.position=start+Vector3((-.88 if side else .88)*t,-.18*t-4.72*t*t,.19*t)
		bead.scale.y=.035+.11*t
		if bead.position.y>-.10:
			airborne+=1
			continue
		bead.hide()
		var stain:=wet_marks[side]
		wet_at[side]=age
		var point:=Vector3(bead.position.x,-.105,bead.position.z)
		stain.position=stain.position.lerp(point,.28) if stain.visible else point
		stain.show()
	for side in 2:
		var stain:=wet_marks[side]
		if not stain.visible:continue
		var since:float=age-wet_at[side]
		if not rain or since>1.8:
			stain.hide()
			glints[side].hide()
			continue
		stain.modulate.a=1.-smoothstep(.32,1.8,since)
		var glint:=glints[side]
		glint.position=stain.position+Vector3(-.11 if side else .11,.023,-.035)
		glint.scale.x=(.17-.052*smoothstep(0.,.15,since))*maxf(.001,stain.modulate.a)
		glint.scale.z=.024*maxf(.001,stain.modulate.a)
		glint.show()
		stain.size=Vector3(.47+.1*smoothstep(0.,.15,since),.04,.32)
