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
	hotseat.start()
	phase = PLAY
	set_process(track or hotseat.count > 1)

func _process(delta: float) -> void:
	if track: left = fmod(left + delta*(2.4+stage*.28),16.)
	if hotseat.count > 1 and phase == PLAY:
		hotseat.remaining = maxf(0., hotseat.remaining - delta)
		if not hotseat.remaining:
			set_process(false)
			phase = BELL
			hotseat.finish_guest(self, false)
			_finish_tickets(entry.get("title", "Tram" if track else "Lights"), 0)

func _finish_round() -> void:
	bell.pitch_scale = 1.55
	stage += 1
	if stage < entry.rounds.size():
		_load_round()
		return
	set_process(false)
	phase = BELL
	notice = "Last stop!" if track else "Good night, Queens"
	if hotseat.count > 1:
		hotseat.finish_guest(self, true)
	var par := int(entry.rounds.size()) * (1 if track else 4)
	var award := 1 + int(moves <= par * 2) + int(moves <= par)
	_finish_tickets(entry.get("title", "Tram" if track else "Lights"), award)
	if hotseat.count > 1:
		return
	if best==0 or moves<best:
		best = moves
		var book := ConfigFile.new()
		book.load(SAVE)
		book.set_value("best",record_key,best)
		if book.save(SAVE)!=OK: notice += "   ·   Record unsaved"

func handle(event: InputEvent, pos: Vector2) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if hotseat.select_hand(self, event, false): return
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

func hint() -> String:
	var action := Device.pick("Enter / click","A")
	if phase==PLAY:
		action += "   Stop on the light" if track else Device.pick(
			"   Flip a cross of lights   ·   Arrows   Pick","   Flip a cross of lights   ·   D-pad   Pick")
	else: action += "   Start"
	var line := action+Device.pick("   ·   Esc   Leave","   ·   B   Leave")
	return hotseat.guide(self, line, Device.is_pad(), false, true)
