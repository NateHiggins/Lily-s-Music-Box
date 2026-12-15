extends RefCounted
## The yard behind the Orison. Numbered chalk steps, a return run and
## a string of lanterns. Crossing this court never claims an input.
var lines = 0
var squares = []
var digits = []
var direction = 1
var filled = 0
var laps = 0
var tone
var prize
var won_at = -100.
const CENTRE = Vector3(3,0,-32)
const SCALE = [0,2,4,7,9,12,14,16]


func install(w):
	for x in [-18,-8,2,12,20]:
		var at = Vector3(x,5.25,-32)
		var north = w.trace(at,at+Vector3.FORWARD*15.)
		var south = w.trace(at,at+Vector3.BACK*15.)
		if not north or not south:continue
		var length = north.position.distance_to(south.position)
		if length<4.:continue
		var a = north.position + Vector3.BACK*.12
		var b = south.position + Vector3.FORWARD*.12
		if w.trace(a,b):continue
		lines += 1
		for end in [a,b]:
			var base = Transform3D(Basis.IDENTITY,end)
			w.mark(base,0,0,0,.24,.42,.29,0)
			for s in [-1,1]:
				w.mark(base,0,s*.14,0,.31,.05,.32,1)
		var segments = maxi(6,2*ceili(length/2.7))
		var prev = a
		for j in range(1,segments+1):
			var u = float(j)/segments
			var pt = a.lerp(b,u)-Vector3.UP*sin(u*PI)*minf(1.48,length*.071)
			var cord = Transform3D(Basis(Quaternion(Vector3.RIGHT,prev.direction_to(pt))),prev.lerp(pt,.5))
			w.mark(cord,0,0,0,prev.distance_to(pt)+.014,.026,.026,0)
			prev = pt
			if j==segments:continue
			var lamp = Transform3D(Basis(Vector3.UP,.78),pt)
			if j%2==0:
				# Strips of folded bunting between shades.
				for k in 4:
					w.mark(lamp,0,-.046-.09*k,0,.36-k*.089,.092,.029,6 if j%4==0 else 5)
				continue
			w.mark(lamp,0,-.116,0,.036,.23,.036,0)
			w.mark(lamp,0,-.227,0,.38,.073,.38,1)
			w.mark(lamp,0,-.46,0,.295,.41,.295,4 if j%4==1 else 7)
			w.mark(lamp,0,-.68,0,.34,.058,.34,0)
			for y in [-.38,-.53]:
				w.mark(lamp,0,y,0,.306,.018,.306,2)
			if j%6==3 or segments==6 and j==1:
				w.sockets.append(pt-Vector3.UP*1.04)
		w.flush()
	# A staggered run of porch lights over the narrow western passage.
	for x in [-16,-21]:
		var at=Vector3(x,2.82,-32)
		var rear=w.trace(at,at+Vector3.FORWARD*3.)
		if not rear or rear.normal.z<.95:continue
		var bracket=Transform3D(Basis.IDENTITY,rear.position)
		w.mark(bracket,0,0,.046,.24,.58,.1,0)
		w.mark(bracket,0,.22,.43,.071,.071,.86,1)
		w.mark(bracket,0,.11,.74,.096,.22,.096,0)
		w.mark(bracket,0,0,.74,.47,.077,.47,6)
		w.mark(bracket,0,-.23,.74,.33,.397,.33,4)
		w.mark(bracket,0,-.46,.74,.41,.077,.41,0)
		w.sockets.append(bracket*Vector3(0,-.68,.76))
		# Brass-rimmed service hatches below the sconces.
		w.mark(bracket,0,-1.54,.04,1.68,1.33,.084,2)
		w.mark(bracket,0,-1.54,.09,1.52,1.17,.035,6)
		for j in 8:
			w.mark(bracket,0,-1.88+j*.11,.115,1.37,.05,.052,0)
		for side in [-1,1]:
			w.mark(bracket,side*.75,-1.54,.137,.044,1.24,.054,1)
			w.mark(bracket,0,-1.54+side*.6,.137,1.54,.044,.054,1)
		w.mark(bracket,0,-2.22,.16,1.78,.12,.34,3)
	var yard = w.blocks.ground(CENTRE)
	if not yard:return
	for i in 8:
		var point = yard.position+Vector3.RIGHT*(i-3.5)*1.45
		var ground = w.blocks.ground(point)
		if not ground:continue
		var base = Transform3D(Basis.IDENTITY,ground.position)
		for s in [-1,1]:
			w.mark(base,.683*s,.009,0,.041,.014,1.58,5)
			w.mark(base,0,.009,.79*s,1.42,.014,.041,5)
		if i%3==1:
			w.mark(base,0,.009,0,1.39,.014,.036,5)
		for j in (2 if i%3==1 else 1):
			var z = (j-.5)*.79 if i%3==1 else 0.
			var numeral = w.row.title(w,str(i+1),base.origin+Vector3(0,.024,z),.39)
			numeral.rotation = Vector3(-PI*.5,-PI*.5,0)
			numeral.visibility_range_end=20.
			numeral.outline_size=5
			digits.append(numeral)
		var light = MeshInstance3D.new()
		light.mesh = BoxMesh.new()
		light.mesh.size = Vector3(1.24,.012,1.44)
		light.mesh.material = w.materials[6]
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(light)
		light.position=base.origin+Vector3.UP*.011
		light.visibility_range_end=26.
		light.hide()
		squares.append(light)
	w.flush()
	tone = w.row.chime(w,329.63)
	tone.volume_db = -14.
	prize = w.row.cast(w,"Quaver",CENTRE)
	prize.hide()


func advance(w,p):
	if squares.size()!=8:return
	var now = w.row.age
	var since = now-won_at
	if since<2.2:
		var t = since/2.2
		var sign_dir = -direction
		prize.position = CENTRE + Vector3(sign_dir*(5.-10.*t),.32+2.58*sin(PI*t),sin(TAU*t))
		prize.rotation.y=atan2(p.x-prize.position.x,p.z-prize.position.z)
		prize.rotation.z=.48*sin(2.*TAU*t)
		prize.scale=Vector3.ONE*(.17+.82*sin(PI*t))
		prize.show()
		for i in 8:
			squares[i].visible = absf(squares[i].position.x-prize.position.x)<1.42
			squares[i].mesh.material = w.materials[7]
	elif prize.visible:
		prize.hide()
		for light in squares:light.hide()
	if absf(p.z-CENTRE.z)>1.36 or absf(p.x-CENTRE.x)>7.:
		if filled>0:
			for light in squares:light.hide()
			filled=0
		return
	if since<2.2:return
	if not filled:
		var facing = -1 if p.x>CENTRE.x else 1
		if facing!=direction:direction=facing
		for numeral in digits:numeral.rotation.y=-direction*PI*.5
	for i in 8:
		var light=squares[i]
		var delta=p-light.position
		if absf(delta.x)>.63 or absf(delta.z)>.82 or absf(delta.y)>.28:continue
		if not filled and i in [0,7]:direction=1 if i==0 else -1
		if i!=(filled if direction==1 else 7-filled):return
		light.mesh.material = w.materials[6]
		light.show()
		if not w.row.busy and not w.calls.roost.active:
			tone.position = light.position+Vector3.UP*.18
			tone.pitch_scale=pow(2.,SCALE[i]/12.)
			tone.play()
		filled+=1
		if filled==8:
			won_at=now
			laps+=1
			direction*=-1
			filled=0
		return
