extends "res://showcase/ink_stage.gd"

var shock := 0.
# The last resolved footfall on the street, in stage space.
var stride := Vector3.ZERO
var stride_at := -99.

func tread(world_point) -> void:
	stride=to_local(world_point)
	stride_at=age
func build():
	instrument(Vector3(8.85,.1,27.2),-2.82,1.03,"Orpheon")
	guard(lead.position+lead.basis.z*.14,Vector3(1.94,2.17,1.33),lead.rotation.y)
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
			# The street catches from below. Tips rise toward the falling player
			# and the sleeve enters the low side of the cuff.
			glove.basis=Basis(Vector3.BACK,-s*(.22+shock*.57))*Basis(Vector3.RIGHT,1.35+shock*.22))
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
	_sidewalk()
	_newsboat()
	_knocker()
	_ticket_taker()

# The attendant answers the pavement keys and waves walkers into the passage.
func _ticket_taker():
	var usher=act("TicketTaker",Vector3.ZERO,1.,PI)
	usher.visible=false
	box(usher,0,0,0,.88,.3,.3)
	ball(usher,0,.29,0,.39,.32,.36)
	face(usher,0,.3,.17,1.6)
	var cap=cast(usher,"Hat",Vector3(0,.44,0),.52)
	title(usher,"PLAY",Vector3(0,0,.16),.84).double_sided=false
	var back=title(usher,"STREET",Vector3(0,0,-.16),.83)
	back.rotation.y=PI
	back.double_sided=false
	bar(usher,Vector3(0,-1.61,0),Vector3(0,-.13,0),.036,"Gold")
	box(usher,0,-1.59,0,.53,.08,.39)
	guard(Vector3(11.53,0.,30.08),Vector3(.92,2.12,.42))
	var wave=arm(usher,Vector3(-.45,.03,0),-1,.72)
	cues.append(func():
		var scene=conductor.demo.street_scene
		if not is_instance_valid(scene):return
		usher.visible=true
		usher.position=scene.gateway+Vector3(-2.47,1.65,1.7)
		var greet=1.-smoothstep(2.,7.,eye.distance_to(usher.position))
		var hop=1.-smoothstep(.03,.51,age-last_answer)
		cap.position.y=.44+.23*hop+.09*greet
		wave.position=Vector3(-.73-.13*greet,.13+.26*greet*sin(PI*b),.14)
		wave.rotation.z=.35+.48*greet*cos(PI*b))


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
		# A footfall beside the grate flips the leaf out of the gulp.
		var hop=(age-stride_at)/.6
		if hop<1. and stride.distance_to(drain.position)<1.5:
			leaf.position.z+=.19*sin(PI*hop)
			leaf.position.y*=1.-sin(PI*hop)
			leaf.rotation.z=TAU*hop
			drain.scale.y+=.38*sin(PI*hop)
		else:leaf.rotation.z=0.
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
		# Step in the puddle and the reflection slaps the sole from below.
		var slap=(age-stride_at)/.6
		var met=sin(PI*slap) if slap<1. and Vector2(stride.x-puddle.position.x,stride.z-puddle.position.z).length()<.7 else 0.
		mirror.position.z=.161+.27*met/puddle.scale.z
		mirror.scale=Vector3(.51,.8,.52)*(1.+.3*met)
		puddle.scale=Vector3(1.52*(1.+.22*met),.83*(1.+.22*met),.088)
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
		cues.append(func():
			bulb.scale=Vector3.ONE*(.02+.064*smoothstep(-.64,.48,cos((i-4.*b)*TAU/5.)))
			# The sign faces the street, so its bulbs count against the keys.
			var head=(age-chase_at)/(chase_step*.25)-1.5
			var place=float(16-i) if chase_dir>0 else float(i)
			var glow=maxf(0.,1.-absf(place-head)/1.5) if head<18. else 0.
			bulb.scale+=Vector3.ONE*.09*glow)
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

var struck := -1
var struck_at := -5.
var pavement_bell
var answers := 0
var calls := []
var last_answer := -10.
# A walked run along the keys: direction, strikes so far and their total gap.
var run_dir := 0
var run_count := 0
var run_gap := 0.
var chase_at := -99.
var chase_dir := 1
var chase_step := .4

# The pressed edge throws one short fan. Three slots cover overlapping
# strides. The dormant row has no visible instances or per-key clocks.
const SPRAY_SLOTS := 3
const SPRAY_BEADS := 7
var seam_water := MultiMeshInstance3D.new()
var sprays := PackedVector3Array()
var next_spray := 0

func _water_setup():
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=conductor.parts.BallPearl[0]
	batch.instance_count=SPRAY_SLOTS*SPRAY_BEADS
	batch.visible_instance_count=0
	seam_water.name="SeamWater"
	seam_water.multimesh=batch
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://showcase/seam_water.gdshader")
	seam_water.material_override=finish
	seam_water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seam_water.hide()
	add_child(seam_water)
	cues.append(_water_tick)

func _water_clear():
	sprays.clear()
	next_spray=0
	seam_water.multimesh.visible_instance_count=0
	seam_water.hide()

func _water_tick():
	if sprays.is_empty():return
	if not rain:
		_water_clear()
		return
	var count:=0
	for splash in sprays:
		var elapsed:=age-splash.y
		if elapsed<0. or elapsed>.43:continue
		for j in SPRAY_BEADS:
			var span:=.32+.034*(j%4)
			var t:float=(elapsed-.009*(j%3))/span
			if t<0. or t>=1.:continue
			var side:float=(j-3)*.333
			var height:=.146+.052*((j+1)%3)
			var spot:=Vector3(splash.x+splash.z*(.235+.31*t),.171+height*4.*t*(1.-t),25.62+side*(.133+.26*t))
			var velocity:=Vector3(.31*splash.z,4.*height*(1.-2.*t),.26*side)
			var width:float=(.032+.007*(j%3))*(1.-smoothstep(.72,1.,t))
			var scale_v:=Vector3(width,width*(1.1+1.45*absf(2.*t-1.)),width)
			var tilt:=Basis(Quaternion(Vector3.UP,velocity.normalized()))
			seam_water.multimesh.set_instance_transform(count,Transform3D(tilt.scaled_local(scale_v),spot))
			count+=1
	if count==0:
		_water_clear()
		return
	seam_water.multimesh.visible_instance_count=count
	seam_water.show()

func strike(world_point, wet:=false, velocity:=Vector3.ZERO) -> bool:
	var local=to_local(world_point)
	var index=roundi((local.x-5.68)/.5)
	if index<0 or index>=17 or absf(local.z-25.62)>.32 or absf(local.y)>.26:return false
	if wet:
		var across:float=(global_basis.inverse()*velocity).x
		var direction:=signf(across) if absf(across)>.1 else (1. if index%2==0 else -1.)
		var pulse_at:=Vector3(5.68+index*.5,age,direction)
		if sprays.size()<SPRAY_SLOTS:sprays.append(pulse_at)
		else:sprays[next_spray]=pulse_at
		next_spray=(next_spray+1)%SPRAY_SLOTS
	# Four keys in a row the same way, each within 1.2 s, send the
	# marquee once along the block at the walker's own tempo.
	var way=signi(index-struck) if run_count>0 and struck>=0 and age-struck_at<=1.2 else 0
	if way!=0 and way==run_dir:
		run_count+=1
		run_gap+=age-struck_at
	elif way!=0:
		run_dir=way
		run_count=2
		run_gap=age-struck_at
	else:
		run_dir=0
		run_count=1
		run_gap=0.
	if run_count>=4:
		chase_at=age
		chase_dir=run_dir
		chase_step=clampf(run_gap/3.,.15,1.2)
		run_dir=0
		run_count=0
	struck=index
	struck_at=age
	pavement_bell.position=Vector3(5.68+index*.5,.15,25.62)
	pavement_bell.pitch_scale=pow(2.,[0,2,4,7,9,12,14,16,19][mini(index,16-index)]/12.)
	pavement_bell.play()
	# Keep the player's rhythm across the response delay.
	calls.append([age+.35,index,pavement_bell.pitch_scale])
	return true

func _sidewalk():
	_water_setup()
	pavement_bell=chime(self,261.63)
	visibility_changed.connect(func():
		if not visible:
			_water_clear()
			calls.clear()
			run_dir=0
			run_count=0
			chase_at=-99.
			reply_key=-1
			last_answer=-10.
			struck=-1)
	var answer=chime(lead,523.26)
	answer.position=Vector3.UP*1.42
	answer.max_polyphony=3
	var in_flight=[]
	for j in 4:
		var note=act("Quaver",Vector3.ZERO)
		in_flight.append(note)
	var sung=cast(lead,"Quaver",Vector3.ZERO)
	cues.append(func():
		while not calls.is_empty() and calls[0][0]<=age:
			var call_at=calls.pop_front()
			if age-call_at[0]>.34:continue
			answer.pitch_scale=call_at[2]
			answer.play()
			answers+=1
			reply_key=roundi((16-call_at[1])*.75)
			last_answer=age
		for j in in_flight.size():
			var note=in_flight[j]
			note.visible=j<calls.size()
			if not note.visible:continue
			var call_at=calls[j]
			var t=clampf(1.-(call_at[0]-age)/.35,0.,1.)
			var start=Vector3(5.68+.5*call_at[1],.21,25.62)
			var key=roundi((16-call_at[1])*.75)
			var glove=lead.transform*Vector3((key-6)*.095,1.21,.56)
			note.position=start.lerp(glove,t)+Vector3.UP*.34*sin(t*PI)
			note.rotation.y=PI
			note.rotation.z=.38*sin(t*TAU)
			note.scale=Vector3.ONE*minf(.12+.17*sin(t*PI),.136*eye.distance_to(note.position))
		var t=age-last_answer
		reply_strength=1.-smoothstep(.08,.32,t)
		if t>.32:reply_key=-1
		sung.visible=t<.58
		if sung.visible:
			sung.position=Vector3(.64*sin(3.*t),1.43+t*1.65,.48)
			sung.rotation.z=.34*sin(t*11.)
			sung.scale=Vector3.ONE*(.21+.45*sin(t*5.4)))
	# Keep the walking surface flat. The painted tops bend on a travelling wave.
	for i in 17:
		var tile=act("Paver",Vector3(5.68+i*.5,.145,25.62))
		var hinge=tile.position
		var pip=cast(tile,"DiscPearl",Vector3(0,.035,0),.101)
		pip.rotation.x=-PI*.5
		var stripe=box(tile,.09,.035,0,.084,.008,.023,"Pearl")
		cues.append(func():
			var t=conductor.fall_age-i*.108
			var ring=sin(TAU*clampf(t/.81,0.,1.))*exp(-2.*maxf(0.,t))
			var since=age-struck_at
			var foot=(1.-smoothstep(.06,.37,since)) if i==struck else 0.
			if struck>=0:
				var echo=since-abs(i-struck)*.072
				if echo>0. and echo<.36:ring+=.23*sin(PI*echo/.36)*exp(-.42*abs(i-struck))
			tile.position.y=hinge.y+maxf(0.,ring)*.226-.044*foot
			tile.rotation.z=ring*.55+.044*foot*lift
			tile.scale.y=1.+.24*ring
			pip.scale=Vector3.ONE*(.061+.127*maxf(0.,ring)+.043*foot)
			stripe.rotation.y=.47*ring)
	var signboard=get_node("Chase")
	var home=signboard.position
	cues.append(func():
		var arrival=clampf((conductor.fall_age-1.72)/.64,0.,1.)
		signboard.position.y=home.y+.174*sin(PI*arrival))

func _newsboat():
	var stand=act("Stand",Vector3(-6.34,.126,27.06),1.,PI)
	guard(stand.position,Vector3(.4,.81,.4))
	contact(stand,Vector3.ZERO,.8,.63)
	for i in 2:
		var hoop=cast(stand,"Hoop",Vector3.UP*(.11+.47*i),.396)
		hoop.rotation.x=PI*.5
	for s in [-1,1]:
		bar(stand,Vector3(s*.167,0,0),Vector3(s*.167,.59,0),.034)
		bar(stand,Vector3(0,.06,0),Vector3(s*.178,.93,0),.041,"Gold")
		cast(stand,"Parasol",Vector3(.162*s,.51,0),Vector3(.215,1.15,.215))
	var mask=ball(stand,0,.735,.062,.396,.304,.281,"Black")
	face(stand,0,.769,.203,2.04)
	var mitt=arm(stand,Vector3(.138,.59,.18),1,.53)
	var paper=cast(stand,"Gazette",Vector3.ZERO)
	var boat=cast(stand,"Skiff",Vector3.ZERO)
	var sail=cast(boat,"Sail",Vector3.ZERO)
	for s in [-1,1]:
		var bow=cast(boat,"Hull",Vector3(0,0,s*.023))
		bow.rotation.x=s*.46
	var wake=cast(stand,"Hoop",Vector3.ZERO,Vector3(1.1,.43,.21))
	wake.rotation.x=-PI*.5
	cues.append(func():
		var t=fposmod(b,16.)
		var gust=rain or wind>.5 or fposmod(b,48.)<16.
		var handoff=get_node("News").position+Vector3(0,1.07,-.32)
		var fly=smoothstep(0.,3.,t)
		var crease=smoothstep(3.,4.16,t)
		var launch=smoothstep(4.2,6.4,t)
		var sail_out=smoothstep(6.,13.,t)
		var grab=Vector3(.46,.94,.331)
		paper.visible=gust and t<4.17
		paper.position=stand.transform.affine_inverse()*handoff
		paper.position=paper.position.lerp(grab,fly)+Vector3(0,1.21*sin(PI*fly),.15*sin(PI*fly))
		paper.rotation.z=.37*sin(fly*TAU*2.)
		paper.scale=Vector3(.84,.84*(1.-.98*crease),1.)
		mask.rotation.z=-.12*lift
		mitt.position=Vector3(.295,.87,.28)+Vector3(.014,.28*sin(PI*fly)-.134*crease,.06*crease) if gust else Vector3(.294,.52+.041*lift,.08)
		mitt.rotation.z=.67*sin(PI*crease)+.131*lift
		boat.visible=gust and t>3. and t<13.
		boat.position=grab.lerp(Vector3(.24,.058,1.192),launch)+Vector3(-2.82*sail_out,.32*sin(PI*launch)+.02*lift,.09*sail_out)
		boat.rotation.z=.137*lift
		boat.scale=Vector3.ONE*(.012+.8*crease*(1.-smoothstep(12.,13.,t)))
		sail.rotation.x=1.45*(1.-crease)
		wake.visible=boat.visible and launch>.99
		wake.position=Vector3(boat.position.x,.043,boat.position.z)
		wake.scale.x=.7+.23*pulse
		# A step at the kerb sends one cross wave under the paper hull.
		var since=age-stride_at
		var hull=stand.transform*boat.position
		if wake.visible and since<1.2 and Vector2(stride.x-hull.x,stride.z-hull.z).length()<1.4:
			var rock=exp(-since*3.)*sin(since*14.)
			boat.rotation.z+=.55*rock
			boat.position.y+=.05*absf(rock)
			wake.scale.x+=.6*exp(-since*3.))

func _knocker():
	var door=act("Escutcheon",Vector3(4.027,1.74,28.033),.91,PI)
	box(door,0,0,0,.34,.492,.085)
	cast(door,"DiscGold",Vector3(0,.06,.058),.314)
	face(door,0,.104,.089,2.16)
	var hoop=cast(door,"Hoop",Vector3(0,-.114,.14),.246)
	var horn=cast(door,"Cornet",Vector3(0,-.026,.121))
	var puff=cast(door,"Chorus",Vector3.ZERO)
	notes(puff,Vector3.ZERO,.58)
	for side in [-1,1]:
		var cheek=ball(door,.102*side,-.006,.103,.059,.06,.058)
		cues.append(func():cheek.scale=Vector3.ONE*(.061+.065*horn.scale.z))
	var memory=[false,-99.]
	cues.append(func():
		var visitor=eye.distance_to(door.position)<2.63
		if visitor and not memory[0]:memory[1]=age
		memory[0]=visitor
		var t=age-memory[1]
		var blow=smoothstep(.43,.69,t)*(1.-smoothstep(1.4,1.98,t))
		var song=smoothstep(.18,.68,phrase)*.58 if visitor else 0.
		var amount=maxf(blow,song)
		hoop.rotation.x=.94*sin(PI*clampf(t/.72,0.,1.))+.19*lift
		horn.scale=Vector3.ONE*(.067+amount*.92)
		horn.rotation.x=-.37*amount
		horn.rotation.y=.47*amount
		puff.position=horn.transform*Vector3(0,0,.484)
		puff.visible=amount>.32)
