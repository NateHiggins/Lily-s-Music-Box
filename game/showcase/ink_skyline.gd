extends "res://showcase/ink_stage.gd"

var sites := []
var bow := 0.
var bridge
func build():
	var city=conductor.demo.world.find_child("CityHorizon",true,false)
	var bounds={}
	for mesh in city.find_children("*","MeshInstance3D",true,false):
		var id=str(mesh.name).get_slice("__",0)
		if not "NEAR" in id.to_upper():continue
		var aabb=global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		bounds[id]=bounds[id].merge(aabb) if bounds.has(id) else aabb
	for id in bounds:
		var item=bounds[id]
		if item.size.x<6. or item.size.z<6.:continue
		var at=item.get_center()
		at.y=item.end.y
		if Vector2(at.x,at.z).length()<220.:sites.append(at)
	sites.sort_custom(func(a,c):return a.y-a.length()*.06>c.y-c.length()*.06)
	if sites.size()<15:
		push_warning("Skyline needs more roofs: "+str(sites.size()))
		for i in 15: sites.append(Vector3(154.*sin(i*2.4),26.,154.*cos(i*2.4)))
	instrument(sites[0],bearing(0),6.6,"Carillon")
	for i in 4:
		var tank=act("Tank",sites[i+1]+Vector3.UP*2.,4.,bearing(i+1))
		face(tank,0,.56,.46,4.)
		var mouth=ball(tank,0,.295,.453,.19,.097,.04,"Black")
		cues.append(func():
			var note=conductor.keys[i*3]
			tank.rotation.z=.085*sin(b*PI*.5+i)
			tank.rotation.x=.23*bow
			tank.scale.y=4.+note*.46
			var solo=conductor.lips if i%2==0 else conductor.harmony
			mouth.scale.x=.112+.125*solo.x
			mouth.scale.y=.028+maxf(note,solo.y)*(.1+.033*i))
	var clock=act("Clock",sites[5]+Vector3.UP*4.,7.,bearing(5))
	box(clock,0,-.32,-.14,.82,.65,.25,"Nickel")
	var minute=bar(clock,Vector3(0,0,.091),Vector3(0,.415,.091),.028)
	var hour=bar(clock,Vector3(0,0,.126),Vector3(0,.298,.126),.046)
	face(clock,0,-.2,.069,2.)
	cues.append(func():
		var d=conductor.demo.preview_clock.local_datetime()
		minute.rotation.z=-(d.minute+d.get("second",0)/60.)*TAU/60.
		hour.rotation.z=-(d.hour+d.minute/60.)*TAU/12.)
	var board=act("Playbill",sites[6],4.,bearing(6))
	for s in [-1,1]:
		box(board,s*.85,.56,0,1.67,1.12,.092)
		title(board,"ORISON" if s<0 else "HARUKIYA",Vector3(.85*s,.85,.062),1.48)
	var walker=cast(board,"Escape",Vector3.ZERO)
	ball(walker,0,.27,0,.33,.47,.085)
	cast(walker,"Hat",Vector3(0,.46,0),.42)
	face(walker,0,.317,.055,2.)
	for s in [-1,1]:
		var foot=ball(walker,.13*s,.046,.02,.22,.108,.09)
		cues.append(func():foot.position.y=.065+.072*maxf(0.,s*lift))
	cues.append(func():
		walker.position=Vector3(1.31*sin(.58*b),.04,.138+.39*pow(cos(.58*b),10))
		walker.rotation.z=.15*lift)
	for j in 3:
		var horn=act("Pipe",sites[7]+Vector3((j-1)*2.,0,0),1.,bearing(7))
		notes(horn,Vector3.UP,1.1,true)
		notes(horn,Vector3.UP,1.5)
		cues.append(func():
			horn.scale=Vector3(8.,6.+j*2.+snap,8.)
			horn.rotation.z=.13*sin(b*PI*.5+j*.62))
	bridge=act("QueensboroOrchestra",Vector3.ZERO)
	# The real bridge stays bare. Its ink orchestra lives on a rooftop model.
	bridge.scale=Vector3.ONE*.032
	bridge.position=sites[12]-Vector3(580.,0.,0.)*.032
	box(bridge,580.,29.,0.,333.,6.,25.,"Nickel")
	for pier in [445.,493.,666.,720.]:
		box(bridge,pier,15.,0.,8.,30.,16.,"Black")
	for i in 17:
		var wire=bar(bridge,Vector3(470.+i*3.,37.,12.),Vector3(470.+i*3.,73.-abs(i-8)*3.4,12.),.206,"Pearl")
		cues.append(func():wire.rotation.z=conductor.keys[i%13]*.04*sin(age*41.))
	for x in [493.,666.]:
		var tower=cast(bridge,"Cantor",Vector3(x,63.,0),1.,PI if x>600. else 0.)
		var head=cast(tower,"Hat",Vector3(0,18.,12.),14.)
		cast(tower,"Hoop",Vector3(0,11.,12.26),10.9)
		ball(tower,0,11.,12.,10.5,10.5,1.44,"Black")
		face(tower,0,13.,13.,69.)
		var smile=cast(tower,"Smile",Vector3(0,8.26,13.12))
		for j in 8:
			var a=(j-4)*.55
			var c=a+.55
			bar(smile,Vector3(a,a*a*.18,0),Vector3(c,c*c*.18,0),.26,"Pearl")
		var stick=arm(tower,Vector3(0,6.6,12.),1,10.,true)
		bar(stick,Vector3(.13,-.34,0),Vector3(.78,1.34,0),.052,"Pearl")
		cues.append(func():
			tower.rotation.z=.039*lift
			head.position.y=15.71+.67*snap
			head.rotation.x=.42*bow
			smile.scale.y=.71+phrase*.72
			stick.rotation.z=.56*lift
			stick.position=Vector3(6.1+2.84*lift,2.4+5.*snap,14.))
	_river()
	_rivets()
	cues.append(func():
		var scene=conductor.demo.bar_scene
		if is_instance_valid(scene) and scene.ink_band.live:
			bow=sin(PI*smoothstep(0.,3.,scene.ink_band.length-scene.ink_band.last))
			if scene.director.carillon==lead and scene.show_id=="pull_up_a_chair":
				bow=maxf(bow,sin(PI*smoothstep(172.6,175.5,scene.ink_band.last)))
		else:bow=0.
		lead.get_node("Organ").rotation.x=bow*.16)

func bearing(i):
	return atan2(-sites[i].x,-sites[i].z)


func _river():
	var block=act("Insomniac",sites[8],5.,bearing(8))
	box(block,0,.71,0,1.32,1.42,.77)
	face(block,0,1.14,.397,5.)
	var yawn=ball(block,0,.76,.395,.48,.13,.055)
	for i in 10:
		var window=box(block,(i%5-2)*.232,.162+floori(i*.2)*.237,.392,.116,.151,.036,"Pearl")
		cues.append(func():window.visible=fposmod(b+i*.37,8.)<5.)
	var train=cast(bridge,"Limited",Vector3.ZERO)
	for i in 5:
		var coach=cast(train,"Coach",Vector3(i*7.1,0,0))
		box(coach,0,1.58,0,6.93,2.39,2.42)
		for j in 5:box(coach,(j-2)*1.23,1.86,0,1.,1.19,2.49,"Pearl")
		for j in [-1,1]:
			var foot=ball(coach,2.*j,0,1.24,1.92,.952,.77)
			cues.append(func():
				foot.position.y=.28+.42*absf(sin(b*PI+i+j))
				foot.rotation.z=.35*cos(b*PI+i+j))
	face(train,31.22,2.96,1.23,18.)
	for side in [-1,1]:
		var crane=act("Crane",sites[9]+Vector3(side*3.2,0,0),4.,bearing(9))
		bar(crane,Vector3.ZERO,Vector3.UP*1.92,.108,"Nickel")
		var neck=cast(crane,"Jib",Vector3.UP*1.88)
		box(neck,0,0,0,1.49,.1,.105,"Pearl")
		face(neck,.53*side,0,.074,1.97)
		bar(neck,Vector3(side*.67,0,0),Vector3(side*.74,-.44,0),.026)
		cues.append(func():neck.rotation.z=side*.41*sin(.73*b))
	var laundry=act("Chorus",sites[10],3.8,bearing(10))
	for s in [-1,1]:bar(laundry,Vector3.RIGHT*s,Vector3(s,1.,0),.03)
	box(laundry,0,.989,0,2.1,.026,.035)
	for j in 5:
		var dress=cast(laundry,"Petticoat",Vector3((j-2)*.377,.98,0))
		box(dress,0,-.154,0,.156,.33,.04,"Pearl")
		cast(dress,"Parasol",Vector3(0,-.384,0),.29)
		# A line of little frocks. Stagger each open vowel along the line.
		for side in [-1,1]:
			var sleeve=ball(dress,.086*side,-.072,0,.083,.109,.081)
			sleeve.rotation.z=.43*side
			box(dress,.059*side,-.004,.027,.018,.075,.025,"Nickel")
			var collar=ball(dress,.029*side,-.058,.022,.071,.032,.021,"Black")
			collar.rotation.z=.34*side
		box(dress,0,-.297,.022,.158,.024,.018)
		face(dress,0,-.146,.024,1.22)
		var vowel=ball(dress,0,-.225,.024,.06,.025,.014,"Black")
		cues.append(func():
			var note=.5+.5*cos(TAU*b-j*.94)
			vowel.scale.y=.014+.055*note*(.45+.55*phrase)
			vowel.scale.x=.069-.025*note)
		cues.append(func():dress.rotation.z=.61*sin(PI*b+j*.58))
	var boat=cast(bridge,"Tug",Vector3(570,5.97,74),3.)
	ball(boat,0,.29,0,4.1,1.1,1.43,"Black")
	box(boat,0,.84,0,1.68,.79,1.06,"Pearl")
	# The roof view becomes a portrait in August. Keep the rim and
	# portholes on the curved hull even as the whole boat rocks.
	ball(boat,0,.43,0,4.04,.105,1.42,"Pearl")
	for x in [-1.38,-.97,-.56,.56,.97,1.38]:
		var z=.715*sqrt(1.-pow(x/2.05,2.))
		ball(boat,x,.26,z,.168,.168,.074,"Nickel")
		ball(boat,x,.26,z+.033,.10,.10,.031,"Black")
	box(boat,0,1.255,0,1.98,.104,1.31)
	box(boat,0,1.325,0,1.86,.046,1.19,"Pearl")
	for side in [-1,1]:
		box(boat,side*.746,.976,.537,.125,.388,.037)
		box(boat,side*.746,.973,.559,.072,.275,.016,"Nickel")
	# A whistled reply to the piano. A white lip reads against the hull.
	ball(boat,.12,.666,.617,.296,.176,.115,"Pearl")
	var whistle_lips=ball(boat,.12,.666,.678,.196,.105,.038,"Black")
	cues.append(func():whistle_lips.scale.y=.042+.102*phrase)
	bar(boat,Vector3(-.35,1.32,0),Vector3(-.35,1.91,0),.32)
	bar(boat,Vector3(-.35,1.71,0),Vector3(-.35,1.79,0),.334,"Pearl")
	bar(boat,Vector3(-.35,1.89,0),Vector3(-.35,1.97,0),.399)
	cast(boat,"Pipe",Vector3(-.35,1.22,0),1.51)
	notes(boat,Vector3(-.35,2.76,0),1.36)
	face(boat,.12,.92,.55,4.33)
	for s in [-1,1]:
		var cheek=ball(boat,.12+s*.33,.88,.57,.242,.242,.231,"Nickel")
		cues.append(func():cheek.scale=Vector3.ONE*(.207+.147*phrase))
	var repair=cast(get_node("Playbill"),"Rigger",Vector3.ZERO)
	cast(repair,"Hat",Vector3.UP*.15,.33)
	face(repair,0,.078,.068,1.9)
	var tool=arm(repair,Vector3.ZERO,-1,.213)
	cast(tool,"Wheel",Vector3(-.23,0,0),.37)
	var shadow=cast(block,"Shadow",Vector3.ZERO)
	ball(shadow,.72,.44,.392,.35,.85,.08,"Black")
	var whistle=act("Lunch",sites[11],5.,bearing(11))
	cast(whistle,"Pipe",Vector3.ZERO,2.)
	cast(whistle,"Bellows",Vector3(.39,.071,0),.42)
	var pail=cast(whistle,"Grille",Vector3(.39,.5,0),.5)
	var cloud=cast(whistle,"Noon",Vector3.UP*2.)
	notes(cloud,Vector3.ZERO,1.53,true)
	cues.append(func():
		var time=conductor.demo.preview_clock.local_datetime()
		cloud.visible=time.hour==12
		pail.position.y=.5+float(cloud.visible)*(.21+.19*lift)
		shadow.visible=time.hour in [16,17,18,19]
		shadow.rotation.z=.23*lift
		yawn.scale.y=.039+.29*maxf(0.,sin(age*.67))
		var travel=fposmod(age*12.,284.)
		train.position=Vector3(435.+travel,35.6,9.)
		train.scale=Vector3.ONE*(.01+.99*smoothstep(0.,13.,travel)*(1.-smoothstep(271.,284.,travel)))
		boat.position.x=565.+48.*sin(age*.091)
		boat.rotation.z=.09*lift
		repair.position=Vector3(1.57,.42+.33*sin(b*.53),.14)
		tool.rotation.z=lift*.34)

func _rivets():
	for side in [-1,1]:
		var base=cast(bridge,"Gusset",Vector3(493 if side>0 else 666,61.,side*12.4),1.,0. if side>0 else PI)
		box(base,0,0,0,36.,1.18,.36,"Nickel")
		for x in [-16.,-8.,0.,8.,16.]:
			bar(base,Vector3(x,0,0),Vector3(x,0,-7.),.41,"Nickel")
			bar(base,Vector3(x,0,0),Vector3(x,-4.,-5.),.24)
			box(base,x,-.04,0,.47,1.67,.42)
		for j in 19:
			var cap=cast(base,"DiscPearl",Vector3(1.84*(j-9),0,.21),.72)
			box(cap,0,0,.059,.61,.123,.033)
			cues.append(func():
				var t=conductor.fall_age
				var scene=conductor.demo.bar_scene
				if is_instance_valid(scene) and scene.ink_band.live:
					var director=scene.director
					if director.mark>=0 and director.cuts[director.mark][1] in ["iron","truss"]:
						t=scene.ink_band.last-director.cuts[director.mark][0]
				elif conductor.demo._scoping:t=fposmod(b*.56,8.)
				var out=smoothstep(.047*j,.047*j+.29,t)
				var back=smoothstep(2.17-.047*j,2.67-.047*j,t)
				cap.position.y=(out-back)*(.725+.285*sin(j*.54))
				cap.position.z=.212+.72*(out-back)
				cap.rotation.z=out*1.73-back*TAU*2.)
