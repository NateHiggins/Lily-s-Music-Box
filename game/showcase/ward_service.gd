extends RefCounted
## West service pavement behind the shopping arcade. Leave both side
## openings and the lane to Rent Party clear, including the handcart.
var bays = 0
var people = []


func install(w):
	var b = w.blocks
	var frame = Basis(Vector3.UP,-PI*.5)
	for j in 15:
		var z = 30.+j*2.
		var foot = Transform3D(frame,Vector3(-.52,-.02,z))
		w.mark(foot,0,-.022,0,1.985,.065,3.26,3)
		w.mark(foot,0,-.012,1.69,1.99,.09,.144,5)
		w.mark(foot,0,.015,1.41,1.98,.009,.035,1)
		if j%3==0:
			for k in 7:w.mark(foot,.08*k-.24,.012,1.11,.045,.01,.35,0)
	# The service end is blank plaster from floor to cornice. The side
	# windows around the return belong to the playable interiors.
	for j in 6:
		var z = [30.3,33.38,36.46,39.54,42.62,45.7][j]
		bay(w,Transform3D(frame,Vector3(1.17,-.02,z)),j)
	for j in 2:
		bay(w,Transform3D(frame,Vector3(1.17,-.02,53.46+j*3.08)),6+j)
	for z in [29.2,35.,41.35,54.95]:
		var base=Transform3D(frame,Vector3(-1.68,-.002,z))
		if b.green:b.planter(base,roundi(z))
		b.obstacles.append(base.origin)
	for z in [32.6,45.35,57.45]:
		var foot=Transform3D(frame,Vector3(-1.83,-.007,z))
		if b.crook:
			b.stock(b.crook,foot)
			b.posts.append(foot.origin)
			b.tall_fittings.append(foot.origin)
			w.sockets.append(foot*Vector3(0,3.68,.84))
			b.obstacles.append(foot.origin)
	b.castings.fit(w,Transform3D(frame,Vector3(.83,-.012,44.14)),"mailbox")
	b.castings.fit(w,Transform3D(frame,Vector3(.83,-.012,55.01)),"callbox")
	for x in [-.54,-4.6]:
		people.append(b.routes.size())
		b.routes.append([Vector3(x,0,39.7 if x> -1. else 48.),Vector3.BACK])
	island(w)
	show_window(w)
	w.flush(64.)


func bay(w,f,i):
	var head = ["PALMS","FLORAL","SHOE","REPAIR","NEWS","CIGARS","MODEL","LAUNDRY"][i]
	var dye = 6 if i<2 or i>=6 else 2
	w.mark(f,0,1.85,.021,3.065,3.72,.06,dye)
	w.mark(f,0,1.67,.078,2.78,1.96,.075,0)
	for y in [.14,.62,.78,2.62,3.38,3.65]:
		w.mark(f,0,y,.11,3.074,.078,.18,1 if y==.78 or y==3.38 else 0)
	for s in [-1,1]:
		w.mark(f,s*1.44,1.88,.108,.157,3.6,.16,3)
		w.mark(f,s*1.44,1.91,.208,.025,3.02,.041,1)
		for y in [.28,3.48]:
			w.mark(f,s*1.44,y,.131,.2,.22,.21,5)
		# Recessed kickplate and frosted lights on the fan rail.
		w.mark(f,s*.675,.39,.078,1.249,.34,.04,1)
		w.mark(f,s*.675,.39,.11,1.207,.30,.04,dye)
	for k in 6:
		var x=(k-2.5)*.432
		w.mark(f,x,2.38,.124,.393,.32,.026,4 if (k+i)%3 else 5)
		w.mark(f,x,1.51,.118,.406,1.3,.024,6 if i%3 else 2)
		for y in [1.17,1.5,1.83]:
			w.mark(f,x,y,.141,.418,.027,.036,0)
	var sign=Node3D.new()
	w.add_child(sign)
	sign.transform=f
	var label=w.row.title(sign,head,Vector3(0,3.012,.094),2.26)
	label.modulate=Color("ffdb8a")
	label.visibility_range_end=45.
	w.mark(f,0,2.68,.266,3.05,.082,.56,0)
	for s in [-1,1]:
		var brace=f*Transform3D(Basis(Vector3.RIGHT,-.83),Vector3(1.27*s,2.45,.29))
		w.mark(brace,0,0,0,.048,.53,.048,1)
	if i%2==0:
		w.sockets.append(f*Vector3(0,2.39,.86))
	match i:
		0,1:
			for j in 3:
				var x=(j-1)*.79
				w.mark(f,x,.98,.23,.38,.31,.22,2)
				w.mark(f,x,1.13,.23,.42,.06,.24,1)
				for k in range(-2,3):
					var sprig=f*Transform3D(Basis(Vector3.BACK,k*.219),Vector3(x,1.12,.22))
					var h=.57+.19*sin(j+k+i)
					w.mark(sprig,0,h*.5,0,.024,h,.018,1)
					w.mark(sprig,0,h,.01,.10,.14,.085,5 if k%2 else 4)
		2,3:
			for y in [.92,1.52]:
				w.mark(f,0,y,.22,2.6,.064,.296,1)
				for j in 3:
					var x=(j-1)*.82
					w.mark(f,x,y+.07,.253,.61,.078,.163,5)
					w.mark(f,x,y+.165,.236,.58,.124,.17,0)
					w.mark(f,x+.12,y+.293,.24,.31,.183,.16,0)
					for k in 3:w.mark(f,x+.024,y+.222+k*.046,.322,.089,.015,.019,1)
		4,5:
			for j in 4:
				var x=(j-1.5)*.616
				if i==4:
					w.mark(f,x,1.42,.198,.55,.82,.037,5)
					w.mark(f,x,1.704,.222,.49,.107,.018,0)
					w.mark(f,x-.123,1.431,.222,.239,.31,.019,2)
					for k in 7:w.mark(f,x+.118,1.584-k*.048,.222,.185,.02,.018,0)
				else:
					for k in 6:
						w.mark(f,x,.939+k*.162,.23,.54,.136,.181,2)
						w.mark(f,x,.938+k*.162,.325,.136,.082,.02,1)
		_:
			for j in 4:
				var x=(j-1.5)*.61
				var h=4+posmod(j*3+i,5)
				for k in h:
					w.mark(f,x,.9+k*.097,.232,.55,.082,.201,5)
				w.mark(f,x, .9+(h-1)*.0485,.337,.057,h*.097,.021,1)
	w.mark(f,0,.81,.201,2.764,.06,.417,3)
	bays+=1

# Market island in the wide paved court. No changes to roads, existing
# colliders, or the two gaps into the shopping arcade.
var trees = []
var market


func island(w):
	var b=w.blocks
	var base=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-12,-.02,44))
	for z in [-1.4,0.,1.4]:
		for x in [-10.,0.,10.]:
			var at=base*Vector3(x,0,z)
			var h=b.ground(at)
			if not h or absf(h.position.y-at.y)>.09 or w.trace(at+Vector3.UP*.12,at+Vector3.UP*3.):return
	market=base
	for x in range(-10,11):
		for side in [-1,1]:
			w.mark(base,x,-.013,side*.76,.987,.059,1.51,3)
			w.mark(base,x,.005,side*1.57,.984,.069,.125,5)
			w.mark(base,x,.021,side*1.36,.97,.014,.06,1)
	b.stand(base,1)
	w.sockets.append(base*Vector3(0,2.21,1.23))
	w.sockets.append(base*Vector3(0,2.21,-1.23))
	guard(w,base,Vector3(1.76,1.93,.74))
	for side in [-1,1]:
		var lamp=base.translated_local(Vector3(side*3.18,.025,0))
		if b.crook:
			b.stock(b.crook,lamp)
			b.posts.append(lamp.origin)
			b.tall_fittings.append(lamp.origin)
			w.sockets.append(lamp*Vector3(0,3.68,.84))
			guard(w,lamp,Vector3(.24,2.52,.24))
		if not b.green:continue
		var tree=base.translated_local(Vector3(side*7.8,.018,0))
		b.planter(tree,side*3)
		guard(w,tree,Vector3(1.48,.39,.55))
		if w.trace(tree.origin+Vector3.UP*.06,tree.origin+Vector3.UP*10.):continue
		var kind="plane_a" if side<0 else "plane_b"
		var green=b.green
		var key=green.data.stock_names[kind][0]
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=green.bare_meshes[key] if green.bare else green.leaf_meshes[key]
		mm.instance_count=1
		mm.set_instance_transform(0,Transform3D(Basis(Vector3.UP,side*1.76).scaled(Vector3.ONE*.78),Vector3.ZERO))
		var crown=MultiMeshInstance3D.new()
		crown.multimesh=mm
		crown.position=tree.origin
		crown.visibility_range_end=110.
		crown.set_meta("v2_city_greenery",kind)
		crown.set_meta("v2_greenery_stock",key)
		w.add_child(crown)
		green.tree_draws.append(crown)
		crown.tree_exiting.connect(func():green.tree_draws.erase(crown))
		trees.append(crown)
		guard(w,tree,Vector3(.32,2.7,.32))
	for side in [-1,1]:
		people.append(b.routes.size())
		b.routes.append([Vector3(-12+side*2.9,0,44),Vector3.BACK])


func guard(w,base,size):
	var prop=StaticBody3D.new()
	prop.name="MarketStock"
	w.add_child(prop)
	prop.transform=base.translated_local(Vector3.UP*size.y*.5)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	prop.add_child(shape)
	w.blocks.obstacles.append(base.origin)


# Three clockwork models on the Rent Party return wall. The doorstep
# birds supply both the sound and the attack, including a visitor's tune.
var theatre
var models = []
var bulbs = []


func show_window(w):
	var frame=Transform3D(Basis.IDENTITY,Vector3(-7.56,-.02,28.66))
	theatre=preload("res://showcase/ward_salon.gd").new()
	theatre.style=1
	theatre.conductor=w.row.conductor
	w.add_child(theatre)
	theatre.transform=frame
	w.mark(frame,0,1.82,0,6.45,3.64,.44,0)
	w.mark(frame,0,1.86,.238,6.28,3.42,.039,6)
	for y in [.16,.65,2.69,3.52]:
		w.mark(frame,0,y,.293,6.59,.106,.224,1)
	for side in [-1,1]:
		for x in [1.,3.04]:
			w.mark(frame,x*side,1.64,.336,.083,2.01,.198,1)
		w.sockets.append(frame*Vector3(side*1.91,2.39,1.06))
	var marquee=theatre.title(theatre,"RENT  PARTY",Vector3(0,3.11,.28),4.75)
	marquee.modulate=Color("ffdc89")
	for i in 3:
		var x=2.016*(i-1)
		w.mark(frame,x,1.65,.28,1.814,1.8,.075,2)
		w.mark(frame,x,.878,.403,1.87,.19,.412,0)
		for j in 9:
			w.mark(frame,x+(j-4)*.157,.41,.275,.092,.314,.07,2)
			w.mark(frame,x+(j-4)*.157,2.459,.325,.063,.114,.059,4)
		var model=Node3D.new()
		theatre.add_child(model)
		theatre.build_voice(model,i)
		model.position=Vector3(x,1.,.544)
		model.scale=Vector3(.96,.96,.48)
		models.append(model)
		var tag=theatre.title(theatre,theatre.PARTS[1][i],Vector3(x,.884,.628),1.5)
		bulbs.append(tag)
	guard(w,frame.translated_local(Vector3(0,0,.19)),Vector3(6.46,2.72,.87))


func animate(w,p):
	if not theatre:return
	var offset=p-theatre.position
	theatre.visible=offset.z>-.1 and offset.length_squared()<34.*34.
	if not theatre.visible:return
	theatre.tick(w.get_process_delta_time())
	var music=w.calls.roost
	var live=music.active and music.active.address=="N11"
	for i in 3:
		var playing=live and (music.active.voices & (1<<i))
		var hit=music.birds[i].hit if playing else 0.
		var sway=sin(theatre.age*1.9+2.1*i)
		var puppet=models[i]
		puppet.rotation.z=sway*(.066 if playing else .021)+hit*(.11 if i%2 else -.11)
		puppet.scale=Vector3(.96-.082*hit,.96+.17*hit,.48)
		bulbs[i].modulate=Color("74ffe0") if playing else Color("ffdc89")
