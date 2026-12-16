extends Node3D
## Reusable Blender stock. Each mounted works owns only presentation state.
const FACE := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const PAINT := {"gold":["brass","f5bb54"],"oak":["wood_dark","aa5330"],"ink":["bakelite_black","191725"],"ivory":["porcelain","ffe6b4"],"red":["porcelain","dd2538"],"jade":["porcelain","12897e"],"plum":["porcelain","5e2454"],"blue":["porcelain","203e63"],"lamp":["porcelain","ffce72"],"mint":["porcelain","55ffcf"],"silver":["brass","b7dbed"],"rose":["porcelain","ff7683"]}
var library := {}
var finishes := {}
var pieces := {}
var m
var kind := ""
var clock := 0.
var table: Node3D
var field: Node3D
var last_game
var age := 0.
var dots: MultiMesh
var last_tiles := PackedByteArray()
var panel
var boxes: Array
var counter
var pilot

func load_stock() -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/arcade_works.glb"),"",state)!=OK: return false
	var scene := doc.generate_scene(state)
	if not scene: return false
	for k in PAINT:
		var key: String = PAINT[k][0]
		var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.uv1_scale = Vector3.ONE / float(MatLib.SETS[key][3])
		mat.normal_scale = .12
		mat.roughness = .36
		mat.albedo_color = Color(PAINT[k][1])
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = .95 if k in ["lamp","mint"] else .16
		finishes[k] = mat
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		var bits := str(node.name).split("_")
		if not library.has(bits[0]): library[bits[0]] = []
		library[bits[0]].append([node.mesh,finishes[bits[1]]])
	scene.free()
	return library.has("Deck")

func _part(id:String, stock:String, parent:Node3D, at:Vector3) -> Node3D:
	if not pieces.has(id):
		var root := Node3D.new()
		parent.add_child(root)
		root.name = id
		for item in library[stock]:
			var mesh := MeshInstance3D.new()
			mesh.mesh = item[0]
			mesh.material_override = item[1]
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mesh)
		pieces[id] = root
	var piece:Node3D = pieces[id]
	piece.position = at*.001
	return piece

func _tile(id:String, parent:Node3D, at:Vector3, size:Vector3, tint:String) -> Node3D:
	var tile := _part(id,"Tile",parent,at)
	tile.scale = size*.1
	tile.get_child(0).material_override = finishes[tint]
	return tile

func _text(id:String, parent:Node3D, at:Vector3, words:String, height:float, color:="#ffdc91", width:=680.) -> void:
	if not pieces.has(id):
		var sign := Label3D.new()
		sign.font = FACE
		sign.font_size = 64
		sign.outline_size = 4
		sign.outline_modulate = Color("#21182a")
		parent.add_child(sign)
		pieces[id] = sign
	var label:Label3D = pieces[id]
	label.position = at*.001
	label.modulate = Color(color)
	if label.text != words:
		label.text = words
		var length := FACE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
		label.pixel_size = .001*minf(height/64.,width/maxf(1.,length))

func attach(machine, game:String, title:String) -> void:
	var unit = get_script().new()
	unit.library = library
	unit.finishes = finishes
	unit.m = machine
	unit.kind = game
	machine.box.add_child(unit)
	unit.process_priority = 4
	unit.assemble(title)

func assemble(title:String) -> void:
	if kind=="penny":
		field = Node3D.new()
		add_child(field)
		return
	if kind=="pinball":
		_part("Body","Desk",self,Vector3.ZERO)
		table = _part("Deck","Deck",self,Vector3(0,1043,146))
		table.rotation.x = deg_to_rad(-66.)
		m.deck = table
		_part("trim","DeskTrim",table,Vector3.ZERO)
		_text("title",self,Vector3(0,1504,-265),title.to_upper(),60.,"#ffdf9c",345.)
		_text("sub",self,Vector3(0,1435,-265),"NORMAL WORKING CONDITIONS",23.)
		for i in 3:
			var cap := _part("cap%d"%i,"Cap",table,_p(m.PINS[i],44))
			_text("key%d"%i,cap,Vector3(0,0,17),"NWC"[i],38.,"#18213a")
	else:
		var shell := "Theatre" if kind=="lily" else "Terminus" if kind=="tram" else "Tenement"
		_part("Body",shell,self,Vector3.ZERO)
		_text("title",self,Vector3(0,1625,273),title.to_upper(),59.)
		if kind=="lily":
			for i in 7: _part("cam%d"%i,"Cam",self,Vector3((i-3)*96,1138,261))
		elif kind=="tram":
			for i in 9: _text("station%d"%i,self,Vector3((i-4)*74,1163,279),str(i+1),36.)
		else:
			for i in 16: _part("pane%d"%i,"Pane",self,_face(249+i%4*74,138+i/4*74,267))
	_process(0.)

func _process(dt:float) -> void:
	age += dt
	if not m:
		_signal_room(dt)
		return
	clock += dt
	if m.phase==m.CARD and clock<.083 and dt>0.: return
	clock = 0.
	match kind:
		"pinball": _desk()
		"lily": _midway()
		"penny": _penny(dt)
		_: _street(dt)

func _p(xy:Vector2,h:float) -> Vector3:
	return Vector3((xy.x-354.)*1.8,(255.-xy.y)*1.8,h)

func _face(x:float,y:float,z:float) -> Vector3:
	return Vector3(x-360.,1550.-y,z)

func _desk() -> void:
	_part("ball","Marble",table,_p(m.ball,16)).visible = m.balls>0
	_tile("needle",table,_p(Vector2(499,194+m.charge*180),5),Vector3(46,8,6),"mint" if m.charge>=.55 and m.charge<=.72 else "red").visible = m.waiting
	var head := _p(Vector2(499,434+m.charge*38),16)
	var rod := _part("plunger","Plunger",table,head)
	rod.scale.y = 1.88
	m.plunger_knob = rod.to_global(Vector3(0,-.125,0))
	_part("coil","Spring",table,head).scale.y = 1.-m.charge*.52
	_tile("gate",table,_p(Vector2(499,109),16),Vector3(54,6,21),"red").visible = not m.gate_open
	for i in 2:
		var d:Vector2 = m._tip(i)-m.HINGES[i]
		_part("flip%d"%i,"Stapler",table,_p(m.HINGES[i],1)).rotation.z = atan2(-d.y,d.x)
		var gauge := _part("g%d"%i,"Hand",self,Vector3(520*i-260,1510,-227))
		gauge.scale = Vector3.ONE*.72
		gauge.rotation.z = PI*(.5-(m.charge if i else float(m.balls)/m.credit))
	_part("clock","Hand",self,Vector3(0,1685,-242)).rotation.z = -age*.105
	for i in 3:
		var cap:Node3D = pieces["cap%d"%i]
		cap.position.z = .044+float(m.flash[i])*.045
		var lit:bool = (m.lights & (1<<i))!=0
		for mesh in cap.get_children():
			if mesh is MeshInstance3D and mesh.material_override in [finishes.lamp,finishes.mint]:
				mesh.material_override = finishes.mint if lit else finishes.lamp
	var score:String = "%06d"%m.points
	for i in 6: _text("score%d"%i,self,Vector3(i*92-230,1287,-251),score[i],66.)
	var header: String = m.club_header
	if header.is_empty():
		header = "BEST  %06d     •     BALLS  %d" % [m.best, m.balls]
	_text("best",self,Vector3(0,1380,-264),header,29.)
	_text("stamp",table,_p(Vector2(337,278),3),m.stamp if m.bonus>0 else "N • W • C   +1000",26.,"#991932",290.)
	var hint := "GOLD → N   +500" if m.waiting or m.skill else "LIGHT ALL 3"
	if m.overtime > 0.:
		hint = "DOUBLE POINTS  %.1f" % m.overtime
	if not m.club_footer.is_empty(): hint = m.club_footer
	_text("hint",table,_p(Vector2(337,300),3),hint,21.,"#123c49",272.)
	var msg: String = m.notice
	if not msg:
		if m.phase == m.BELL: msg = "SHIFT OVER"
		elif m.pulling: msg = "POWER   %d%%" % (m.charge * 100)
		else: msg = "HOLD   •   LET GO" if m.waiting else "KEEP IT UP!"
	_text("status",table,Vector3(-46,-429,5),msg,27.,"#ffd197" if not m.skill else "#56ffca",435.)


func _link(id:String, parent:Node3D, a:Vector3, b:Vector3, w:float, tint:String) -> void:
	var beam := _tile(id,parent,(a+b)*.5,Vector3(a.distance_to(b),w,w),tint)
	beam.rotation.z = atan2(b.y-a.y,b.x-a.x)

func _midway() -> void:
	var t = m.track
	var run:float = t.distance
	for i in 7: pieces["cam%d"%i].rotation.z = run/41.
	# Twin straight runs and two semicircular returns. Positive rotation
	# carries the top flight to the left.
	var length := 576.*2+TAU*43.
	for i in 60:
		var u := fmod(i*length/60.+run,length)
		var at := Vector3(288.-u,1181,249)
		var a := 0.
		if u>576.:
			a = minf(PI,(u-576.)/43.)
			at = Vector3(-288.-43.*sin(a),1138+43.*cos(a),249)
		if u>576.+PI*43.:
			at.x = -288.+u-576.-PI*43.
		if u>1152.+PI*43.:
			a = PI+(u-1152.-PI*43.)/43.
			at = Vector3(288.-43.*sin(a),1138+43.*cos(a),249)
		_part("slat%d"%i,"Slat",self,at).rotation.z = a
	var rise:float = t.height*(1.-smoothstep(0.,.16,m.bow))
	var body := Vector3(-212,1216+rise,265)
	var joint := Vector3(-212-sqrt(12100.-pow((30.+rise)*.5,2)),1186+(30.+rise)*.5,225)
	_link("link1",self,Vector3(-212,1186,225),joint,9,"gold")
	_link("link2",self,joint,body-Vector3(0,0,40),9,"silver")
	_part("fulcrum","Pin",self,joint+Vector3.BACK*6)
	var doll := _part("doll","Doll",self,body)
	doll.rotation.z = -.12-.84*smoothstep(0.,.33,m.bow)
	doll.scale.y = 1.-.10*sin(PI*m.landing/.12)
	for i in 2:
		var s := i*2-1
		var stride:float = s*(.85 if t.height>3. else .53*sin(run*.064))
		_part("foot%d"%i,"Boot",self,body+Vector3(0,-2,s*9)).rotation.z = stride
		_part("glove%d"%i,"Arm",doll,Vector3(0,15,14*s)).rotation.z = -stride*1.6
	for i in 4:
		var id := "ob%d"%i
		if not pieces.has(id):
			var rack := Node3D.new()
			add_child(rack)
			pieces[id] = rack
			_part(id+"drum","Snare",rack,Vector3.ZERO)
			_part(id+"pair","Snare",rack,Vector3.ZERO)
			_part(id+"spring","Spring",rack,Vector3.ZERO)
			_part(id+"stop","Stop",rack,Vector3.ZERO)
			_part(id+"note","Note",rack,Vector3(0,181,0))
		var ob:Node3D = pieces[id]
		ob.visible = i<t.obstacles.size() and absf(t.obstacles[i].x-360.)<318.
		if not ob.visible: continue
		var item:Dictionary = t.obstacles[i]
		ob.position = _face(item.x,364,258)*.001
		_relay_badge(ob, id, item)
		var h:float = m.Track.top(item)*(1.-.91*item.compression)
		var pair:bool = item.kind==2
		for j in 2:
			var drum:Node3D = pieces[id+("pair" if j else "drum")]
			drum.visible = pair or (item.kind==0 and j==0)
			drum.position.x = (.025 if j else -.025) if pair else 0.
			drum.scale.y = h/56.
		for key in ["spring","stop"]:
			pieces[id+key].visible = item.kind==1
			pieces[id+key].position.y = (h-6.)*.001
		pieces[id+"spring"].scale.y = maxf(.01,(h-6.)/66.)
		pieces[id+"note"].visible = not (item.hit or item.taken or item.passed)
		pieces[id+"note"].rotation.y = .75*sin(run*.033)
	_tile("rail",self,Vector3(0,1080,283),Vector3(698,39,10),"ink")
	if m.club_role >= 0:
		_relay_rail(t)
		return
	if pieces.has("banner"):
		for key in ["banner", "pedal", "detent"]:
			pieces[key].hide()
	var row := "%06d     •     NOTES  %02d     •     TRIES  %d     •     BEST  %06d"
	_text("score", self, Vector3(0,1080,291), row % [t.score(), t.notes, t.tickets, m.best], 22.)
	var msg:String = "JUMP THE DRUMS    •    CATCH THE NOTES" if m.phase!=m.PLAY else ""
	if m.phase==m.BELL: msg = "CURTAIN   •   "+m.notice
	_text("cue",self,Vector3(0,1480,302),msg,23.,"#ffedce",514.)

func _relay_badge(ob: Node3D, id: String, item: Dictionary) -> void:
	var mark := id + "badge"
	if m.club_role < 0 or item.hit or item.passed or item.x < m.Track.RUNNER + 53.:
		if pieces.has(mark):
			pieces[mark].hide()
		return
	var number: int = item.role if item.role < 3 else item.role - 1
	var face: String = ["lamp", "mint", "rose", "silver"][number - 1]
	var badge := _tile(mark, ob, Vector3(0, 117, 22), Vector3(36, 36, 6), face)
	badge.show()
	_text(mark + "number", badge, Vector3(0, 0, 9), str(number), 8., "#20112b")
	pieces[mark + "number"].outline_size = 0


func _relay_rail(t) -> void:
	var tint := "#ffe8c0"
	if m.club_turn == 1:
		tint = "#ffcf6c"
	elif m.club_turn == 2:
		tint = "#70ffdf"
	elif m.club_turn == 4:
		tint = "#ff7683"
	elif m.club_turn == 5:
		tint = "#a7e2ff"
	var at := Vector3(0, 1480, 295)
	_tile("banner", self, at, Vector3(478, 42, 8), "ink").show()
	_text("cue", self, Vector3(0, 1480, 302), m.notice, 30. if m.club_go else 26., tint, 455.)
	var score := "JUMPS  %02d / 12     •     NOTES  %02d     •     TRIES  %d"
	_text("score", self, Vector3(0, 1080, 291), score % [t.cleared, t.notes, t.tickets], 24., "#ffe7bb", 558.)
	# Speed-compensated takeoff mark. The centre detent tracks a leap to
	# the top of the arc even as the clockwork winds faster.
	var lead: float = (m.CUE_OPEN + m.CUE_CLOSE) * .5
	var x: float = m.Track.RUNNER - 360. + t.speed * lead
	var span: float = t.speed * (m.CUE_OPEN - m.CUE_CLOSE)
	var metal: String = ["gold", "lamp", "mint", "ink", "rose", "silver"][m.club_turn]
	var glow: String = metal if m.club_go else ["gold", "gold", "jade", "ink", "red", "blue"][m.club_turn]
	_tile("pedal", self, Vector3(x, 1179, 291), Vector3(span, 10, 7), glow).visible = m.club_turn > 0
	var pin := _tile("detent", self, Vector3(x, 1179, 298), Vector3(13, 13, 4), metal)
	pin.rotation.z = PI / 4.
	pin.visible = m.club_turn > 0

func _street(dt:float) -> void:
	var idle:bool = m.phase==m.CARD
	if kind=="tram":
		var u := pingpong(age*2. if idle else m.left,8.)
		_part("car","Tram",self,Vector3((u-4)*74,1227,249))
		_tile("wire",self,Vector3(0,1354,249),Vector3(712,3,3),"gold")
		_tile("stop",self,Vector3((m.grid-5)*74,1126,273),Vector3(69,9,9),"mint")
		_text("target",self,Vector3(0,1420,255),"STOP  %d"%m.grid,60.)
	else:
		for i in 16:
			var door := _part("door%d"%i,"Blind",self,_face(249+i%4*74,107+i/4*74,289))
			var target := 1.54 if m.grid & (1<<i) else 0.
			door.rotation.x = move_toward(door.rotation.x,-target,dt*10.)
		_tile("select",self,_face(249+m.dial%4*74,160+m.dial/4*74,301),Vector3(54,9,6),"rose")
	var tip := "STOP ON THE LIGHT" if kind=="tram" else "TURN ALL LIGHTS OFF"
	_text("rule",self,Vector3(0,1490,285),tip,30.)
	var info:String = "%d / %d    •    %d MOVES    •    BEST  %d"%[m.stage+1,m.entry.rounds.size(),m.moves,m.best]
	_text("round",self,Vector3(0,1080,287),m.notice if m.phase==m.BELL else info,25.)

func _cut(i:int, game, s:Dictionary) -> void:
	var id := "cut%d"%i
	var fresh := not pieces.has(id)
	var z := 297. if s.locked else 300.+i*2.7
	var a:Vector2 = s.pts[0]+s.off
	var piece := _part(id,"Shard",field,_face(a.x,a.y,z))
	if fresh:
		var u:Vector2 = s.pts[1]-s.pts[0]
		var v:Vector2 = s.pts[2]-s.pts[0]
		piece.basis = Basis(Vector3(u.x,-u.y,0)*.01,Vector3(-v.x,v.y,0)*.01,Vector3.BACK)
		if game.art_tex:
			var print_layer := ShaderMaterial.new()
			print_layer.shader = preload("res://showcase/mutoscope_print.gdshader")
			print_layer.set_shader_parameter("illustration",game.art_tex)
			print_layer.set_shader_parameter("origin_uv",game._uv(s.pts[0]))
			print_layer.set_shader_parameter("along",u/m.FRAME.size)
			print_layer.set_shader_parameter("across",v/m.FRAME.size)
			piece.get_child(0).material_overlay = print_layer
	for j in 3:
		var p:Vector2 = s.pts[j]+s.off
		var q:Vector2 = s.pts[(j+1)%3]+s.off
		_link("seam%d"%(3*i+j),field,_face(p.x,p.y,z+1),_face(q.x,q.y,z+1),1.3 if s.locked else 2.7,"mint" if s.locked else "gold")

func _penny(dt:float) -> void:
	field.transform = m.plate.transform
	if last_game!=m.game:
		for node in field.get_children():
			pieces.erase(str(node.name))
			node.free()
		last_game = m.game
		if m.game and m.choice==0:
			for i in m.game.walls.size():
				var r:Rect2 = m.game.walls[i]
				_tile("wall%d"%i,field,_face(r.get_center().x,r.get_center().y,302),Vector3(r.size.x,r.size.y,14),"gold")
		if m.game and m.choice==3:
			for i in 8:
				_tile("floor%d"%i,field,_face(149,119+51*i,300),Vector3(211,4,11),"gold")
		if m.game and m.choice==4:
			for i in m.bins.size():
				var x:int = 88+i%5*136
				var y:int = 165+i/5*54
				_tile("slot%d"%i,field,_face(x,y,300),Vector3(134,4,11),"gold")
				_tile("post%d"%i,field,_face(x-67,y+27,300),Vector3(4,53,11),"oak")
	field.visible = (m.phase==m.PLAY
		or (m.choice==4 and m.club_face and m.club_face.sorting())
		or (m.choice==3 and m.club_face and m.club_face.running()))
	if not field.visible: return
	var game = m.game
	match m.choice:
		0:
			var b:Dictionary = game.ball
			_part("bead","Marble",field,_face(b.x,b.y,296+b.r)).scale = Vector3.ONE*b.r/14.4
		1:
			for i in game.shards.size():
				_cut(i,game,game.shards[i])
		2:
			for i in 16:
				var id := "card%d"%i
				var old:float = pieces[id].rotation.y if pieces.has(id) else 0.
				var lid := _tile("card%d"%i,field,_face(117+i%4*162,114+i/4*108,303),Vector3(149,93,9),"jade" if i==game.cursor else "plum")
				var open:bool = game.revealed[i] or game.facing[i]
				lid.rotation.y = move_toward(old,PI*.5 if open else 0.,dt*12.)
				lid.position.z += .075*sin(lid.rotation.y)
				lid.visible = lid.rotation.y<1.56
				_part("boss%d"%i,"Shield",field,_face(117+i%4*162,114+i/4*108,310)).visible = lid.rotation.y<.05
		3:
			for j in 10:
				var active:bool = j<game.waiting.size()
				var y:int = 87+(7-int(game.waiting[j]["from"]))*51 if active else 0
				_part("rider%d"%j,"Passenger",field,_face(133+j*19,y+9,307)).visible = active
			_part("selector","Pin",field,_face(33,96+(7-m.dial)*51,303))
		4:
			var letter := _part("letter","Envelope",field,_face(88+m.dial%5*136,190+m.dial/5*54,322))
			letter.visible = m.stroke>.025
			letter.scale = Vector3.ONE*(.15+1.25*m.stroke/.44)
			letter.rotation.z = m.stroke*1.4
			_part("selector","Pin",field,_face(33+m.dial%5*136,178+m.dial/5*54,310))

func signals(c, screens:Dictionary, cabinets:Array, attract) -> void:
	counter = c
	boxes = cabinets
	pilot = attract
	panel = screens[c.HUSH]
	c.signal_boxes = boxes
	c.hush_panel = panel
	# The source preview can lack the separately packaged Hushbreakers.
	# Its missing screen must not prevent the other cabinets from starting.
	var screen := panel.material_override as ShaderMaterial
	c.idle_picture = screen.get_shader_parameter("picture") if screen else null
	screens[c.WYRM].hide()
	var display := MultiMeshInstance3D.new()
	boxes[0].add_child(display)
	dots = MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_3D
	dots.use_colors = true
	dots.mesh = library.Tile[0][0]
	dots.instance_count = 384
	display.multimesh = dots
	display.position.y = 1.295
	var enamel := finishes.ivory.duplicate() as StandardMaterial3D
	enamel.vertex_color_use_as_albedo = true
	enamel.albedo_color = Color.WHITE
	enamel.emission_enabled = false
	enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	display.material_override = enamel

func _signal_room(dt:float) -> void:
	if not counter: return
	clock += dt
	if clock<.067: return
	# Let go over roughly five mechanical ticks, independent of display rate.
	counter.organ_strike = maxf(0.,counter.organ_strike-clock*3.15)
	clock = 0.
	var passing: bool = counter.show_from_aisle()
	var active:bool = counter.mode==0 or passing
	var image:Image = counter.dots if active else pilot.pixels
	var data := image.get_data()
	if data!=last_tiles:
		for i in 384:
			var x := i%32
			var y := i/32
			var color := image.get_pixel(x,y)
			var z := .298 if color.v<.55 else .307
			dots.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(2.08,2.08,1.6)),Vector3((x-15.5)*.0225,(5.5-y)*.0225,z)))
			dots.set_instance_color(i,color.srgb_to_linear())
		last_tiles = data
	for i in 13:
		var y := 1018.+sin(age*4.+i)*12.
		if counter.organ_key==i: y -= 18.*counter.organ_strike
		_part("pipe%d"%i,"Valve",boxes[3],Vector3((i-6)*48,y,273))
	for side in [-1,1]:
		_part("rotor%d"%side,"Rotor",boxes[0],Vector3(side*306,1078,275)).rotation.z = side*age
	_part("hub","Cam",boxes[3],Vector3(0,387,310)).rotation.z = -age
	for i in counter.tracks.size():
		var y:float = 965.-i*58.
		var depth := 302. if i==counter.pick else 286.
		_tile("slip%d"%i,boxes[1],Vector3(0,y,depth),Vector3(573,54,32),"jade" if i==counter.pick else "ink")
		_text("side%d"%i,boxes[1],Vector3(0,y,depth+19),str(counter.catalog[counter.tracks[i]].title),31.,"#fff7d6",480.)
		_part("on%d"%i,"Pin",boxes[1],Vector3(262,y,depth+19)).visible = counter.current==i
	var record := _part("record","Rotor",boxes[1],Vector3(0,1404,325))
	record.scale = Vector3.ONE*2.5
	if counter.current>=0: record.rotation.z = -age*3.49
	for i in 8:
		var a := i*PI/4.+.25*sin(age)
		_tile("iris%d"%i,boxes[2],Vector3(91*cos(a),1420+91*sin(a),382),Vector3(38,8,6),"gold").rotation.z = a+.7
