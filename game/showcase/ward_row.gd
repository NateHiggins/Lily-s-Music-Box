extends "res://showcase/ink_stage.gd"
## After-hours windows on the workroom backs and festoons over the court.
## Mount to surveyed brick and existing kiosks. No new ground obstructions.
var street
var plaza = preload("res://showcase/ward_plaza.gd").new()
var stands = {}
var displays = []
var postmen = []
var soundings = 0
var pools = []
var spans = 0
const SIGNS = ["ALTERATIONS","THE SECOND HAND","FIRST PROOF","PARCEL SCALE","THE SPOOL","COLLARS & CUFFS"]


func post(j,base):
	if j not in [6,23,28]:
		return
	stands[j] = base.origin + Vector3.UP*7.65
	for s in [-1,1]:
		street.mark(base,s*1.49,5.35,0,.09,4.6,.09,0)
		for y in [3.39,6.52,7.45]:
			street.mark(base,s*1.49,y,0,.15,.09,.15,1)
		street.mark(base,s*1.49,7.69,0,.15,.24,.15,4)
	street.mark(base,0,7.57,0,3.2,.17,.12,0)


func span(start,end,count):
	if not stands.has(start) or not stands.has(end):
		return
	var a = stands[start]
	var b2 = stands[end]
	if not street.trace(a,b2).is_empty():
		return
	spans += 1
	var prev = a
	for j in range(1,count+1):
		var u = float(j)/count
		var pt = a.lerp(b2,u)-Vector3.UP*sin(u*PI)*1.67
		var delta = pt-prev
		var segment = Transform3D(Basis(Quaternion(Vector3.RIGHT,delta.normalized())),(pt+prev)*.5)
		street.mark(segment,0,0,0,delta.length()+.03,.031,.031,0)
		prev = pt
		if j%2==0:
			continue
		if j==count:continue
		var height = .33 if j%3 else .6
		var stem = Transform3D(Basis.IDENTITY,pt)
		street.mark(stem,0,-height*.5,0,.027,height,.027,0)
		street.mark(stem,0,-height,0,.48,.086,.48,1)
		street.mark(stem,0,-height-.28,0,.336,.482,.336,4 if j%4 else 7)
		street.mark(stem,0,-height-.55,0,.38,.074,.38,0)
		if j%6==3:
			street.sockets.append(pt-Vector3.UP*3.1)
			var down = street.trace(pt,pt-Vector3.UP*11.)
			if not down.is_empty() and down.normal.y>.96:
				var tile = Transform3D(Basis(Quaternion(Vector3.UP,down.normal)),down.position)
				# Painted pavers follow the grade directly under the garland.
				for column in 5:
					for slab in 3:
						street.mark(tile,(column-2)*.57+(slab%2)*.18,-.012,(slab-1)*.466,.559,.029,.455,3 if (slab+column)%3 else 0)
				var light = SpotLight3D.new()
				add_child(light)
				light.position = pt-Vector3.UP*.69
				light.rotation.x = -PI*.5
				light.spot_range = 10.
				light.spot_angle = 54.
				light.light_color = Color("ffd19a") if j%12==3 else Color("91caca")
				light.light_energy = 12.
				light.shadow_enabled = false
				light.hide()
				pools.append(light)
				for k in 3:
					street.mark(tile,k*.24,.004,0,.176,.007,.29,1)


func mount():
	add_child(plaza)
	plaza.mount(self)
	hang_wash()
	street.flush()
	span(28,6,32)
	# The warehouse block divides the courts. Tie each free end into
	# its own street wall, never through the intervening building.
	for pair in [[23,Vector3(47.,6.5,-182.)],[6,Vector3(-76.,6.1,-214.)]]:
		var start=pair[0]
		var direction=Vector3.BACK if start==23 else Vector3.FORWARD
		var hit=street.trace(pair[1],pair[1]+direction*9.)
		if hit.is_empty() or hit.collider.name!="HorizonCollision":continue
		var anchor=hit.position-direction*.07
		stands[-start]=anchor
		street.mark(Transform3D(Basis.IDENTITY,anchor),0,0,0,.42,.52,.24,0)
		span(start,-start,18)
	street.flush()
	# Midground workshop gables face the route in from the two tram stops.
	for sign in [-1,1]:
		for j in 3:
			# The street samples shutter centres at 6n+3. Use the piers
			# between them so a blind cannot be drawn over the glass.
			var x = sign*[12.,18.,30.][j]
			var ray = Vector3(x,1.44,-183.)
			var hit = street.trace(ray,ray+Vector3.FORWARD*6.)
			if hit.is_empty() or hit.collider.name!="MidgroundCollision" or hit.normal.z<.99:
				continue
			var floor_hit = street.trace(hit.position+Vector3.BACK*.6,hit.position+Vector3.BACK*.6-Vector3.UP*3.)
			if floor_hit.is_empty() or floor_hit.normal.y<.94:
				continue
			var point = hit.position
			point.y = floor_hit.position.y
			if not fits(point):continue
			window(point,(j if sign==1 else 3+j),sign)
	street.flush()
	print("AFTER HOURS windows ",displays.size()," masts ",stands.size()," lines ",spans," pools ",pools.size())


func fits(point):
	for x in [-1.22,1.22]:
		for y in [.26,3.49]:
			var at = point+Vector3(x,y,0)
			var hit = street.trace(at+Vector3.BACK*.5,at-Vector3.BACK*.15)
			if hit.is_empty() or hit.position.distance_to(at)>.1:return false
	return true


func window(at,kind,side):
	var base = Transform3D(Basis.IDENTITY,at)
	street.sockets.append(at+Vector3(0,2.6,1.25))
	# Porcelain bulkhead, mirror-backed display and a gilt scalloped canopy.
	street.mark(base,0,1.75,.061,2.53,3.43,.118,0)
	street.mark(base,0,1.77,.128,2.23,1.94,.046,4 if kind%2==0 else 7)
	street.mark(base,0,.414,.17,2.18,.666,.135,6)
	for s in [-1,1]:
		street.mark(base,s*1.18,1.74,.203,.16,3.36,.16,1)
		for y in [.23,.74,2.74,3.36]:
			street.mark(base,s*1.18,y,.23,.241,.114,.205,0)
	for y in [.79,2.76,3.29]:
		street.mark(base,0,y,.222,2.67,.104,.362,1)
	for j in 15:
		var x = .179*(j-7)
		street.mark(base,x,3.42,.341,.178,.09,.628,6 if j%2 else 5)
		street.mark(base,x,3.367,.64,.179,.153,.049,6 if j%2 else 5)
		if j%2:
			street.mark(base,x,.41,.256,.054,.495,.031,1)
	var label = title(self,SIGNS[kind],at+Vector3(0,3.031,.162),2.07)
	label.modulate=Color("fff0ce")
	label.visibility_range_end=28.
	var actor = Node3D.new()
	add_child(actor)
	actor.position=at+Vector3(0,1.79,.268)
	displays.append([actor,kind,side,actor.position.y])
	match kind:
		0:
			street.mark(base,0,1.58,.193,.056,1.56,.043,0)
			street.mark(base,0,.902,.209,.7,.097,.091,0)
			ball(actor,0,.527,0,.197,.193,.113,"Black")
			ball(actor,0,.204,0,.767,.389,.088,"Black")
			box(actor,0,.016,0,.404,.52,.084)
			for s in [-1,1]:
				box(actor,s*.386,.036,0,.146,.56,.07).rotation.z=s*.39
			for k in 12:
				box(actor,0,-.178-k*.044,0,.39+k*.052,.067,.084)
			for k in 3:
				ball(actor,0,.224-k*.102,.062,.045,.045,.041,"Pearl")
		1:
			for k in 12:
				var angle=TAU*k/12.
				var tick_base=base*Transform3D(Basis(Vector3.BACK,-angle),Vector3(0,1.79,.209))
				street.mark(tick_base,0,.771,0,.058,.162 if k%3==0 else .094,.04,0)
			box(actor,0,.327,0,.053,.77,.051)
			box(actor,-.235,0,0,.555,.089,.048)
			ball(actor,0,0,.039,.16,.16,.071,"Black")
		2:
			for s in [-1,1]:
				street.mark(base,s*.718,1.72,.201,.092,1.76,.098,0)
			for k in 5:
				street.mark(base,0,.89+k*.069,.218,1.31-k*.03,.062,.109,0 if k%2 else 5)
			box(actor,0,.438,0,.164,.849,.086)
			box(actor,0,0,0,1.44,.18,.103)
			box(actor,0,-.124,0,1.09,.106,.076)
		3:
			# Twin pans on a rocking jeweller’s balance.
			street.mark(base,0,1.61,.177,.083,1.48,.028,0)
			street.mark(base,0,.94,.207,.74,.132,.063,0)
			box(actor,0,.216,0,1.68,.065,.051)
			for s in [-1,1]:
				for edge in [-1,1]:
					bar(actor,Vector3(.659*s,.21,0),Vector3(.659*s+.222*edge,-.38,0),.024)
				ball(actor,.659*s,-.389,0,.543,.117,.086,"Black")
				for k in (3 if s==1 else 1):
					box(actor,.659*s,-.3+k*.084,0,.276,.069,.04)
			ball(actor,0,.082,0,.354,.364,.077,"Black")
		4:
			# Cinema reel with five cutouts and a strip of perforated leader.
			ball(actor,0,0,0,1.42,1.42,.062,"Black")
			for i in 5:
				var angle = TAU*i/5.
				ball(actor,.452*cos(angle),.452*sin(angle),.04,.342,.342,.02,"Gold")
			street.mark(base,.68,1.41,.224,.146,1.1,.032,0)
			for i in 8:
				street.mark(base,.71,.99+i*.126,.253,.04,.069,.022,5)
		5:
			# A bow tie tries to keep up with its collar.
			for s in [-1,1]:
				box(actor,s*.238,.09,0,.54,.371,.046).rotation.z=s*.58
				ball(actor,s*.281,-.291,0,.58,.38,.083,"Black")
				ball(actor,s*.236,-.273,.058,.085,.085,.028,"Pearl")
			ball(actor,0,-.258,0,.223,.247,.097,"Black")
	face(actor,0,.079,.085,1.14)


# Reuse a few puppets for the nearest delivered letters. The receipt itself
# stays with the address for the entire session.
func fold():
	var puppet = Node3D.new()
	add_child(puppet)
	box(puppet,0,0,0,.68,.434,.055,"Black")
	box(puppet,0,0,.022,.649,.402,.04,"Pearl")
	for side in [-1,1]:
		box(puppet,.147*side,.105,.05,.354,.022,.023).rotation.z=.54*side
		ball(puppet,.139*side,-.239,.02,.184,.093,.139,"Black")
	ball(puppet,0,.014,.069,.275,.215,.06,"Black")
	face(puppet,0,.017,.117,.92)
	var hands = []
	for side in [-1,1]:
		hands.append(arm(puppet,Vector3(side*.303,0,0),side,.457))
	var sender = title(puppet,"",Vector3(0,-.153,.062),.45)
	sender.pixel_size=.00116
	sender.modulate=Color("29191b")
	sender.outline_size=0
	var voice = chime(puppet,659.25)
	voice.volume_db=-19.
	postmen.append({"node":puppet,"hands":hands,"sender":sender,"key":null,"voice":voice,
		"hello":0.,"noticed":false,"phase":0.})


func refresh(active,receipts):
	while postmen.size()<mini(active.size(),4):fold()
	for guy in postmen:
		if guy.key!=null and guy.key in active:
			active.erase(guy.key)
			continue
		guy.node.hide()
		guy.key=null
	for guy in postmen:
		if guy.key!=null or active.is_empty():continue
		var key = active.keys()[0]
		var site = active[key]
		active.erase(key)
		guy.key=key
		guy.node.show()
		guy.noticed=false
		guy.phase=site.seed%17
		guy.sender.text=receipts[key]
		var booth = site.has("stoop")
		var offset = Vector3(0,2.265,.135) if booth else Vector3(.565,1.55,.349)
		guy.node.transform = site.base * Transform3D(Basis.IDENTITY,offset)
		guy.node.scale = Vector3.ONE*(.62 if booth else .716)


func advance(delta,pos):
	street.blocks.advance(delta,pos)
	street.galleries.piano.advance(street,delta,pos)
	tick(delta)
	street.listening.advance(street,delta,pos)
	street.bays.watch(street,delta,pos)
	plaza.advance(self,delta,pos)
	washday(delta,pos)
	for light in pools:
		var d2 = light.position.distance_squared_to(pos)
		light.visible = d2<27.*27.
		if light.visible:
			light.light_energy = 14.*(1.-smoothstep(16.*16.,27.*27.,d2))
	for display in displays:
		var actor=display[0]
		actor.visible=actor.position.distance_squared_to(pos)<1250.
		if not actor.visible:continue
		var nearby=1.-smoothstep(2.,8.,actor.position.distance_to(pos))
		var beat = age*2.4+display[2] if not busy else b*PI
		match display[1]:
			0: actor.rotation.z=sin(beat)*(.053+.14*nearby)
			1: actor.rotation.z=-display[2]*floor(age*2.)*TAU/60.+nearby*sin(beat)*.49
			2: actor.position.y=display[3]+.22*cos(beat)*(.34+nearby)
			3: actor.rotation.z=sin(beat*.5)*(.091+.19*nearby)
			4: actor.rotation.z=-floor(age*12.)*.066
			5: actor.rotation.z=sin(beat*2.)*(.074+.16*nearby)
	for guy in postmen:
		if guy.key==null:continue
		var envelope=guy.node
		var offset=eye-envelope.position
		var seen=offset.length_squared()<23. and -watching.dot(offset.normalized())>.84 and envelope.basis.z.dot(offset)>.02
		if seen and not guy.noticed and street.trace(eye,envelope.position).is_empty():
			guy.hello=1.56
			guy.voice.play()
			soundings+=1
			guy.noticed=true
		if offset.length_squared()>49.:guy.noticed=false
		guy.hello=maxf(0.,guy.hello-delta)
		var f=sin(PI*guy.hello/1.56)
		var swing=sin(age*3.+guy.phase)
		envelope.rotation.z=swing*(.068+.18*f)
		guy.hands[0].position=Vector3(-.457,-.093+.075*swing,.036)
		guy.hands[1].position=Vector3(.437+.088*f*sin(17.*age),.054+.309*f,.047)


# The dye works backing onto Night Edition. The cross-alley is only 1.75 m
# wide. The hems stay overhead, and all the ironwork sits against masonry.
var washing = []
var calls_heard = 0


func hang_wash():
	for j in 5:
		var x = 14.+4.*j
		var y = 3.17+.21*(j%2)
		var center = Vector3(x,y,-218.32)
		var near = street.trace(center,center+Vector3.BACK*1.3)
		var far = street.trace(center,center+Vector3.FORWARD*1.3)
		if near.is_empty() or far.is_empty():continue
		if near.collider.name!="MidgroundCollision" or far.collider.name!="HorizonCollision":continue
		var a = near.position
		var b2 = far.position
		var prev = a
		for k in range(1,9):
			var f = k*.125
			var p = a.lerp(b2,f)-Vector3.UP*.135*sin(PI*f)
			var run = p-prev
			street.mark(Transform3D(Basis(Quaternion(Vector3.RIGHT,run.normalized())),(prev+p)*.5),0,0,0,run.length()+.004,.024,.024,0)
			prev = p
		for anchor in [a,b2]:
			var mount_at = Transform3D(Basis.IDENTITY,anchor)
			street.mark(mount_at,0,0,0,.24,.38,.17,0)
			for bolt in [-.109,.109]:
				street.mark(mount_at,0,bolt,0,.068,.068,.22,1)
		# Pinned tea towels alternate with striped stockings. A brass clip
		# and a rolled cuff hold the pivot still during each little bow.
		var rack = Node3D.new()
		add_child(rack)
		rack.position = (a+b2)*.5
		rack.rotation.y=PI*.5
		var chorus = []
		for side in [-1,1]:
			var pin = Node3D.new()
			rack.add_child(pin)
			pin.position=Vector3(side*.344,-.111,0)
			var towel = (side==1)==(j%2==0)
			box(pin,0,0,0,.055,.169,.082,"Gold")
			if towel:
				box(pin,0,-.32,0,.47,.606,.046,"Pearl")
				for band in [-.52,-.565]:
					box(pin,0,band,0,.474,.023,.052)
				for fringe in 7:
					box(pin,.062*(fringe-3),-.63,0,.045,.052,.038,"Pearl")
			else:
				box(pin,0,-.28,0,.284,.48,.075)
				box(pin,0,-.091,0,.32,.079,.088,"Pearl")
				ball(pin,.067*side,-.49,0,.441,.208,.108)
				ball(pin,.186*side,-.48,0,.234,.18,.119,"Pearl")
			var faces=[]
			for d in [-1,1]:
				var mask = Node3D.new()
				pin.add_child(mask)
				mask.position=Vector3(0,-.26,d*(.029 if towel else .043))
				if d<0:mask.rotation.y=PI
				if towel:ball(mask,0,.011,.003,.235,.17,.029,"Black")
				face(mask,0,.014,.024,1.15)
				var lip = ball(mask,0,-.101,.018,.099,.045,.038,"Black" if towel else "Pearl")
				faces.append(lip)
			chorus.append([pin,faces,side])
		var voice=chime(rack,[587.33,440.,369.99,440.,293.66][j])
		voice.volume_db=-19.
		washing.append({"rack":rack,"cast":chorus,"voice":voice,"armed":true,"left":0.,"index":j})
		var pipe=Transform3D(Basis.IDENTITY,a+Vector3(.33,0,-.06))
		street.mark(pipe,0,3.85-y,0,.092,7.56,.086,6)
		for h in [.31,1.92,3.56,5.62]:
			street.mark(pipe,0,h-y,0,.14,.099,.117,1)
		if j%2==0:
			street.mark(pipe,0,-.55,-.2,.058,.061,.42,0)
			street.mark(pipe,0,-.69,-.39,.186,.224,.181,4)
			street.mark(pipe,0,-.84,-.39,.219,.074,.213,0)
			street.sockets.append(a+Vector3(0,-1.,-.52))
	# Drain covers spaced between rows of offset setts.
	for i in 43:
		var p = Vector3(13.25+.5*i,.21,-218.32)
		var floor_hit=street.trace(p,p-Vector3.UP*.41)
		if floor_hit.is_empty() or floor_hit.normal.y<.99:continue
		var pavement=Transform3D(Basis.IDENTITY,floor_hit.position)
		for k in 4:
			street.mark(pavement,.24*(k%2),-.012,(k-1.5)*.335,.488,.033,.318,3 if (i+k)%5 else 0)
		street.mark(pavement,0,-.005,.747,.498,.018,.133,0)
		if i%8==2:
			for slot in 9:
				street.mark(pavement,.05*(slot-4),.008,.747,.023,.009,.126,1)
	print("DYE LANE spans ",washing.size())


func washday(delta,pos):
	for line in washing:
		var rack=line.rack
		var diff=pos-rack.position
		rack.visible=diff.length_squared()<26.*26.
		if not rack.visible:
			line.armed=true
			line.left=0.
			continue
		var ahead=absf(diff.x)
		if ahead>3.28 or absf(diff.z)>2.2:line.armed=true
		if line.armed and ahead<2.85 and absf(diff.z)<.97 and absf(pos.y)<.72:
			line.armed=false
			line.left=1.05
			line.voice.pitch_scale=1.+.05946*street.calls.troupe.size()
			line.voice.play()
			calls_heard+=1
		line.left=maxf(0.,line.left-delta)
		for part in line.cast:
			var lift_tick=sin(PI*line.left/1.05)
			var swing=age*2.3+line.index+part[2]*.71
			part[0].rotation.x=.12*sin(swing)+.32*lift_tick*signf(diff.x)
			part[0].rotation.z=part[2]*(.06*cos(swing)+.26*lift_tick)
			for mouth in part[1]:
				mouth.scale.y=.027+.073*lift_tick*absf(sin(16.*line.left))
