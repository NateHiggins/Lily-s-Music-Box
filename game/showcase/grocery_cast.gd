extends "res://showcase/ink_stage.gd"
## The principal actors share the city's ink castings and spline sleeves.
## Choreography advances on twos. Camera, prop drops and the floor stay smooth.
const INK := Color("18161b")
const MILK := Color("f1edde")
const STEEL := Color("756e60")
const BRASS := Color("af9159")
const PEEL := Color("efb626")
const STRAW := Color("d2bb8e")
var quartet := []
var cans := []
var clusters := []
var gus: Node3D
var gum: Node3D
var whiskers: Node3D
var clatter: Node3D
var jaw: Node3D
var hands_scale: Node3D
var duck := 0.
var fear := 0.
var dream := 0.
var fallen := 0.
var gossip := 0.
var sweeping := 0.
var firing := 0.
var cel := 0.
var pots := {}
var props := {}
var music_clock := 0.
var octave := []

func joint(parent: Node3D, at: Vector3, yaw:=0.) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position=at
	pivot.rotation.y=yaw
	return pivot

func form(parent: Node3D,at: Vector3,size: Vector3,colour: Color,kind:="box",taper:=1.) -> MeshInstance3D:
	var k := kind+str(taper)
	if not props.has(k):
		if kind=="glass" or kind=="orb":
			var globe := SphereMesh.new()
			globe.radial_segments=20
			globe.rings=10
			props[k]=globe
		elif kind=="tin":
			var tube := CylinderMesh.new()
			tube.top_radius=.5*taper
			tube.bottom_radius=.5
			tube.height=1.
			tube.radial_segments=24
			tube.rings=1
			props[k]=tube
		else:
			props[k]=BoxMesh.new()
	if not pots.has(colour):
		var finish := StandardMaterial3D.new()
		finish.albedo_color=colour
		finish.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
		finish.roughness=.43
		finish.emission_enabled=true
		finish.emission=colour
		finish.emission_energy_multiplier=.16
		if colour.a<1.:
			finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.roughness=.16
			finish.emission_energy_multiplier=.025
		pots[colour]=finish
	var draw := MeshInstance3D.new()
	parent.add_child(draw)
	draw.mesh=props[k]
	draw.material_override=pots[colour]
	draw.position=at
	draw.scale=size
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return draw

func tin(parent,at,r: float,h: float,col: Color,ratio:=1.) -> MeshInstance3D:
	return form(parent,at,Vector3(r,h,r),col,"tin",ratio)

func oval(parent,x,y,z,w,h,d,col) -> MeshInstance3D:
	return form(parent,Vector3(x,y,z),Vector3(w,h,d),col,"orb")

func mug(parent: Node3D, at: Vector3, size: float, frown:=false, sidelong:=false, cheerful:=false) -> Node3D:
	var visage := joint(parent,at)
	visage.scale=Vector3.ONE*size
	for s in [-1.,1.]:
		oval(visage,s*.255,.084,0,.495,.821,.197,INK)
		oval(visage,s*.255,.08,.035,.442,.747,.192,MILK)
		var pupil=s*.212+(.081 if sidelong else 0.)
		oval(visage,pupil,.015,.119,.259,.502,.082,INK)
		oval(visage,pupil-.047,.156,.164,.092,.121,.023,MILK)
		if cheerful:
			oval(visage,s*.265,.537,.08,.413,.092,.095,INK).rotation.z=-s*.21
		else:
			form(visage,Vector3(s*.295,.54,.08),Vector3(.55,.088,.095),INK).rotation.z=s*(-.57 if frown else .33)
	oval(visage,0,-.284,.13,.24,.166,.224,INK)
	return visage

func bottle(parent: Node3D, at: Vector3, actor: bool) -> Node3D:
	var jar := joint(parent,at)
	var glass := Color(.83,.91,.88,.26)
	tin(jar,Vector3.UP*.109,.137,.218,glass)
	tin(jar,Vector3.UP*.245,.137,.061,glass,.56)
	tin(jar,Vector3.UP*.293,.079,.04,glass)
	tin(jar,Vector3.UP*.315,.091,.018,INK)
	tin(jar,Vector3.UP*.325,.092,.014,MILK)
	for i in 12:
		var a := i*TAU/12.
		form(jar,Vector3(.045*cos(a),.32,.045*sin(a)),Vector3(.006,.016,.005),STEEL)
	tin(jar,Vector3.UP*.008,.137,.014,STEEL)
	var fluid := tin(jar,Vector3.UP*.08,.129,.15,MILK)
	var meniscus := oval(jar,0,.154,0,.133,.022,.133,MILK)
	if not actor:
		tin(jar,Vector3.UP*.19,.129,.074,MILK)
		tin(jar,Vector3.UP*.248,.129,.044,MILK,.55)
		tin(jar,Vector3.UP*.287,.072,.04,STEEL)
		form(jar,Vector3(.046,.32,0),Vector3(.038,.007,.024),MILK).rotation.z=-.42
	if actor:
		jar.rotation.y=PI*.5
		var id := quartet.size()
		var eyes := mug(jar,Vector3(0,.177,.065),.082,true)
		# A high arch with drooping corners keeps the plea legible at aisle distance.
		var lips := oval(jar,0,.123,.067,.067,.031,.015,INK)
		var teeth := oval(jar,0,.131,.075,.041,.008,.006,MILK)
		var tongue := oval(jar,0,.115,.075,.036,.011,.007,MILK)
		for s in [-1,1]:
			var corner := oval(jar,s*.025,.112,.068,.016,.029,.012,INK)
			corner.rotation.z=s*.57
			var tear := oval(jar,s*.039,.15,.065,.012,.024,.013,MILK)
			var hand=arm(jar,Vector3(s*.06,.124,0),s,.113)
			cues.append(func():
				corner.position.y=.123-.38*lips.scale.y
				# Tears fly clear of the cheeks in short staggered arcs.
				var t=fposmod(cel*1.42+id*.23+.16*s,1.)
				tear.position=Vector3(s*(.034+.053*t),.158+.059*t-.114*t*t,.076+.014*t)
				tear.rotation.z=-s*(1.87-1.52*t)
				tear.scale.y=.013+.025*t
				tear.visible=fallen>.1 or fear>.02 or id==0
				var whisper=gossip if (id%2==0)==(s>0) else 0.
				hand.position=Vector3(s*(.011+.087*fear+.056*whisper),.049+.005*sin(cel*7.+id)+.157*fear+.071*whisper,.088+s*.009)
				hand.rotation.z=s*(.67+fear))
			bar(jar,Vector3(s*.029,.004,0),Vector3(s*.043,-.039,.01),.014)
			oval(jar,s*.043,-.039,.022,.059,.034,.082,INK)
		quartet.append(jar)
		cues.append(func():
			var rise=clampf(fear*1.7+fallen*.36,0.,1.)
			var level=.135+.012*sin(cel*3.+id)+rise*.066
			fluid.scale.y=level
			fluid.position.y=.01+level*.5
			meniscus.position.y=level+.01
			meniscus.rotation.z=.16*sin(cel*4.+id)
			eyes.scale=Vector3.ONE*.086*(1.+.29*rise)
			eyes.position.y=.179+.013*rise
			var blink=fposmod(cel+.31*id,3.75)
			eyes.scale.y*=.16 if blink<.12 and rise<.05 else 1.
			eyes.rotation.z=.085*sin(cel*2.+id)
			lips.scale.y=.034+.024*rise+.016*gossip*absf(sin(cel*13.+id))
			teeth.position.y=.123+.26*lips.scale.y
			tongue.position.y=.123-.26*lips.scale.y
			tongue.scale.y=.23*lips.scale.y
			jar.rotation.z=.076*sin(cel*3.+id)+(.15 if id%2 else -.15)*gossip
			jar.position=at+Vector3(-.25*duck+.188*fallen,.034+.084*fear+.016*abs(sin(cel*6.+id)),-.062*gossip*signf(id-1.5))
			jar.rotation.x=.78*fallen-.49*duck
			jar.rotation.y=PI*.5+clampf((at.z-eye.z)*.44,-.7,.7))
	return jar

func _sentinel() -> void:
	gus=joint(self,Vector3(1.38,.78,-1.42),-2.43)
	tin(gus,Vector3.UP*.076,.338,.128,INK,.79)
	tin(gus,Vector3.UP*.237,.256,.264,STEEL,.77)
	tin(gus,Vector3.UP*.368,.353,.045,INK)
	tin(gus,Vector3.UP*.405,.384,.033,STEEL)
	form(gus,Vector3(0,.184,.121),Vector3(.143,.073,.035),INK)
	form(gus,Vector3(0,.195,.147),Vector3(.088,.012,.017),MILK)
	# Gus turns to face the visitor. A convex silver backing inside
	# the globe keeps its outline against the white glazed tiles.
	oval(gus,0,.61,-.018,.546,.54,.174,INK)
	oval(gus,0,.61,.002,.515,.507,.18,Color("998e7c"))
	oval(gus,0,.61,0,.534,.527,.534,Color(.91,.92,.92,.25))
	oval(gus,-.18,.732,.163,.038,.13,.025,MILK).rotation.z=-.56
	oval(gus,-.125,.794,.161,.049,.021,.02,MILK).rotation.z=-.46
	oval(gus,.202,.622,.178,.021,.075,.015,MILK).rotation.z=.12
	tin(gus,Vector3.UP*.834,.371,.016,MILK)
	tin(gus,Vector3.UP*.813,.39,.022,INK)
	var crank=joint(gus,Vector3(0,.243,.139))
	oval(crank,0,0,0,.106,.106,.037,STEEL)
	oval(crank,0,0,.018,.083,.083,.034,INK)
	form(crank,Vector3(0,0,.042),Vector3(.128,.024,.024),BRASS)
	oval(crank,.055,0,.052,.034,.034,.024,MILK)
	form(gus,Vector3(0,.101,.151),Vector3(.117,.077,.028),STEEL)
	form(gus,Vector3(0,.099,.168),Vector3(.095,.057,.012),INK)
	form(gus,Vector3(0,.064,.181),Vector3(.128,.018,.076),BRASS)
	for i in 28:
		var ring := .098 if i<9 else .175
		var a := TAU*i/(9. if i<9 else 19.)
		var marble := oval(gus,sin(a)*ring,.445+.061*(i%2),cos(a)*ring,.071,.072,.071,[STEEL,PEEL,BRASS,INK,PEEL][i%5])
		cues.append(func(): marble.position.y=.445+.061*(i%2)+.058*(firing+fear)*absf(sin(cel*12.+i)))
	tin(gus,Vector3.UP*.835,.333,.042,INK)
	oval(gus,0,.855,0,.301,.105,.301,STEEL)
	tin(gus,Vector3.UP*.92,.066,.055,INK)
	var stare := mug(gus,Vector3(0,.664,.258),.164,false,true)
	# A raised brow and a lowered lid on opposite sides of the smirk.
	for side in [-1,1]:
		oval(stare,.255*side,.293+.089*side,.183,.51,.153,.044,INK).rotation.z=.15*side
	oval(gus,.091,.595,.255,.05,.018,.018,INK).rotation.z=-.32
	stare.scale.y=.117
	stare.rotation.z=.06
	var smile=joint(gus,Vector3(.012,.584,.269))
	for i in 8:
		var t := float(i)/8.
		oval(smile,.136*t-.067,.042*t*t-.017*t,0,.032,.012,.014,INK).rotation.z=.58*t-.12
	oval(smile,.061,.022,0,.011,.033,.012,INK).rotation.z=.58
	gum=oval(self,1.38,.77,-1.42,.079,.079,.079,PEEL)
	gum.visible=false
	for s in [-1,1]:
		var mitt=arm(gus,Vector3(.134*s,.313,0),s,.285)
		cues.append(func():
			var tap=maxf(0.,sin(cel*2.2)) if s>0 else 0.
			var reveal=smoothstep(.16,.43,firing)
			mitt.position=Vector3(-s*.064+.198*tap,.33+.211*tap,.221+.042*s).lerp(Vector3(s*.249,.34+s*.044,.169),reveal)
			mitt.rotation.z=s*.51-tap*.83)
	cues.append(func():
		var visit=fallen if eye.z> -4.6 else 0.
		gus.position=Vector3(1.38,.78,-1.42).lerp(Vector3(-.47,.978,-2.55),visit)
		gus.position.y+=sin(visit*PI)*.74
		var target=eye-gus.position
		gus.rotation.y=atan2(target.x,target.z)
		gus.rotation.x=.72*visit
		stare.position.x=-clampf(target.x*.012,-.023,.023)
		crank.rotation.z=-TAU*smoothstep(0.,.55,1.-firing)
		smile.scale.y=1.+.54*firing
		stare.scale.y=.117+.05*firing-.042*maxf(0.,sin(cel*2.2))
		if firing>0.:
			var t=1.-firing
			gum.visible=true
			gum.position=Vector3(1.38,.97,-1.42).lerp(Vector3(.82,.051,-2.65),t)
			gum.position.y+=abs(sin(t*PI*2.))*firing*.44)

func feather_duster() -> Node3D:
	var brush := joint(self,Vector3(-1.43,1.105,-5.31))
	tin(brush,Vector3.UP*.134,.037,.268,INK)
	tin(brush,Vector3.UP*.241,.055,.052,BRASS)
	oval(brush,0,.024,0,.057,.048,.056,BRASS)
	for i in 11:
		var stem := joint(brush,Vector3.UP*.251,TAU*i/11.)
		stem.rotation.z=.24+.14*(i%3)
		oval(stem,0,.104,0,.043,.245-.018*(i%3),.059,STEEL if i%2 else MILK)
		oval(stem,0,.066,.027,.008,.154,.007,INK)
	return brush

func _sweepers() -> void:
	whiskers=joint(self,Vector3(-1.155,.021,-4.33),1.32)
	tin(whiskers,Vector3.UP*.841,.044,1.56,STRAW).rotation.z=-.09
	tin(whiskers,Vector3.UP*.335,.392,.63,STRAW,.385)
	# Loose tips fan out beyond the binding, with alternating straw tones.
	for i in 16:
		var a := TAU*i/16.
		var tuft=oval(whiskers,.144*cos(a),.207+.018*sin(7.*a),.144*sin(a),.087,.408,.074,STRAW if i%3 else BRASS)
		tuft.rotation=Vector3(-.29*sin(a),0,.29*cos(a))
	for j in 20:
		var a := TAU*j/20.
		bar(whiskers,Vector3(.19*cos(a),.045,.19*sin(a)),Vector3(.077*cos(a),.61,.077*sin(a)),.008,"Black")
	for y in [.45,.49,.61]: tin(whiskers,Vector3.UP*y,.409-y*.384,.026,INK)
	oval(whiskers,0,.84,0,.206,.34,.194,STRAW)
	var brow := mug(whiskers,Vector3(0,.885,.102),.143,false,false,true)
	# Comb the straw out past the dark roots into two swept tufts.
	for side in [-1,1]:
		for i in 7:
			var tuft=oval(whiskers,side*(.019+i*.012),1.031-.009*i,.066,.025,.216-i*.012,.027,STRAW if i%2 else BRASS)
			tuft.rotation.z=-side*(.14+.119*i)
	oval(whiskers,0,.763,.09,.128,.074,.036,INK)
	oval(whiskers,0,.777,.107,.092,.024,.016,MILK)
	for side in [-1,1]:
		oval(whiskers,.054*side,.776,.095,.025,.052,.022,INK).rotation.z=-side*.65
	for s in [-1,1]:
		for i in 5:
			bar(whiskers,Vector3(s*.03,.967,.057),Vector3(s*(.055+i*.028),1.17-i*.039,.063),.014,"Black")
		var hand=arm(whiskers,Vector3(s*.057,.705,0),s,.34)
		cues.append(func():
			var wave=smoothstep(.12,.66,sin(cel*1.7))*(1.-sweeping) if s<0 else 0.
			hand.position=Vector3(s*.283,.739+.139*s*sin(cel*4.)+.284*wave,.051+.063*wave)
			hand.rotation.z=sin(cel*6.)*.52+wave*sin(cel*15.)*.52)
	for i in 12:
		var fleck := oval(self,0,0,0,.017,.013,.028,STRAW)
		cues.append(func():
			var t := fposmod(cel*1.3+i*.16,1.)
			fleck.visible=sweeping>.06
			fleck.position=whiskers.position.lerp(Vector3(eye.x,.03,eye.z),t)
			fleck.position+=Vector3(.07*cos(i),.15*sin(t*PI),.1*sin(i)))
	clatter=joint(self,Vector3(-.875,.14,-3.925),1.36)
	form(clatter,Vector3.ZERO,Vector3(.379,.064,.342),STEEL)
	form(clatter,Vector3(0,.131,-.135),Vector3(.351,.258,.043),INK)
	var face=mug(clatter,Vector3(0,.217,-.087),.163,false,false,true)
	face.rotation.x=-.61
	for side in [-1,1]:
		form(clatter,Vector3(side*.177,.112,.01),Vector3(.02,.152,.32),STEEL).rotation.x=.28
	oval(clatter,.196,.465,-.15,.081,.107,.044,STEEL)
	oval(clatter,.196,.465,-.125,.037,.054,.017,INK)
	jaw=joint(clatter,Vector3(0,.073,-.125))
	form(jaw,Vector3(0,0,.154),Vector3(.38,.035,.316),STEEL)
	# Face the grin up the tray so it reads from a standing eye line.
	oval(jaw,0,.026,.164,.345,.033,.228,INK)
	oval(jaw,0,.041,.232,.155,.012,.058,STEEL)
	for i in range(-4,5):
		var tooth=form(jaw,Vector3(.034*i,.049,.146-.004*i*i),Vector3(.032,.031,.063),MILK)
		tooth.rotation.y=.18*i
	bar(clatter,Vector3(.055,.224,-.15),Vector3(.19,.454,-.15),.044,"Black")
	for s in [-1,1]:
		bar(clatter,Vector3(s*.097,0,0),Vector3(s*.12,-.091,0),.022)
		oval(clatter,s*.118,-.094,.035,.102,.052,.137,INK)
	cues.append(func():
		# Follow the stroke, glance down at Clatter, then get an answering hop.
		var stroke := sin(cel*11.)
		var answer := maxf(0.,sin(cel*11.-1.42))*sweeping
		brow.rotation.z=-.15*stroke*sweeping
		brow.rotation.x=.41*answer
		face.rotation.z=-.22*answer
		whiskers.rotation.z=.078*sin(cel*4.)+.287*sweeping*stroke-.71*dream
		clatter.position.y=.14+.105*answer
		clatter.rotation.x=-.26-.25*sweeping
		clatter.rotation.y=1.36+.31*sweeping*sin(cel*7.)
		jaw.rotation.x=-.05-.37*answer)

func _choir() -> void:
	for i in 4:
		var can := joint(self,Vector3(1.531,1.162,-5.87+i*.207),-PI*.5)
		tin(can,Vector3.ZERO,.159,.197,MILK)
		for s in [-1,1]: tin(can,Vector3.UP*.094*s,.17,.019,INK)
		var grin := joint(can,Vector3(0,0,.079))
		mug(grin,Vector3(0,.028,0),.072)
		var mouth := oval(grin,0,-.043,0,.093,.061,.016,INK)
		for j in 5: form(grin,Vector3((j-2)*.016,-.032,.01),Vector3(.013,.021,.009),MILK)
		grin.visible=false
		cans.append(grin)
		cues.append(func():
			grin.visible=dream>.04
			can.rotation.z=dream*.24*sin(cel*6.+i)
			mouth.scale.y=.036+.038*absf(sin(cel*10.+i))
			can.position.y=1.162+dream*(.24+.06*sin(cel*8.+i)))
	for i in 2:
		var hook := joint(self,Vector3(1.19,3.085,-3.75-i*2.48))
		bar(hook,Vector3.ZERO,Vector3.DOWN*.76,.017)
		oval(hook,0,-.742,0,.12,.167,.118,STEEL)
		for k in 5:
			var root := joint(hook,Vector3(0,-.762,0),TAU*k/5.)
			root.rotation.z=.28
			var piece := root
			for j in 5:
				piece=joint(piece,Vector3(0,-.066,0))
				oval(piece,0,0,0,.074,.122,.074,INK if j==4 else PEEL)
				clusters.append(piece)
				cues.append(func():piece.rotation.z=.38 if j==0 else -.195-.34*dream*(.62+.38*sin(cel*6.+k*.81)))

var till := preload("res://showcase/barnaby.gd").new()
var drawer: Node3D
var drawer_out := 0.
var weigh := 0.
var pendulum: Node3D
var chink: Node3D

func setup_cast() -> void:
	add_child(till)
	till.position=Vector3(-1.474,1.769,-2.097)
	till.rotation.y=PI*.5
	till.setup()
	form(till,Vector3(0,-.687,0),Vector3(1.38,.224,.57),INK)
	drawer=joint(till,Vector3(0,-.693,.285))
	form(drawer,Vector3(0,0,-.135),Vector3(1.21,.169,.35),BRASS)
	form(drawer,Vector3(0,.094,-.124),Vector3(1.143,.023,.287),INK)
	form(drawer,Vector3(0,0,.05),Vector3(1.164,.126,.019),STEEL)
	form(drawer,Vector3(0,0,.079),Vector3(.33,.042,.078),BRASS)
	for s in [-1,1]:
		var hand=arm(till,Vector3(.86*s,-.123,0),s,.52)
		cues.append(func():
			hand.position=Vector3(s*(.74+.06*sin(cel*3.+s)),-.392+.059*s*sin(cel*5.)+.265*fear,.297+drawer_out*.27)
			hand.rotation.z=s*(.43+drawer_out*.92))
	form(self,Vector3(-.939,.92,-3.072),Vector3(1.048,.108,.934),STEEL)
	form(self,Vector3(-1.017,.463,-3.072),Vector3(.861,.854,.836),Color("422b24"))
	guard(Vector3(-.939,0,-3.072),Vector3(1.048,.974,.934))
	for j in 4: bottle(self,Vector3(-.516,1.01,-2.863-j*.179),true)
	_sentinel()
	_sweepers()
	_choir()
	pendulum=joint(self,Vector3(-1.796,2.096,-8.63))
	bar(pendulum,Vector3.ZERO,Vector3.DOWN*.617,.021,"Gold")
	oval(pendulum,0,-.617,0,.062,.202,.202,BRASS)
	chink=joint(self,Vector3(0,2.064,-.196))
	tin(chink,Vector3.DOWN*.083,.137,.121,BRASS,.42)
	oval(chink,0,-.153,0,.046,.046,.046,INK)
	bar(self,Vector3(-.88,3.12,-3.239),Vector3(-.88,2.299,-3.239),.023,"Gold")
	hands_scale=joint(self,Vector3(-.88,2.3,-3.239),PI*.5)
	form(hands_scale,Vector3.ZERO,Vector3(.74,.026,.033),BRASS)
	for s in [-1.,1.]:
		for sign_y in [-1.,1.]:
			bar(hands_scale,Vector3(s*.323,0,0),Vector3(s*.323,-.316,sign_y*.106),.009,"Gold")
		tin(hands_scale,Vector3(s*.323,-.319,0),.202,.062,BRASS,1.23)

func sample_cast(delta: float) -> void:
	cel=floorf(age*12.)/12.
	duck=move_toward(duck,1. if gossip>.48 and fear<=0. else 0.,delta*5.)
	tick(delta)
	pendulum.rotation.x=.174*sin(cel*PI*2.1)
	chink.rotation.z=.55*sin(cel*19.)*exp(-3.*music_clock)
	hands_scale.rotation.z=.27*weigh+.034*sin(cel*3.)
	drawer.position.z=.285+.287*drawer_out
