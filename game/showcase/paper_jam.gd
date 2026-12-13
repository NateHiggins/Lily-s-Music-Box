extends "res://showcase/encore_cabinet.gd"
## Paper Jam • Normal Working Conditions. Coordinates are glass pixels.
const DT := 1.0/240.0
const RED := Color("#b73232")
const TEAL := Color("#164746")
const STOCK := Color("#f5e6c4")
const RAILS := [
	Vector2(192,350),Vector2(192,94),Vector2(240,46),Vector2(470,46),
	Vector2(516,92),Vector2(516,470),Vector2(482,470),Vector2(482,109)]
const PINS := [Vector2(272,146),Vector2(402,146),Vector2(337,228)]
const HINGES := [Vector2(250,397),Vector2(424,397)]
const SERVE := Vector2(499,426)
const BOOK := "user://vantry_records.cfg"
var cast: Texture2D
var click: AudioStreamPlayer
var ball := SERVE
var speed := Vector2.ZERO
var held := [false,false]
var lift := [0.,0.]
var balls := 3
var credit := 3
var points := 0
var best := 0
var lights := 0
var bonus := 0.
var timer := 0.
var waiting := true
var pulling := false
var charge := 0.
var mouse_side := -1
var key_id := ""

var record_path := BOOK
var tracks := {}
var waltz := AudioStreamPlayer.new()
var shift := 0
var overtime := 0.
var streak := 0
var combo_left := 0.
var previous := -1
var flash := [0.,0.,0.]
var sling := [0.,0.]
var skill := false
var stranded := 0.
var slow_at := SERVE
var gate_open := false
var rescued := false
var drag_origin := 0.
var manual := false
var launcher := ""
var held_keys := [{},{}]
var best_dirty := false
var silent := false
var spin := 0.
var stamp := ""
var trail := PackedVector2Array()
var board := Control.new()

func _audio(id: String, path: String, level: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	add_child(sound)
	sound.stream = AudioStreamOggVorbis.load_from_file(path)
	sound.volume_db = level
	sound.bus = &"Gameplay"
	sound.max_polyphony = 3
	tracks[id] = sound
	return sound

func install(parent: Node, glass: MeshInstance3D, card: Dictionary) -> void:
	credit = int(card.rounds[0])
	key_id = "paper_jam_%d" % credit
	read_record()
	var sheet := Image.load_from_file("res://showcase/nwc_cast.png")
	if sheet and not sheet.is_empty(): cast = ImageTexture.create_from_image(sheet)
	click = _audio("staple","res://showcase/nwc_click.ogg",8.)
	for id in ["card","paper","key","spring"]:
		_audio(id,"res://showcase/nwc/"+id+".ogg",-12.)
	var bell := AudioStreamPlayer.new()
	add_child(bell)
	bell.stream = preload("res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg")
	bell.bus = &"Gameplay"
	bell.volume_db = -13.
	tracks["bell"] = bell
	add_child(waltz)
	waltz.stream = AudioStreamOggVorbis.load_from_file("res://showcase/nwc/waltz.ogg")
	waltz.bus = &"Diegetic"
	waltz.volume_db = -17.
	waltz.finished.connect(_music)
	mount(parent,glass,0)
	board.show_behind_parent = true
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_stock)
	board.size = size
	add_child(board)
	reset(false)

func read_record() -> void:
	var book := ConfigFile.new()
	if book.load(record_path)==OK:
		best = maxi(0,int(book.get_value("best",key_id,0)))

func _save() -> void:
	if not best_dirty: return
	var book := ConfigFile.new()
	if book.load(record_path) in [OK,ERR_FILE_NOT_FOUND]:
		best = maxi(best,int(book.get_value("best",key_id,0)))
		book.set_value("best",key_id,best)
		if book.save(record_path)==OK:
			best_dirty = false
			return
	notice = "Record unsaved"

func _exit_tree() -> void:
	_save()

func _music() -> void:
	if phase!=PLAY or silent: return
	var counter := view.get_parent()
	if "music" in counter and counter.music.playing: return
	waltz.play()

func _sound(id: String, pitch:=1.) -> void:
	if silent or not tracks.has(id): return
	var sound: AudioStreamPlayer = tracks[id]
	sound.pitch_scale = pitch
	sound.play()

func reset(active: bool) -> void:
	_save()
	super(active)
	waltz.stop()
	for sound in tracks.values(): sound.stop()
	balls = credit
	points = 0
	shift = 0
	lights = 0
	timer = 0.
	bonus = 0.
	stamp = ""
	_clear_grip()
	lift.fill(0.)
	_serve()

func _clear_grip() -> void:
	held.fill(false)
	for keys in held_keys: keys.clear()
	mouse_side = -1
	launcher = ""
	pulling = false
	manual = false
	charge = 0.

func _serve() -> void:
	waiting = true
	pulling = false
	charge = 0.
	launcher = ""
	manual = false
	ball = SERVE
	speed = Vector2.ZERO
	gate_open = false
	stranded = 0.
	overtime = 0.
	previous = -1
	streak = 0
	combo_left = 0.
	skill = false
	slow_at = SERVE
	trail.clear()
	flash.fill(0.)
	sling.fill(0.)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_clear_grip()
		if waiting: ball = SERVE

func hint() -> String:
	if phase==BELL: return Device.pick("Space / click   Reapply     Esc   Leave","A   Reapply     B   Leave")
	return Device.pick("A / D or click sides   Flip     Space or drag down   Launch     Esc   Leave",
		"LB / RB   Flippers     Hold & release A   Launch     B   Leave")

func handle(event: InputEvent, pos: Vector2) -> void:
	if event.is_echo() or phase==CARD: return
	if event is InputEventMouseMotion:
		if pulling and launcher=="mouse" and (manual or pos.y>drag_origin+4.):
			manual = true
			charge = clampf((pos.y-drag_origin)/64.,0.,1.)
		return
	var down := event.is_pressed()
	var side := -1
	var launch := false
	var source := ""
	if event is InputEventKey:
		var k: int = event.physical_keycode if event.physical_keycode else event.keycode
		source = "key"+str(k)
		if k in [KEY_LEFT,KEY_A]: side = 0
		if k in [KEY_RIGHT,KEY_D]: side = 1
		launch = k in [KEY_ENTER,KEY_SPACE]
	elif event is InputEventJoypadButton:
		source = "pad"+str(event.device)+"_"+str(event.button_index)
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_DPAD_LEFT]: side = 0
		if event.button_index in [JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_DPAD_RIGHT]: side = 1
		launch = event.button_index==JOY_BUTTON_A
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		source = "mouse"
		if down:
			if not Rect2(0,0,720,510).has_point(pos): return
			mouse_side = 2 if waiting or phase==BELL else int(pos.x>=337)
			drag_origin = pos.y
		launch = mouse_side==2
		if not launch: side = mouse_side
		if not down: mouse_side = -1
	if launch and down and phase!=PLAY:
		reset(true)
		if source=="mouse": mouse_side = 2
		phase = PLAY
		rescued = false
		set_process(true)
		_music()
	if phase!=PLAY: return
	if side>=0:
		if down:
			if not held[side]: _sound("staple",.96+side*.1)
			held_keys[side][source] = true
		else: held_keys[side].erase(source)
		held[side] = not held_keys[side].is_empty()
	if launch and waiting:
		if down and not pulling:
			launcher = source
			pulling = true
			_sound("spring",.82)
		elif not down and pulling and launcher==source:
			pulling = false
			waiting = false
			gate_open = true
			skill = charge>=.55 and charge<=.72
			speed.y = -865.-charge*200.
			charge = 0.
			_sound("staple",.72)

func _process(delta: float) -> void:
	timer += minf(delta,.15)
	while timer>=DT and phase==PLAY:
		timer -= DT
		_step()
	if not waiting:
		trail.append(ball)
		if trail.size()>6: trail.remove_at(0)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _tip(i: int) -> Vector2:
	var angle := .475-.865*float(lift[i])
	return HINGES[i]+Vector2(cos(angle)*(1-2*i),sin(angle))*73.

# Resolve in the contact surface's frame. The tip travels farther in a
# tick than the heel. A held stapler has zero angular velocity.
func _bounce(a: Vector2,b: Vector2,r: float,omega:=0.,elasticity:=.72) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(ball,a,b)
	var offset := ball-closest
	if offset.length_squared()>=r*r: return false
	var normal := offset.normalized() if not offset.is_zero_approx() else Vector2.UP
	ball = closest+normal*r
	var arm := closest-a
	var closing := (speed-Vector2(-arm.y,arm.x)*omega).dot(normal)
	if closing>=0.: return false
	speed -= (1.+elasticity)*closing*normal
	if omega!=0. and normal.y<-.2: skill = false
	return closing < -45.

func _award(value: int) -> void:
	points += value
	if points>best:
		best = points
		best_dirty = true

func _message(words: String) -> void:
	stamp = words
	bonus = 1.35

func _stamp(i: int) -> void:
	flash[i] = .16
	streak = mini(4,streak+1) if combo_left>0. and i!=previous else 1
	previous = i
	combo_left = 1.6
	var payout := 100*streak*(2 if overtime>0. else 1)
	_award(payout)
	_sound("key",1.+.18*i)
	if skill and i==0:
		_award(500)
		_message("EARLY BIRD   +500")
	elif streak>1: _message("CHAIN ×%d   +%d" % [streak,payout])
	skill = false
	lights |= 1<<i
	if lights!=7: return
	lights = 0
	shift += 1
	if overtime>0.:
		_award(3000)
		_message("BUDGET SURPLUS   +3000")
		if not rescued:
			balls += 1
			rescued = true
			_message("PTO APPROVED   +1 BALL   +3000")
		overtime = 0.
	else:
		_award(1000)
		_message("FILED   +1000")
		overtime = 10.
	_sound("bell",1.15)

func _step() -> void:
	bonus = maxf(0.,bonus-DT)
	combo_left = maxf(0.,combo_left-DT)
	overtime = maxf(0.,overtime-DT)
	for i in 3: flash[i] = maxf(0.,flash[i]-DT)
	for i in 2:
		sling[i] = maxf(0.,sling[i]-DT)
		var old: float = lift[i]
		lift[i] = move_toward(old,1. if held[i] else 0.,DT*(14. if held[i] else 10.))
		var omega := (float(lift[i])-old)*-.865*(1-2*i)/DT
		if not waiting: _bounce(HINGES[i],_tip(i),16.,omega,.49)
	if waiting:
		if pulling and not manual: charge = minf(1.,charge+DT*1.45)
		ball.y = SERVE.y+charge*20.
		return
	speed.y += (720.+minf(shift,4)*22.)*DT
	speed = speed.limit_length(1100.)
	ball += speed*DT
	spin = fmod(spin+speed.x*DT/8.,TAU)
	for i in RAILS.size()-1: _bounce(RAILS[i],RAILS[i+1],12.)
	if ball.y<96.: gate_open = false
	if not gate_open: _bounce(Vector2(482,109),Vector2(516,109),12.)
	for i in 2:
		var edge := Vector2(192+290*i,350)
		_bounce(edge,HINGES[i],14.)
		var sign_x := 1-2*i
		var low := edge+Vector2(sign_x*72,7)
		if _bounce(edge+Vector2(sign_x*38,-60),low,14.) and sling[i]<=0.:
			sling[i] = .18
			if (ball.x-low.x)*sign_x> -12.:
				speed += Vector2(sign_x*165.,-130.)
				_award(25)
				_sound("card",.92+i*.15)
	for i in 3:
		var d: Vector2 = ball-PINS[i]
		if d.length_squared()>=35.*35.: continue
		var n := d.normalized() if not d.is_zero_approx() else Vector2.UP
		ball = PINS[i]+n*35.
		if speed.dot(n)>=0.: continue
		speed = speed.bounce(n)*.84
		if flash[i]<=0.:
			speed += n*248.
			_stamp(i)
	speed = speed.limit_length(1100.)
	if ball.y>519:
		balls -= 1
		_serve()
		_save()
		_sound("paper",.88)
		_message("POSITION ELIMINATED")
		if balls==0:
			phase = BELL
			set_process(false)
			waltz.stop()
		return
	# Only recover a genuinely stationary ball, never a held cradle.
	if ball.distance_squared_to(slow_at)>100. or (ball.y>354. and (held[0] or held[1])):
		stranded = 0.
		slow_at = ball
	else: stranded += DT
	if stranded>1.65 or (gate_open and ball.x>482. and 118.<ball.y and ball.y<470. and speed.y>0.):
		_serve()
		_message("RETURN TO SENDER")

func _strip(a: Vector2,b: Vector2,w: float,c: Color) -> void:
	draw_line(a+Vector2(2,5),b+Vector2(2,5),Color("#482d28"),w+2,true)
	draw_line(a,b,STOCK,w+2,true)
	draw_line(a,b,c,w,true)
	draw_line(a-Vector2(0,2),b-Vector2(0,2),Color(1,1,1,.36),1.5,true)

func _stock() -> void:
	board.draw_rect(Rect2(0,0,720,510),TEAL)
	for x in range(0,720,9):
		board.draw_line(Vector2(x,0),Vector2(x,510),Color(0,0,0,.08),3.)
	board.draw_rect(Rect2(171,8,365,501),Color("#ae7550"))
	for y in range(10,508,6):
		board.draw_line(Vector2(171,y),Vector2(536,y),Color("#653f30"),2.)
	board.draw_rect(Rect2(180,14,347,490),STOCK)
	for y in range(48,500,18):
		board.draw_line(Vector2(181,y),Vector2(525,y),Color("#c5d1bf"))
	board.draw_line(Vector2(216,18),Vector2(216,502),Color("#d68a76"),2.)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1927
	for j in 600:
		var p := Vector2(rng.randf_range(185,520),rng.randf_range(18,499))
		board.draw_line(p,p+Vector2(4,rng.randf_range(-3,3)),Color("#75422420"))
	for j in 4:
		board.draw_arc(Vector2(412+j,257),41+j,.5*j,5.8,55,Color("#914f2120"),2.,true)
	for j in 6: board.draw_circle(Vector2(207,112+j*44),4,Color("#724834"))
	for i in 2:
		var x := 5.+i*538.
		board.draw_rect(Rect2(x+7,102,151,301),Color("#102f30"))
		board.draw_rect(Rect2(x+4,97,151,301),Color("#d7ba85"))
		board.draw_rect(Rect2(x+51,88,58,22),Color("#f1dfa5c4"))
		if cast:
			for delta in [5,0]:
				board.draw_texture_rect_region(cast,Rect2(x-51+delta,111+delta,265,265),Rect2(i*384,0,384,384),Color("#261c2599") if delta else Color.WHITE)
		board.draw_circle(Vector2(x+78,99),7,RED)
		board.draw_circle(Vector2(x+76,97),2,CREAM)
		board.draw_rect(Rect2(x+4,431,151,42),INK)
		board.draw_rect(Rect2(x+8,435,143,34),Color("#adca9a"))

func _stapler(i: int) -> void:
	var pivot: Vector2 = HINGES[i]
	var tip := _tip(i)
	var along := (tip-pivot).normalized()
	var up := along.orthogonal()*(1-2*i)
	_strip(pivot,tip,15,INK)
	draw_line(pivot-up*5,tip-up*5,Color("#bfc7c4"),3.,true)
	draw_line(tip-up*5,tip+up*4,CREAM,4.,true)
	draw_line(pivot,tip+up*4,RED,10.,true)
	draw_line(pivot+up*4,tip+up*7,Color("#ff9d81"),2.,true)
	draw_circle(pivot,10,RED)
	draw_circle(pivot,5,GOLD)
	draw_line(pivot-along*3,pivot+along*3,INK,2.)

func _draw() -> void:
	for i in 2:
		var x := 5.+i*538.
		_line(["MINA","NOELLE"][i],388,16,TEAL,x+4,151,true)
		_line(["SCORE","HIGH SCORE"][i],425,16,GOLD,x+4,151)
		_line("%06d"%(points if i==0 else best),462,27,INK,x+4,151)
	_line("PAPER",44,33,STOCK,0,166,true)
	_line("JAM",78,35,GOLD,0,166,true)
	_line("BALLS LEFT",40,17,GOLD,542,178)
	for i in balls: draw_circle(Vector2(628+(i-(balls-1)*.5)*22,63),8,STOCK)
	_line("NORMAL WORKING CONDITIONS",35,15,TEAL,186,333,true)
	for i in RAILS.size()-1: _strip(RAILS[i],RAILS[i+1],8,TEAL)
	if not gate_open: draw_line(Vector2(482,109),Vector2(516,109),RED,3.)
	for i in 2:
		var edge := Vector2(192+290*i,350)
		var offset := 1-2*i
		_strip(edge,HINGES[i],12,TEAL)
		var a := edge+Vector2(offset*38,-60)
		var b := edge+Vector2(offset*72,7)
		draw_colored_polygon(PackedVector2Array([a,b,edge+Vector2(offset*18,0)]),INK)
		_strip(a,b,12,GOLD if sling[i]>0. else RED)
		for pin in [a,b]:
			draw_circle(pin,6,INK)
			draw_circle(pin,3,CREAM)
		_stapler(i)
	for i in 3:
		var p: Vector2 = PINS[i]
		var lit := (lights & (1<<i))!=0
		draw_circle(p+Vector2(2,5),27,Color("#784431"))
		draw_circle(p,27,RED if lit else TEAL)
		draw_circle(p,22,GOLD if lit else STOCK)
		if flash[i]>0.: draw_circle(p,29+flash[i]*34,RED,false,2.,true)
		_line(["N","W","C"][i],p.y+9,25,TEAL,p.x-22,44,true)
	_line(stamp if bonus>0 else "N • W • C   +1000",291,17,RED,240,194)
	_line("OVERTIME  ×2   %.1fs"%overtime if overtime>0. else "GOLD → N   +500" if waiting or skill else "FILE ALL THREE",312,15,TEAL,254,166)
	if waiting:
		draw_rect(Rect2(490,192,18,184),INK)
		draw_rect(Rect2(492,194,14,180*charge),Color("#83b6af"))
		draw_rect(Rect2(490,293,18,30.6),GOLD)
		draw_line(Vector2(486,194+charge*180),Vector2(512,194+charge*180),RED,5.)
	var head := Vector2(499,438+charge*20)
	for j in 8:
		draw_line(head+Vector2(-6,0).lerp(Vector2(-6,466-head.y),j/8.),head+Vector2(6,0).lerp(Vector2(6,466-head.y),(j+1)/8.),INK,2.)
	_strip(head-Vector2(7,0),head+Vector2(7,0),8,RED)
	if phase!=BELL:
		for i in trail.size(): draw_circle(trail[i],i+2,Color("#40888d4a"))
		draw_circle(ball+Vector2(2,3),9,Color("#4e3636"))
		draw_circle(ball,8,INK)
		draw_circle(ball-Vector2(1,1),6,Color("#92bec5"))
		draw_arc(ball,5,spin,spin+1.8,10,TEAL,2.)
		draw_circle(ball-Vector2(3,3),3,Color.WHITE)
	if (phase!=PLAY or waiting) and not pulling:
		draw_rect(Rect2(225,176,224,23),RED)
		_line("SHIFT OVER" if phase==BELL else "PULL TO START" if phase==CARD else "HOLD TO LAUNCH",194,18,STOCK,225,224)
	_line(notice if notice!="" else "YOUR SERVICES ARE NO LONGER REQUIRED" if phase==BELL else "SPRING   %d%%"%(charge*100) if pulling else "HOLD   •   RELEASE" if waiting else "MIND THE GAP",490,14,TEAL,203,272)
