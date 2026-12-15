extends RefCounted
## Service pavements behind the shopping arcade. Leave both side
## openings and the lane to Rent Party clear.
var bays = 0
var people = []
var footprints: Array[Rect2] = []
var exchange = preload("res://showcase/ward_exchange.gd").new()
var commons = preload("res://showcase/ward_commons.gd").new()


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
	for kind in ["mailbox", "callbox"]:
		var mail = kind == "mailbox"
		var fixture = Transform3D(frame,Vector3(.83,-.012,44.14 if mail else 55.01))
		w.mark(fixture,0,.6,0,.107 if mail else .211,1.17,.113,0)
		b.castings.fit(w,fixture,kind)
		guard(w,fixture,Vector3(.47 if mail else .39,1.4 if mail else 1.72,.33))
	for x in [-.54,-4.6]:
		people.append(b.routes.size())
		b.routes.append([Vector3(x,0,39.7 if x> -1. else 48.),Vector3.BACK])
	island(w)
	show_window(w)
	east_return(w)
	clear_sills(w)
	b.add_centre_routes()
	exchange.install(w)
	w.flush(68.)
	commons.install(w)
	preload("res://showcase/ward_stops.gd").install(w)


# Service pavement uses the ward datum, 9.795 m behind passage coordinates.
# Move stray verge plants to the foot of the adjacent shopfronts. Use the
# existing garden index, leaving the trees and the source batches intact.
func clear_sills(w):
	const Gates = preload("res://showcase/arcade_thresholds.gd")
	for west in [true, false]:
		var edge = Gates.WEST if west else Gates.EAST
		var lo = (Gates.NEWS if west else Gates.PAWN) - 9.795
		var hi = Gates.REAR - 9.795
		var side = -1. if west else 1.
		var tile = Vector2i(floori(edge/6.), floori(lo/6.))
		for x in range(tile.x-1, tile.x+2):
			for z in range(tile.y-1, tile.y+2):
				var bucket = w.garden.get(Vector2i(x,z), [])
				for i in range(bucket.size()-1,-1,-1):
					var spec = bucket[i]
					var plant = spec[2]
					var at = plant.origin
					var depth = (at.x - edge) * side
					if depth < -.6 or depth > 2.25 or absf(at.y) > .64:
						continue
					if at.z < lo - .24 or at.z > hi + .24:
						continue
					bucket.remove_at(i)
					var corner = lo - .51 if at.z < (lo+hi)*.5 else hi + .51
					plant.origin = Vector3(edge + side*.28, -.009, corner)
					plant.basis = plant.basis.scaled(Vector3.ONE * .36)
					var draw = spec[0]
					var local = draw.global_transform.affine_inverse() * w.global_transform
					draw.multimesh.set_instance_transform(spec[1], local * plant)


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
	# Guards are installed before the guide. Keep their actual rotated
	# footprints in ward space, including the low planters below eye level.
	var box = prop.transform * AABB(-size * .5, size)
	footprints.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))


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
	exchange.animate(w,p)
	commons.animate(w,p)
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


# The east wall faces +X. The two arcade piers end at passage z 58.46
# and 61.34. Set the outer stiles back from their reveals. The pavement
# has its own existing collision at ward y=-.02. Keep this a flush inlay.
func east_return(w):
	var turn = Basis(Vector3.UP, PI*.5)
	var foot = Transform3D(turn, Vector3(26.83, -.02, 60.9 - 9.795))
	for j in range(-5, 6):
		var x = j * 1.27
		w.mark(foot, x, -.012, 1.16, 1.256, .04, 2.31, 3)
		w.mark(foot, x, -.007, 2.4, 1.257, .056, .157, 5)
		w.mark(foot, x, .011, 2.2, 1.25, .007, .041, 1)
		if abs(j) == 4:
			w.mark(foot, x, .012, 1.79, .61, .012, .51, 0)
			for k in range(-3, 4):
				w.mark(foot, x + k*.074, .021, 1.79, .021, .012, .46, 1)
	for diner in [false, true]:
		var center = 64.6 if diner else 56.16
		var f = Transform3D(turn, Vector3(26.83, 0, center - 9.795))
		var bays_across = 3 if diner else 2
		var width = 6.24 if diner else 4.32
		var step = width / bays_across
		var paint = 6 if diner else 2
		w.mark(f, 0, 1.69, .021, width, 3.38, .064, paint)
		for y in [.12, .68, 2.68, 3.24, 3.36]:
			w.mark(f, 0, y, .083, width, .076, .158, 0)
			w.mark(f, 0, y+.036, .17, width, .024, .04, 1)
		for j in bays_across + 1:
			var x = j*step - width*.5
			w.mark(f, x, 1.38, .093, .14, 2.76, .194, 3)
			w.mark(f, x, 1.53, .198, .037, 2.01, .028, 1)
			w.mark(f, x, 2.59, .109, .195, .15, .24, 5)
		var sign = Node3D.new()
		w.add_child(sign)
		sign.transform = f
		var words = "LUNCHEONETTE   •   COFFEE" if diner else "PAWN   •   LOANS"
		var label = w.row.title(sign, words, Vector3(0, 2.955, .079), width-.44)
		label.modulate = Color("ffe0a4")
		label.visibility_range_end = 43.
		for j in bays_across:
			var bay_frame = f.translated_local(Vector3((j+.5)*step-width*.5, 0, 0))
			east_window(w, bay_frame, step-.17, diner, j)


func east_window(w, f, width, diner, j):
	w.mark(f, 0, 1.68, .071, width, 1.91, .033, 0)
	w.mark(f, 0, .38, .075, width-.18, .36, .04, 1)
	w.mark(f, 0, .38, .104, width-.23, .31, .027, 6 if diner else 2)
	for k in range(-2, 3):
		var x = k*width/5.
		w.mark(f, x, 2.36, .093, width/5.-.031, .37, .035, 4 if k%2 else 5)
		w.mark(f, x, 1.38, .091, width/5.-.031, 1.25, .023, 2 if diner else 6)
	w.mark(f, 0, 2.11, .176, width, .07, .32, 1)
	w.mark(f, 0, .76, .16, width, .074, .31, 5)
	if j == 0 or (diner and j == 2):
		w.sockets.append(f*Vector3(0, 2.33, .92))
	if diner:
		# Striped scalloped valance above the soda counter and stacked cups.
		var awning = f*Transform3D(Basis(Vector3.RIGHT,.38), Vector3(0,2.63,.08))
		for k in range(-4,5):
			var x = k*width/9.
			var tone = 5 if k%2 else 6
			w.mark(awning, x, 0, .329, width/9.-.003, .05, .65, tone)
			w.mark(awning, x, -.063, .645, width/9.-.008, .145, .042, tone)
		for k in range(-2,3):
			var x = k*.31
			for level in range(1+posmod(j+k,3)):
				w.mark(f,x,.862+level*.115,.199,.155,.113,.134,5)
				w.mark(f,x+.092,.866+level*.115,.196,.06,.056,.058,1)
		w.mark(f,0,1.62,.137,width,.054,.09,1)
		for k in range(-3,4):
			w.mark(f,k*.26,1.84,.134,.16,.34,.037,5 if k%2 else 6)
	elif j == 0:
		# Three brass pawn balls behind the wicket. Keep the next bay clear
		# for the projecting machinery already fitted to the east wall.
		for k in [-1,0,1]:
			var y = 1.18 if k==0 else 1.56
			w.mark(f,k*.437,(2.09+y)*.5,.147,.024,2.09-y,.025,1)
			for angle in [0., PI*.25]:
				var ball = f*Transform3D(Basis(Vector3.BACK,angle),Vector3(k*.437,y,.181))
				w.mark(ball,0,0,0,.321,.321,.108 if angle==0. else .112,1)
			w.mark(f,k*.437-.06,y+.068,.241,.064,.058,.023,4)
		for k in range(-5,6):
			w.mark(f,k*.165,1.43,.271,.019,1.25,.018,0)
