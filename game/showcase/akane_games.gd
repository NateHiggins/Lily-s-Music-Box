extends Node3D
## Keep the Change. The two qualifying results last for one visit to Harukiya.
const Device := preload("res://showcase/input_device.gd")
const Title := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const Body := preload("res://assets/fonts/eb_garamond/EBGaramond[wght].ttf")
const COUNT := 7
const CENTER := Vector2(640, 370)
const MINT := Color("77f2d4")
const GOLD := Color("ffc66b")
const CREAM := Color("fff0c8")
const INK := Color("170e22")
const ROSE := Color("ff8085")
enum Phase { PLAYER, THINK, SETTLE, OVER }
var talking := false
var selected := 0
var wins := {}
var player: PlayerController
var panel := CanvasLayer.new()
var hud := Control.new()
var sound := AudioStreamPlayer.new()
var phase := Phase.PLAYER
var board := {}
var total := Vector2.ZERO
var lean := Vector2.ZERO
var clock := 0.
var age := 0.
var choice := -1
var last := -1
var last_load := 0.
var carried := false
var pad := false
var pointer := Vector2.ZERO
var player_turn := true
var player_first := true
var winner := false
var spill := false
var held := false
var view_home: Transform3D
var fov_home: float
var key_light := OmniLight3D.new()
var previous_mouse := Input.MOUSE_MODE_CAPTURED


func setup(_world: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	player = viewer
	add_child(panel)
	panel.layer = 181
	panel.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw)
	add_child(sound)
	add_child(key_light)
	key_light.light_color = Color("ffe5cb")
	key_light.omni_range = 1.25
	key_light.light_energy = 1.7
	key_light.light_specular = .15
	key_light.hide()
	panel.hide()
	set_process(false)


func record_win(game: String) -> void:
	if game in ["pool", "darts"]: wins[game] = true


func unlocked() -> bool:
	return wins.has("pool") and wins.has("darts")


func invitation() -> String:
	if unlocked():
		return "Akane   “One last game. First splash loses.”   ·   Keep the Change"
	return "Akane   “Fine. You earned that one.”   ·   Beat her at %s next" % ("darts" if wins.has("pool") else "pool")


func aim_target() -> String:
	if held or not _available(): return ""
	var guest = get_parent().get_parent().guest
	if is_instance_valid(guest) and guest.in_sight: return "Talk to Akane   ·   Pool and darts"
	return ""


func is_open() -> bool:
	return held


func interact() -> void:
	if held or not _available(): return
	held = true
	var guest = get_parent().get_parent().guest
	var eye := player.camera
	view_home = eye.transform
	fov_home = eye.fov
	var face: Vector3 = guest.global_position + Vector3.UP*1.48
	var toward := face.direction_to(eye.global_position)
	var distance := face.distance_to(eye.global_position)
	eye.fov = clampf(rad_to_deg(2.*atan2(.59,distance)),32.,74.)
	eye.look_at(face-Vector3.UP*maxf(.285,distance*.147),Vector3.UP)
	key_light.global_position = face+toward*.55+Vector3.UP*.22
	key_light.show()
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	panel.show()
	set_process(true)
	pad = Device.is_pad()
	talking = true
	selected = 2 if unlocked() else int(get_parent().world.programme.challenge=="darts")
	hud.queue_redraw()


func put_down() -> void:
	if not held: return
	held = false
	carried = false
	panel.hide()
	set_process(false)
	key_light.hide()
	player.camera.transform = view_home
	player.camera.fov = fov_home
	Input.mouse_mode = previous_mouse
	player.set_physics_process(true)


func _start() -> void:
	last_load = 0.
	board.clear()
	total = Vector2.ZERO
	lean = Vector2.ZERO
	clock = 0.
	last = -1
	spill = false
	_turn(player_first)


func _turn(human: bool) -> void:
	age = 0.
	player_turn = human
	phase = Phase.PLAYER if human else Phase.THINK
	carried = false
	choice = -1
	if not human:
		# She likes a counterweight. She sees the current ripple, not the
		# future one, and commits to her spot before she releases.
		var best := INF
		for i in COUNT:
			if board.has(i): continue
			var cost := _load(i) + randf_range(-.17, .17)
			if cost < best:
				best = cost
				choice = i


func _dir(i: int) -> Vector2:
	return Vector2.UP.rotated(TAU * i / COUNT)


func _spot(i: int) -> Vector2:
	return CENTER + lean * 19. + _dir(i) * 110.


func _tide() -> Vector2:
	return Vector2.from_angle(clock * 1.78) * .34


func _load(i: int) -> float:
	# Less freeboard with every penny. The same expression drives both
	# the live preview and the actual result, with no hidden dice roll.
	return (total + _dir(i) + _tide()).length() / (1.66 - board.size() * .135)


func _drop() -> void:
	if choice < 0 or board.has(choice) or phase not in [Phase.PLAYER, Phase.THINK]: return
	last = choice
	last_load = _load(last)
	board[last] = player_turn
	total += _dir(last)
	spill = last_load >= 1.
	winner = not player_turn if spill else player_turn
	phase = Phase.SETTLE
	carried = false
	age = 0.
	_chime()


func _chime() -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(15436)
	for i in 7718:
		var t := i / 22050.
		var freq := 1230. if player_turn else 914.
		var sample := (sin(TAU * freq * t) + .34 * sin(TAU * freq * 2.63 * t)) * exp(-17.*t)
		if spill: sample = sin(TAU * (378. - 556.*t) * t) * exp(-9.*t)
		bytes.encode_s16(2*i, roundi(10500. * sample))
	wave.data = bytes
	sound.stream = wave
	sound.play()


func _scale() -> float:
	return minf(hud.size.x / 1280., hud.size.y / 720.)


func _hover() -> void:
	choice = -1
	for i in COUNT:
		if not board.has(i) and pointer.distance_to(_spot(i)) < 46.:
			choice = i
			break


func _process(delta: float) -> void:
	if talking:
		hud.queue_redraw()
		return
	age += delta
	clock += delta
	lean = lean.lerp(total + _tide(), 1. - exp(-delta*7.))
	if phase == Phase.PLAYER:
		if pad:
			var stick := Input.get_vector("look_left","look_right","look_up","look_down")
			if stick.length() > .45:
				var requested := posmod(roundi(Vector2.UP.angle_to(stick)*COUNT/TAU), COUNT)
				choice = requested
				if board.has(requested):
					var best := -2.
					for i in COUNT:
						if board.has(i):continue
						var alignment := stick.dot(Vector2.UP.rotated(i*TAU/COUNT))
						if alignment > best:
							best=alignment
							choice=i
		else:
			_hover()
	elif phase == Phase.THINK and age >= 1.36:
		_drop()
	elif phase == Phase.SETTLE and age >= .85:
		if spill or board.size() == COUNT:
			phase = Phase.OVER
		else:
			_turn(not player_turn)
	hud.queue_redraw()


func handle_overlay_input(event: InputEvent) -> bool:
	if not held: return false
	if Device.is_escape(event) or Device.is_pad_back(event) or Device.is_pause(event) or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_E):
		put_down()
		if Device.is_pause(event): get_parent().pause_requested.emit()
		return true
	if event is InputEventMouse:
		pad = false
		pointer = (event.position - hud.size*.5) / maxf(_scale(),.01) + Vector2(640,360)
		if phase == Phase.PLAYER: _hover()
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		pad = Device.is_pad()
	if talking:
		_menu_input(event)
		return true
	var press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A)
	if press and phase == Phase.OVER and event.is_pressed():
		player_first = not player_first
		_start()
	elif press and phase == Phase.PLAYER:
		if event.is_pressed(): carried = true
		elif carried:
			carried = false
			_drop()
	return true


func _text(at: Vector2, words: String, size: int, color: Color, typeface: Font = Title) -> void:
	var w := typeface.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	hud.draw_string(typeface, at - Vector2(w*.5,0), words, HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func _circle(at: Vector2, r: float, color: Color) -> void:
	hud.draw_circle(at,r,color,true,-1.,true)


func _ring(at: Vector2, r: float, color: Color, line := 2.) -> void:
	hud.draw_arc(at,r,0.,TAU,96,color,line,true)


# The opaque tabletop is above the 3D gloves. Draw the far finger behind
# the rim, then the thumb over it in the same design coordinates as the coin.
func _penny_grip(at: Vector2, opening: float) -> void:
	var wrist := at + Vector2(81.,92.) + Vector2(11.,20.)*opening
	var palm := wrist - Vector2(24.,34.)
	var paper := Color("fff6df")
	var shade := Color("c6b9bb")
	var elbow := Vector2(wrist.x+107.,maxf(745.,wrist.y+145.))
	var hose := Curve2D.new()
	hose.add_point(wrist,Vector2.ZERO,Vector2(92.,74.))
	hose.add_point(elbow,Vector2(36.,-102.))
	hud.draw_polyline(hose.get_baked_points(),Color("544051"),36.,true)
	hud.draw_polyline(hose.get_baked_points(),Color("0d0915"),31.,true)
	var cuff := wrist + Vector2(5.,5.)
	_glove_stroke(cuff+Vector2(-16,12),cuff+Vector2(16,-12),13.,shade)
	var finger := at + Vector2(32.,-3.) + Vector2(33.,9.)*opening
	_glove_stroke(palm+Vector2(11,-7),finger,13.,paper)
	if carried: _coin(at,true)
	_circle(palm,35.,INK)
	_circle(palm,32.,paper)
	for k in 2:
		var knuckle := palm + Vector2(22.+k*8.,-22.+k*17.)
		_glove_stroke(knuckle,knuckle+Vector2(-13.,-13.),10.,shade)
	# The thumb pad obscures only the near edge of the coin.
	var thumb := at + Vector2(-4.,34.) + Vector2(-7.,29.)*opening
	_glove_stroke(palm+Vector2(-11.,7.),thumb,14.,paper)
	for i in 3:
		var dart := palm + Vector2(-6.+i*7.,4.-i*4.)
		hud.draw_line(dart,dart+Vector2(-7.,-12.),INK,2.6,true)


func _glove_stroke(a: Vector2, b: Vector2, radius: float, tint: Color) -> void:
	for edge in [true,false]:
		var r := radius + (2.6 if edge else 0.)
		var paint := INK if edge else tint
		hud.draw_line(a,b,paint,2.*r,true)
		_circle(a,r,paint)
		_circle(b,r,paint)


func _coin(at: Vector2, human: bool) -> void:
	var face := GOLD if human else MINT
	var rim := Color("955020") if human else Color("176264")
	_circle(at+Vector2(2,7),32.,Color(0,0,0,.38))
	_circle(at+Vector2(0,4),32.,INK)
	_circle(at+Vector2(0,3),30.,rim)
	_circle(at,30.,face)
	_ring(at,25.,rim,1.8)
	for k in 20:
		var normal := Vector2.UP.rotated(k*TAU/20.)
		hud.draw_line(at+normal*26.,at+normal*29.,rim,1.,true)
	_text(at+Vector2(0,10),"1" if human else "A",30,rim)
	hud.draw_arc(at,22.,3.4,5.2,18,CREAM,2.4,true)


func _available() -> bool:
	var bar = get_parent().get_parent()
	return bar.act in [bar.Act.BEFORE_SHOW,bar.Act.HOUSE,bar.Act.EXPLORE]


func _choose(i: int) -> void:
	if not _available(): return
	if i==2:
		if not unlocked(): return
		key_light.hide()
		talking = false
		player_first = true
		last_load = 0.
		_start()
		return
	var post := get_parent()
	if i==0 and post.pool.rolling: return
	put_down()
	if i==0: post.pool.play_akane()
	else: post.darts.play_akane()


func _menu_input(event: InputEvent) -> void:
	var count := 3 if unlocked() else 2
	# Keep the last valid row lit for controller and keyboard handoff.
	if event is InputEventMouse:
		for i in count:
			if not _row(i).has_point(pointer): continue
			selected = i
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_choose(i)
			break
		return
	if not event.is_pressed() or event.is_echo(): return
	if event is InputEventKey:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3: _choose(event.physical_keycode - KEY_1)
			KEY_UP, KEY_W: selected = posmod(selected-1,count)
			KEY_DOWN, KEY_S: selected = posmod(selected+1,count)
			KEY_ENTER, KEY_SPACE:
				if selected >= 0: _choose(selected)
	elif event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: selected = posmod(selected-1,count)
			JOY_BUTTON_DPAD_DOWN: selected = posmod(selected+1,count)
			JOY_BUTTON_A:
				if selected >= 0: _choose(selected)


func _row(i: int) -> Rect2:
	return Rect2(285,430+i*65,710,55)


func _draw_menu() -> void:
	hud.draw_rect(Rect2(246,313,788,368),Color("160e20f9"))
	hud.draw_rect(Rect2(253,320,774,354),GOLD,false,2.)
	_text(Vector2(640,360),"AKANE",28,ROSE)
	var line := "Practising on your own’s no fun. Rack them for two?"
	if wins.has("pool"): line = "Good with a cue. How’s your aim without it?"
	elif wins.has("darts"): line = "Three cards and you think you know me. Try the table."
	if unlocked(): line = "Pool and darts. Fine. One last game. First splash loses."
	_text(Vector2(640,404),line,26,CREAM,Body)
	var options := [
		"Pool    ·    Sink 3 balls to win", "Darts    ·    Play 3 cards", "Keep the Change"
	]
	if get_parent().pool.rolling: options[0] = "Pool    ·    Wait for the balls to stop"
	if not unlocked(): options[2] = "Beat Akane at pool and darts to play Keep the Change"
	for i in 3:
		var rect := _row(i)
		var muted := i==2 and not unlocked()
		var active := selected==i and not muted
		hud.draw_rect(rect, GOLD if active else Color("372239"))
		var caption: String = options[i]
		if not muted:
			caption = str(i+1)+"     "+caption
			if (i==0 and wins.has("pool")) or (i==1 and wins.has("darts")): caption += "    ·    WON"
		_text(rect.get_center()+Vector2(0,8),caption,21,INK if active else Color("bc9b9f") if muted else CREAM)
	_text(
		Vector2(640, 654),
		(
			"D-pad   Pick    ·    A   Play    ·    B   Leave"
			if pad
			else "Click or press 1–3 to play    ·    Esc   Leave"
		),
		21,
		MINT,
		Body
	)

func _draw() -> void:
	if not talking: hud.draw_rect(Rect2(Vector2.ZERO,hud.size),INK)
	var zoom := _scale()
	hud.draw_set_transform(hud.size*.5 - Vector2(640,360)*zoom,0.,Vector2.ONE*zoom)
	if talking:
		_draw_menu()
		return
	for i in 9:
		_ring(CENTER,308.+i*33.,Color("30182e"),1.)
	_text(Vector2(640,57),"Keep the Change",42,GOLD)
	_text(Vector2(640,89),"Seven pennies. One floating apple. First splash loses.",24,CREAM,Body)
	_circle(CENTER+Vector2(0,11),258.,Color("090818"))
	_circle(CENTER,257.,GOLD)
	_circle(CENTER,250.,Color("803942"))
	_circle(CENTER,245.,Color("ffc87e"))
	_circle(CENTER,240.,Color("0d2735"))
	_circle(CENTER,226.,Color("14464e"))
	_circle(CENTER,207.,Color("215858"))
	for i in 4:
		var a := clock*.84 + i*1.57
		hud.draw_arc(CENTER,210.+sin(clock*2.+i)*8.,a,a+.89,32,Color("50998a"),3.,true)
	var surge := CENTER+_tide()*680.
	_circle(surge,10.,CREAM)
	_ring(surge,14.,MINT)
	var c := CENTER+lean*19.
	_circle(c+Vector2(0,11),175.,Color(0,0,0,.35))
	for layer in 4:
		var skin := PackedVector2Array()
		var radius: float = [175.,171.,159.,144.][layer]
		for j in 112:
			var a := TAU*j/112.
			var ridge := .97+.034*cos(5.*a+.34)+.013*sin(3.*a)
			skin.append(c+Vector2(-3,-6)*maxi(0,layer-1)+Vector2.UP.rotated(a)*radius*ridge)
		hud.draw_colored_polygon(skin,[INK,Color("8e1439"),Color("d82b41"),Color("f04845")][layer])
	for j in 43:
		_circle(c+Vector2.UP.rotated(j*2.4)*(58.+fmod(j*23.1,90.)),1.15,Color("ffb484"))
	hud.draw_arc(c,154.,3.69,4.31,24,Color("ff9b67"),8.,true)
	_circle(c+Vector2(95,-118),8.,CREAM)
	_circle(c,40.,Color("ac1f34"))
	_circle(c,24.,Color("6a1731"))
	hud.draw_line(c,c+Vector2(13,-37),INK,13.,true)
	hud.draw_line(c,c+Vector2(13,-37),Color("8e5833"),7.,true)
	hud.draw_colored_polygon(PackedVector2Array([c+Vector2(8,-22), c+Vector2(27,-53), c+Vector2(65,-51), c+Vector2(42,-19)]),Color("99d45c"))
	hud.draw_line(c+Vector2(8,-22),c+Vector2(58,-48),Color("357256"),4.,true)
	for i in COUNT:
		var at := _spot(i)
		if board.has(i):
			if last==i and spill:
				var t := smoothstep(.08,.59,age)
				at = at.lerp(CENTER+_dir(i)*213.,t)
				if t>.82:
					_ring(at,8.+30.*t,CREAM,2.)
					continue
			_coin(at,board[i])
		else:
			_circle(at,32.,Color("ab2235"))
			_ring(at,32.,Color("ff936d"))
			if i == choice:
				_ring(at,38.,CREAM,3.)
				if phase==Phase.THINK:
					_coin(at.lerp(Vector2(1055,324),1.-smoothstep(.08,1.3,age)),false)
	var preview := (phase==Phase.PLAYER or phase==Phase.THINK) and choice>=0 and not board.has(choice)
	var load_now := _load(choice) if preview else last_load
	var status := "YOUR TURN" if player_turn else "AKANE’S TURN"
	if phase==Phase.SETTLE: status = "SPLASH!" if spill else "STEADY…"
	if phase==Phase.OVER: status = "YOU WIN" if winner else "AKANE WINS"
	_text(Vector2(196,234),status,28,GOLD if (winner if phase==Phase.OVER else player_turn) else MINT)
	_coin(Vector2(196,314),winner if phase==Phase.OVER else player_turn)
	_text(Vector2(196,398),"%d / 7 placed" % board.size(),23,CREAM)
	_text(Vector2(196,451),"Last safe coin wins.",24,CREAM,Body)
	_text(Vector2(1080,234),"BALANCE",27,GOLD)
	_text(Vector2(1080,290),"Watch the bar.",25,CREAM,Body)
	_text(Vector2(1080,321),"Keep it green.",25,CREAM,Body)
	hud.draw_rect(Rect2(955,359,250,14),Color("553140"))
	var tint := ROSE if load_now>=1. else MINT
	hud.draw_rect(Rect2(955,359,250.*clampf(load_now/1.25,0.,1.),14),tint)
	hud.draw_line(Vector2(1155,347),Vector2(1155,385),CREAM,3.)
	_text(Vector2(1080,430),"TIPPING" if load_now>=1. else "SAFE" if preview else "WEIGHT",23,tint)
	var tip := (
		"Drag a penny to a circle. Let go on SAFE."
		if not pad
		else "Hold A. Aim with the right stick. Let go on SAFE."
	)
	if phase == Phase.OVER:
		tip = ("Akane   “Keep the change.”" if winner else "Akane   “Another round?”") + ("     A to replay" if pad else "     Click to replay")
	elif phase == Phase.THINK: tip = "Akane is placing a penny."
	if player_turn and phase==Phase.PLAYER and carried:
		var grab := (_spot(choice) if choice>=0 else Vector2(196,314)) if pad else pointer
		_penny_grip(grab,0.)
	elif player_turn and phase==Phase.SETTLE and age<.23:
		var release := smoothstep(0.,.23,age)
		_penny_grip(_spot(last)+Vector2(61.,386.)*release,release)
	_text(
		Vector2(640, 680),
		(
			tip
			+ (
				"   ·   Start   Pause   ·   B   Leave"
				if pad
				else "   ·   P   Pause   ·   Esc   Leave"
			)
		),
		24,
		CREAM,
		Body
	)
