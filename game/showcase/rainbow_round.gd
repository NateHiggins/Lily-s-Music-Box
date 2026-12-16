extends Node3D
## Harukiya's Rainbow Round, played directly on the native seven-bed board.
const Device := preload("res://showcase/input_device.gd")
const Rules := preload("res://scripts/minigames/trivia_darts.gd")
const Face := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const PAINT := ["ff463e", "ff922d", "ffe845", "50e791", "54c6ff", "8385ff", "e07aff"]
enum Phase { AIM, FLIGHT, WAIT, ANSWER, REVEAL }
# First guest on this month's bill hosts the board. Akane's match is independent.
const STYLE := {"cam_ortiz": Vector2(.62,26), "lena_ortiz": Vector2(.73,34),
	"juno_kells": Vector2(.54,17), "peter_wren": Vector2(.68,24), "evelyn_marsh": Vector2(.77,39)}
var host_style: Vector2
var trivia := Rules.new()
var regular: Rules
var finished := false
var match_won := false
var regular_phase := Phase.AIM
var player: PlayerController
var cabinet := Node3D.new()
var ledge := Node3D.new()
var darts: Array[MeshInstance3D] = []
var score := Label3D.new()
var panel := CanvasLayer.new()
var hud := Control.new()
var question := Label.new()
var help := Label.new()
var tap := AudioStreamPlayer3D.new()
var held := false
var phase := Phase.AIM
var aiming := Vector2(0, 121)
var mark := Vector2.ZERO
var holding := false
var hold_time := 0.
var elapsed := 0.
var clock := 0.
var eye_home: Transform3D
var eye_fov: float
var shaft_direction := Vector3.FORWARD
var back_grip := Vector3.ZERO
var landing: Basis
var reply_mark := Vector2.ZERO
var spread := 1.
var initial: Transform3D
var target := Vector2.ZERO
var pad := false
var equipped := false


func setup(world: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	player = viewer
	set_process(false)
	if not trivia.load_deck(): return
	# Keep the campaign scoring and colour order. The showcase has its own questions.
	trivia.deck = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/rainbow_cards.json")).deck
	var host: String = world.visiting_patrons[0]
	host_style = STYLE[host]
	trivia.start([{"name":"You"}, {"name":host.get_slice("_",0).capitalize(), "npc":true}])
	var room := world.bar_region.destination
	var pendant := world.bar_region.actors.get_node_or_null("F01_BAR_LT_TAB0") as Node3D
	if pendant:
		pendant.global_position -= room.global_basis.x.normalized() * .48
	add_child(cabinet)
	add_child(ledge)
	var center := GameBoot.b2g(room.spec.relocations.darts.at)
	cabinet.global_transform = room.global_transform * Transform3D(Basis.IDENTITY,center - Vector3.BACK*.006)
	ledge.global_transform = room.global_transform * Transform3D(Basis.IDENTITY,GameBoot.b2g(room.spec.architecture.darts_ledge.actor_at))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/rainbow_dart.glb"),"",state) != OK: return
	var model := doc.generate_scene(state)
	var part := model.find_child("RainbowDart",true,false) as MeshInstance3D
	if not part:
		model.free()
		return
	for tint in ["23efc2","ff4972","ffba39"]:
		var dart := MeshInstance3D.new()
		dart.mesh = part.mesh
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://showcase/rainbow_dart.gdshader")
		finish.set_shader_parameter("enamel",Color(tint))
		finish.set_shader_parameter("brass",preload("res://assets/building/textures/T_ai_materials_brass_dull_albedo.png"))
		finish.set_shader_parameter("relief",preload("res://assets/building/textures/T_ai_materials_brass_dull_normal.png"))
		finish.set_shader_parameter("wear",preload("res://assets/building/textures/T_ai_materials_brass_dull_rough.png"))
		dart.material_override = finish
		add_child(dart)
		darts.append(dart)
	model.free()
	# Keep the original actor and its handle. Only retire the box proxies.
	var pot := world.bar_region.actors.get_node_or_null("F01_BAR_DARTS")
	if pot:
		for proxy in pot.find_children("*","MeshInstance3D",true,false):
			proxy.hide()
	# The brass cups sit along the top of the existing ledge.
	for i in 3:
		var cup := MeshInstance3D.new()
		var shell := CylinderMesh.new()
		shell.top_radius = .023
		shell.bottom_radius = .026
		shell.height = .045
		cup.mesh = shell
		cup.material_override = MatLib.get_mat("brass_dull")
		ledge.add_child(cup)
		cup.position = Vector3(0,.0225,.065*(i-1))
	_lamp(ledge,Vector3(.05,.34,0),.7,.65)
	_lamp(cabinet,Vector3(0,.08,.45),1.03,1.04)
	for i in trivia.colours.size():
		var at: Vector2 = trivia.aim_point(trivia.colours[i],198.)*.001
		var label := Label3D.new()
		_letter(label,Vector3(at.x,at.y,.005),.015,Color(PAINT[i]))
		label.text = str(trivia.colours[i]).to_upper()
		label.rotation.z = -TAU*i/7.
		if i in [2,3,4,5]: label.rotation.z += PI
	var title := Label3D.new()
	_letter(title,Vector3(0,.291,.006),.034,Color("ffc969"))
	title.text = "The Rainbow Round"
	_letter(score,Vector3(0,-.289,.006),.031,Color("ffe1a2"))
	_make_hud()
	_sound()
	_rack()
	equipped = true


func _lamp(parent: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = at
	light.omni_range = reach
	light.light_energy = energy
	light.light_specular = .15


func _letter(label: Label3D, at: Vector3, height: float, tint: Color) -> void:
	cabinet.add_child(label)
	label.position = at
	label.font = Face
	label.font_size = 64
	label.pixel_size = height/64.
	label.modulate = tint
	label.outline_size = 15
	label.shaded = false


func _sound() -> void:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(6174)
	for i in 3087:
		var t := i/22050.
		var sound := .68*sin(TAU*218.*t)*exp(-48.*t)+.32*sin(TAU*1660.*t)*exp(-135.*t)
		bytes.encode_s16(i*2,roundi(sound*28500.))
	sample.data = bytes
	tap.stream = sample
	tap.unit_size = 2.4
	cabinet.add_child(tap)


func _rack() -> void:
	for i in 3:
		darts[i].visible = true
		darts[i].global_transform = ledge.global_transform * Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.017,.065*(i-1)))
	_score()


func _score() -> void:
	score.text = "YOU  %02d     •     %s  %02d" % [trivia.players[0].score,str(trivia.players[1].name).to_upper(),trivia.players[1].score]


func aim_target() -> String:
	if held or not equipped: return ""
	var eye := player.camera.global_position
	var ray := -player.camera.global_basis.z
	for at in [cabinet.global_position,ledge.global_position+Vector3.UP*.09]:
		var gap: Vector3 = at-eye
		var along := gap.dot(ray)
		if along < .12 or along > 3.15 or (gap-ray*along).length() > (.34 if at==cabinet.global_position else .215): continue
		var query := PhysicsRayQueryParameters3D.create(eye,at,1,[player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or eye.distance_to(hit.position) > gap.length()-.19:
			return "Play darts with " + str(trivia.players[1].name)
	return ""


func play_akane() -> void:
	regular = trivia
	regular_phase = phase
	trivia = Rules.new()
	trivia.load_deck()
	trivia.deck = regular.deck
	trivia.start([{"name":"You"},{"name":"Akane","npc":true}])
	phase = Phase.AIM
	_open()


func interact() -> void:
	if aim_target().is_empty(): return
	_open()


func _open() -> void:
	eye_home = player.camera.transform
	eye_fov = player.camera.fov
	held = true
	player.camera.global_transform = cabinet.global_transform * Transform3D(Basis.IDENTITY,Vector3(0,0,2.37))
	player.camera.fov = 21.
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	panel.show()
	if phase == Phase.REVEAL:
		_next()
	else:
		_begin()
	set_process(true)
	_process(0.)


func _begin() -> void:
	phase = Phase.AIM
	holding = false
	hold_time = 0.
	elapsed = 0.
	aiming = Vector2(0,121)
	_rack()
	refresh_input_hint(Device.is_pad())


func _next() -> void:
	trivia.deal()
	_begin()


func is_open() -> bool:
	return held


func put_down() -> void:
	if not held: return
	# Settle a released turn exactly once, even if the exhibit is interrupted.
	if regular == null and phase == Phase.FLIGHT: _land(0)
	if regular == null and phase == Phase.WAIT: _reply()
	if regular == null and phase == Phase.ANSWER: _land(1)
	if regular != null:
		trivia = regular
		regular = null
		phase = regular_phase
		finished = false
	holding = false
	held = false
	set_process(false)
	_rack()
	player.camera.transform = eye_home
	player.camera.fov = eye_fov
	player.set_physics_process(true)
	panel.hide()


func handle_overlay_input(event: InputEvent) -> bool:
	if not held: return false
	if Device.is_pad_back(event) or Device.is_escape(event) or Device.is_pause(event) or (event is InputEventKey and event.pressed and event.physical_keycode==KEY_E):
		put_down()
		if Device.is_pause(event): get_parent().pause_requested.emit()
		return true
	if finished: return true
	if phase == Phase.AIM and event is InputEventMouseMotion:
		aiming = (aiming + event.screen_relative * preload("res://showcase/preferences.gd").gain() * Vector2(.52,-.52)).limit_length(213.)
	var trigger: bool = (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A)
	if trigger:
		if event.is_pressed():
			if phase == Phase.REVEAL:
				_next()
			elif phase == Phase.AIM:
				holding = true
				hold_time = 0.
		elif holding and phase == Phase.AIM:
			holding = false
			_launch(0,mark)
	return true

func _process(delta: float) -> void:
	if not held: return
	elapsed += delta
	clock += delta
	if phase == Phase.AIM:
		var stick := Input.get_vector("look_left","look_right","look_up","look_down")
		aiming = (aiming + stick*Vector2(244.,-244.)*delta).limit_length(213.)
		if holding: hold_time += delta
		var sway := Vector2(sin(clock*3.)+.31*sin(clock*11.),cos(clock*2.5)+.28*sin(clock*13.))
		mark = (aiming + sway * lerpf(24.,4.,_steady())).limit_length(216.)
		_pose_hand()
		darts[0].global_transform = Transform3D(Basis.looking_at(shaft_direction),back_grip + shaft_direction*.049)
	elif phase == Phase.WAIT:
		if elapsed >= .61: _reply()
	elif phase in [Phase.FLIGHT,Phase.ANSWER]:
		var who := 0 if phase==Phase.FLIGHT else 1
		var t := minf(elapsed/.36,1.)
		var arc := .081*4.*t*(1.-t)
		var finish := _world(target)
		var vector := finish-initial.origin
		var tangent := vector+Vector3.UP*.324*(1.-2.*t)
		var orientation := initial.basis.slerp(Basis.looking_at(tangent.normalized()),smoothstep(0.,.28,t))
		darts[who].global_transform = Transform3D(orientation,initial.origin.lerp(finish,t)+Vector3.UP*arc)
		if t>=1.: _land(who)
	if phase!=Phase.AIM: _pose_hand()
	# Pivot about the scoring contact. Opposite tails leave both flights
	# readable when the two answers land on the same colour.
	if phase in [Phase.WAIT,Phase.REVEAL]:
		var who := 0 if phase==Phase.WAIT else 1
		var sign_x := -spread if who==0 else spread
		var settle := 1. - exp(-elapsed*16.)*cos(elapsed*39.)
		var tilt := Basis(Vector3.UP,sign_x*.23)*Basis(Vector3.RIGHT,-.13)
		darts[who].global_basis = landing.slerp(cabinet.global_basis * tilt,settle)
	hud.queue_redraw()


func _steady() -> float:
	if not holding: return 0.
	return clampf(minf(hold_time/1.05,1.-maxf(0.,hold_time-2.1)*.55),0.,1.)


func _pose_hand() -> void:
	var wind := smoothstep(0.,.45,hold_time)
	if phase != Phase.AIM:
		wind *= 1.-smoothstep(0.,.12,elapsed) if phase==Phase.FLIGHT else 0.
	var follow := sin(PI*minf(1.,elapsed/.34)) if phase==Phase.FLIGHT else 0.
	var drop := 0. if phase==Phase.AIM else (smoothstep(.12,.35,elapsed) if phase==Phase.FLIGHT else 1.)
	var offset := Vector3(.155+.015*wind-.037*follow,-.041+.035*wind+.031*follow-.035*drop,-1.05+.12*wind-.18*follow)
	offset += Vector3(mark.x,mark.y,0.)*.00012
	back_grip = player.camera.to_global(offset)
	shaft_direction = (player.camera.global_basis * Vector3(-.79,.025,-.61)).normalized()


func _world(mm: Vector2) -> Vector3:
	return cabinet.to_global(Vector3(mm.x*.001,mm.y*.001,.0005))


func _launch(who: int, point: Vector2) -> void:
	target = point
	phase = Phase.FLIGHT if who==0 else Phase.ANSWER
	elapsed = 0.
	initial = darts[who].global_transform
	refresh_input_hint(pad)


func _reply() -> void:
	darts[1].global_transform = player.camera.global_transform * Transform3D(Basis.IDENTITY,Vector3(-.28,-.025,-1.))
	_launch(1,reply_mark)


func _land(who: int) -> void:
	landing = darts[who].global_basis
	if who==0:
		var style := host_style if regular == null else Vector2(.62,26)
		var pick: Vector2 = trivia.aim_point(trivia.npc_pick(style.x),132.)
		reply_mark = (pick + Vector2(randfn(0.,style.y),randfn(0.,style.y))).limit_length(216.)
		spread = -1. if reply_mark.x < target.x else 1.
	var hit: Dictionary = trivia.throw_for(who,target.x,target.y)
	tap.position = cabinet.to_local(_world(target))
	tap.pitch_scale = 1.15 if hit.right else .86
	tap.play()
	phase = Phase.WAIT if who==0 else Phase.REVEAL
	if regular != null and who==1 and trivia.round_no>=3:
		var margin := int(trivia.players[0].score)-int(trivia.players[1].score)
		finished = margin != 0
		match_won = margin > 0
		if match_won: get_parent().games.record_win("darts")
	elapsed = 0.
	_score()
	refresh_input_hint(pad)


func _make_hud() -> void:
	add_child(panel)
	panel.layer = 180
	panel.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_mark)
	for line in [question,help]:
		hud.add_child(line)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_color_override("font_color",Color("fff2d4"))
		line.add_theme_constant_override("outline_size",6)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.anchor_left = .04
		line.anchor_right = .96
		line.offset_left = 0.
		line.offset_right = 0.
	question.anchor_bottom = .13
	help.anchor_top = .875
	question.offset_bottom = 0.
	help.offset_top = 0.
	hud.resized.connect(_size_text)
	_size_text()
	panel.hide()


func _size_text() -> void:
	question.add_theme_font_size_override("font_size",clampi(roundi(hud.size.y*.032),15,34))
	help.add_theme_font_size_override("font_size",clampi(roundi(hud.size.y*.024),13,26))


func refresh_input_hint(use_pad: bool) -> void:
	pad = use_pad
	question.text = str(trivia.card.q)
	var leave := "Start   Pause · B   Leave" if pad else "P   Pause · Esc   Leave"
	match phase:
		Phase.AIM:
			var controls := "Right stick   Aim   ·   Hold A" if pad else "Mouse   Aim   ·   Hold left click"
			help.text = (
				("Hit the answer colour or bull for 2   ·   Outer ×2   ·   Inner ×3"
				+ "   ·   Bonus +%d\n%s   ·   Let go on green   ·   %s")
				% [trivia.bonus_for(str(trivia.card.get("kind", "plain"))), controls, leave]
			)
		Phase.REVEAL:
			var result: Dictionary = trivia.thrown[0]
			var other: Dictionary = trivia.thrown[1]
			question.text = "%s   ·   %s" % [str(result.wanted).to_upper(),result.why]
			help.text = (
				"You  %s  +%d      ·      %s  %s  +%d\n%s   ·   %s"
				% [
					_call(result),
					result.points,
					trivia.players[1].name,
					_call(other),
					other.points,
					"A   Next card" if pad else "Click   Next card",
					leave
				]
			)
		_:
			help.text = "Your throw" if phase==Phase.FLIGHT else str(trivia.players[1].name)+"’s throw"
	if regular != null:
		if phase == Phase.AIM:
			help.text = (
				("%d / 3   ·   " % trivia.round_no if trivia.round_no <= 3 else "Tie break   ·   ")
				+ help.text
			)
		if finished:
			var again := "X" if pad else "R"
			var line: String = get_parent().games.invitation() if match_won else "Akane   “Again sometime. I’ll still be better.”"
			help.text = (
				("You win" if match_won else "Akane wins")
				+ "   ·   "
				+ line
				+ (
					"\nYou +%d   ·   Akane +%d   ·   "
					% [trivia.thrown[0].points, trivia.thrown[1].points]
				)
				+ again
				+ "   Games   ·   "
				+ leave
			)


func _call(hit: Dictionary) -> String:
	if hit.ring=="off": return "Miss"
	if hit.ring=="bull": return "Bull"
	return (str(hit.ring).capitalize()+" " if hit.ring!="single" else "")+str(hit.colour).capitalize()


# The little sight in the left margin matches both the colour and size
# change of the moving one, even against a bright part of the board.
func _draw_ready(size: Vector2) -> void:
	var eye := Vector2(size.x * .022, size.y * .9375)
	var r := minf(size.x * .015, size.y * .035) * lerpf(1., .55, _steady())
	var mint := Color("fff1a9").lerp(Color("37ffca"), _steady())
	hud.draw_arc(eye, r, 0., TAU, 36, mint, 2., true)
	hud.draw_circle(eye, 2.3, Color.WHITE, true, -1., true)
	for axis in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		hud.draw_line(eye + axis * r * .66, eye + axis * r * 1.21, mint, 1.5, true)


func _draw_mark() -> void:
	var size := hud.size
	var dark := Color(.026,.012,.044,.93)
	var brass := Color("d69741")
	hud.draw_rect(Rect2(0,0,size.x,size.y*.125),dark)
	hud.draw_rect(Rect2(0,size.y*.125,size.x,2),brass)
	hud.draw_rect(Rect2(0,size.y*.875,size.x,size.y*.125),dark)
	hud.draw_rect(Rect2(0,size.y*.875,size.x,2),brass)
	# Keep the exact player release point visible through flight and scoring.
	if phase == Phase.ANSWER: return
	if phase != Phase.AIM:
		var hit := player.camera.unproject_position(_world(mark))
		hud.draw_arc(hit,8.,0.,TAU,32,Color("#201524"),5.,true)
		hud.draw_arc(hit,8.,0.,TAU,32,Color("#8fffe6"),2.,true)
		return
	_draw_ready(size)
	var p := player.camera.unproject_position(_world(mark))
	var radius := lerpf(19.,9.,_steady())*hud.size.y/900.
	hud.draw_arc(p,radius,0.,TAU,44,Color("181020"),5.,true)
	hud.draw_arc(p,radius,0.,TAU,44,Color("fff1a9").lerp(Color("37ffca"),_steady()),2.,true)
	hud.draw_circle(p,2.3,Color.WHITE)
