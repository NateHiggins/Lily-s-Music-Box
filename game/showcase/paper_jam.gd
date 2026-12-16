extends "res://showcase/encore_cabinet.gd"
## Paper Jam • Normal Working Conditions. Coordinates map to 1.8 mm on the inclined playfield.
const DT := 1.0/240.0
const RAILS := [
	Vector2(192,350),Vector2(192,94),Vector2(240,46),Vector2(470,46),
	Vector2(516,92),Vector2(516,470),Vector2(482,470),Vector2(482,109)]
const PINS := [Vector2(272,146),Vector2(402,146),Vector2(337,228)]
const HINGES := [Vector2(250,397),Vector2(424,397)]
const SERVE := Vector2(499,426)
const BOOK := "user://vantry_records.cfg"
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
var plunger_knob := Vector3.ZERO
# -1 local, 0 aisle, 1 left, 2 right and spring, 3 audience.
var club_role := -1
var club_header := ""
var club_footer := ""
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
var _returned := false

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
	var counter := get_parent()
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
	club_role = -1
	club_header = ""
	club_footer = ""
	waltz.stop()
	for sound in tracks.values(): sound.stop()
	balls = credit
	points = 0
	shift = 0
	_returned = false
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
	var back := Device.pick("   ·   Esc   Leave", "   ·   B   Leave")
	if phase == BELL:
		return Device.pick("Space / click", "A") + "   Play again" + back
	if waiting:
		return Device.pick("Hold Space or drag down", "Hold A") + ". Let go to launch." + back
	var flip := Device.pick("A / D or click sides", "LB / RB") + "   Flip"
	var goal := "Light all 3 bumpers"
	if overtime > 0.:
		goal = "Light all 3 again for " + ("+3,000" if rescued else "a free ball!")
	return flip + "   ·   " + goal + back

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
		if not waiting and _bounce(HINGES[i], _tip(i), 16., omega, .49):
			if held[i] and omega != 0.:
				_returned = true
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
			if club_role < 0 and _returned:
				_finish_tickets("Paper Jam", ticket_tier(points, 100, 1000, 3000))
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
