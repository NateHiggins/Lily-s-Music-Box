extends "res://showcase/encore_cabinet.gd"
## Guest slot. Both games use the existing penny-machine lens and inputs.
const Programme := preload("res://showcase/programme.gd")
const BOARD := Rect2(212,101,296,296)
const SAVE := "user://vantry_records.cfg"
var entry: Dictionary
var track := false
var stage := 0
var moves := 0
var grid := 0
var best := 0
var record_key := ""
var bell := AudioStreamPlayer.new()

func install(parent: Node, glass: MeshInstance3D, card: Dictionary) -> void:
	entry = card
	track = entry.game=="tram"
	var rounds := PackedInt32Array(entry.rounds)
	record_key = "%s_%s_%s" % [entry.id,entry.game,str(rounds).sha256_text().left(12)]
	var book := ConfigFile.new()
	if book.load(SAVE)==OK: best = int(book.get_value("best",record_key,0))
	_load_round()
	mount(parent,glass,0)
	add_child(bell)
	bell.stream = preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
	bell.volume_db = -12.

func reset(active: bool) -> void:
	super(active)
	stage = 0
	moves = 0
	dial = 5
	_load_round()

func _load_round() -> void:
	grid = int(entry.rounds[stage])
	if not track: grid = Programme.lights(grid)
	left = 0.

func begin() -> void:
	reset(true)
	phase = PLAY
	set_process(track)
	queue_redraw()

func _process(delta: float) -> void:
	left = fmod(left + delta*(2.4+stage*.28),16.)
	_paint_plate()

func _paint_plate() -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _finish_round() -> void:
	bell.pitch_scale = 1.55
	stage += 1
	if stage < entry.rounds.size():
		_load_round()
		return
	set_process(false)
	phase = BELL
	notice = "Journey complete" if track else "Good night, Queens"
	if best==0 or moves<best:
		best = moves
		var book := ConfigFile.new()
		book.load(SAVE)
		book.set_value("best",record_key,best)
		if book.save(SAVE)!=OK: notice += "   ·   Record unsaved"

func handle(event: InputEvent, pos: Vector2) -> void:
	if not event.is_pressed() or event.is_echo(): return
	var key: int = event.physical_keycode if event is InputEventKey else 0
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var click: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	var accept := key in [KEY_ENTER,KEY_SPACE] or pad==JOY_BUTTON_A
	if click and not Rect2(0,0,720,510).has_point(pos): return
	if phase!=PLAY:
		if accept or click: begin()
		return
	if not track:
		if key in [KEY_A,KEY_LEFT] or pad==JOY_BUTTON_DPAD_LEFT: dial = dial/4*4+posmod(dial-1,4)
		if key in [KEY_D,KEY_RIGHT] or pad==JOY_BUTTON_DPAD_RIGHT: dial = dial/4*4+posmod(dial+1,4)
		if key in [KEY_W,KEY_UP] or pad==JOY_BUTTON_DPAD_UP: dial = posmod(dial-4,16)
		if key in [KEY_S,KEY_DOWN] or pad==JOY_BUTTON_DPAD_DOWN: dial = posmod(dial+4,16)
		if click:
			if not BOARD.has_point(pos): return
			var cell := Vector2i((pos-BOARD.position)/74.)
			dial = cell.y*4+cell.x
	if accept or click:
		moves += 1
		bell.pitch_scale = .85
		if track:
			if roundi(pingpong(left,8.))+1==grid: _finish_round()
		else:
			grid ^= Programme.lights(1<<dial)
			if not grid: _finish_round()
		bell.play()
	_paint_plate()

func hint() -> String:
	var action := Device.pick("Enter / click","A")
	if phase==PLAY:
		action += "   Brake" if track else Device.pick("   Switch   ·   Arrows   Choose","   Switch   ·   D-pad   Choose")
	else: action += "   Play"
	return action+Device.pick("   ·   Esc   Leave","   ·   B   Leave")

func _draw() -> void:
	var accent := Color("#ff9373") if track else JADE
	draw_rect(Rect2(0,0,720,510),Color("#101d2a") if track else Color("#211431"))
	for i in [8,14]: draw_rect(Rect2(i,i,720-2*i,510-2*i),accent,false,2.)
	for i in 23:
		var h := 28.+posmod(i*47,112)
		var x := 17.+30.*i
		draw_rect(Rect2(x,490-h,29,h),Color("#121120"))
		for j in int(h/18.):
			if (j+i)%3: draw_rect(Rect2(x+5,479-j*18,6,7),Color("#92624d"))
	_line(entry.title.to_upper(),66,40,GOLD,20,680,true)
	if phase==BELL:
		_line(notice,226,36,accent,30,660,true)
		_line("%d attempts     •     Best %d" % [moves,best],293,27)
		_line("Another round?",412,24)
		return
	if track:
		var car := 84.+69.*pingpong(left,8.)
		draw_line(Vector2(57,280),Vector2(664,280),GOLD,5.)
		draw_line(Vector2(57,182),Vector2(664,182),GOLD,2.)
		for i in 9:
			var x := 84.+69.*i
			var stop := i+1==grid
			if stop: draw_rect(Rect2(x-33,188,66,128),Color("#8c463a"))
			draw_circle(Vector2(x,280),10,accent if stop else CREAM)
			_line(str(i+1),344,25,accent if stop else CREAM,x-29,58)
		draw_polyline(PackedVector2Array([Vector2(car,224),Vector2(car+15,205),Vector2(car,182)]),CREAM,3.)
		draw_rect(Rect2(car-27,221,54,48),accent)
		for i in 3: draw_rect(Rect2(car-21+i*15,228,12,22),INK)
		_line("Brake on the lit stop",134,28)
	else:
		for i in 16:
			var pos := BOARD.position+Vector2(i%4,i/4)*74.
			var tint := GOLD if grid & (1<<i) else Color("#4c3d62")
			draw_rect(Rect2(pos+Vector2(6,5),Vector2(62,64)),tint)
			draw_rect(Rect2(pos+Vector2(6,23),Vector2(62,4)),INK)
			draw_rect(Rect2(pos+Vector2(35,5),Vector2(4,64)),INK)
			draw_rect(Rect2(pos+Vector2(3,68),Vector2(68,3)),CREAM)
			if i==dial and phase==PLAY: draw_rect(Rect2(pos,Vector2(74,74)),accent,false,5.)
		_line("Douse every light. Each switch flips its four neighbours too.",434,21,CREAM,26,668)
	var line := "Round %d / %d      •      Attempts %d" % [stage+1,entry.rounds.size(),moves]
	if phase!=PLAY: line = "A PENNY ON THE HOUSE" if best==0 else "HOUSE RECORD     •     %d" % best
	_line(line,473,22,accent)
