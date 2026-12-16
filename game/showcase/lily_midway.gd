extends "res://showcase/encore_cabinet.gd"
## A paper theatre on a continuous chain. No world input polling or timers
## outside an active credit. The promenade drives a silent 12 Hz exhibition.
const Track := preload("res://showcase/midway_track.gd")
const CUE_OPEN := .56
const CUE_CLOSE := .39
const BOOK := "user://vantry_records.cfg"
var credit := 3
var best := 0
var record_key: String
var track: Track
var lag := 0.
var bump := 0.
var record_path := BOOK
var demo_lag := 0.
var chime := 0.
var landing := 0.
var bow := 0.
# -1 belongs to the local game. The aisle is 0 and the relay seats are 1..3.
var club_role := -1
var club_turn := 0
var club_go := false
var pedal := AudioStreamPlayer.new()
var bell := AudioStreamPlayer.new()

func install(parent: Node, glass: MeshInstance3D, card: Dictionary) -> void:
	credit = int(card.rounds[0])
	record_key = "lily_midway_%d" % credit
	read_record()
	add_child(bell)
	bell.stream = AudioStreamWAV.load_from_file("res://showcase/midway/bell.wav")
	bell.volume_db = -10.
	bell.bus = &"Gameplay"
	add_child(pedal)
	pedal.stream = preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
	pedal.bus = &"Gameplay"
	pedal.volume_db = -17.
	mount(parent,glass,0)
	reset(false)

func read_record() -> void:
	var book := ConfigFile.new()
	if book.load(record_path)==OK: best = maxi(0,int(book.get_value("best",record_key,0)))

func _save() -> void:
	if club_role >= 0 or phase!=PLAY or not track or track.score()<=best: return
	var book := ConfigFile.new()
	if book.load(record_path) in [OK,ERR_FILE_NOT_FOUND]:
		best = maxi(track.score(),int(book.get_value("best",record_key,0)))
		book.set_value("best",record_key,best)
		if book.save(record_path)==OK: return
	notice = "Record unsaved"

func _exit_tree() -> void:
	_save()

func reset(active: bool) -> void:
	_save()
	super(active)
	club_role = -1
	club_turn = 0
	club_go = false
	pedal.stop()
	landing = 0.
	bow = 0.
	chime = 0.
	demo_lag = 0.
	bell.stop()
	lag = 0.
	bump = 0.
	track = Track.new(credit,1927)

func exhibit(delta: float) -> void:
	if phase!=CARD: return
	demo_lag += minf(.12,delta)
	if demo_lag<1./12.: return
	demo_lag = fmod(demo_lag,1./12.)
	# Simulate all ten ticks, including takeoff. No player inputs or records.
	for tick in 10:
		for item in track.obstacles:
			var lead: float = (item.x-Track.RUNNER)/track.speed
			if lead>.41 and lead<=.42: track.jump()
		track.step()
	if track.cleared>=12 or track.tickets==0: track = Track.new(credit,1927)

func begin() -> void:
	reset(true)
	phase = PLAY
	set_process(true)

func handle(event: InputEvent, pos: Vector2) -> void:
	if not event.is_pressed() or event.is_echo(): return
	var press: bool = event is InputEventKey and (event.physical_keycode if event.physical_keycode else event.keycode) in [KEY_SPACE,KEY_ENTER,KEY_UP]
	press = press or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A)
	press = press or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and Rect2(0,0,720,510).has_point(pos))
	if not press: return
	if phase==PLAY: track.jump()
	elif phase!=CARD: begin()

func hint() -> String:
	var action := "   Jump" if phase == PLAY else "   Start   ·   Tap again to jump the drums"
	return Device.pick("Space / click","A") + action + Device.pick(" · Esc   Leave"," · B  Leave")

func _process(delta: float) -> void:
	if phase==BELL:
		bow = minf(.54,bow+delta)
		for item in track.obstacles:
			if item.hit: item.compression = minf(1.,item.compression+delta/.15)
		bump = maxf(0.,bump-delta)
		if bow>=.54: set_process(false)
		return
	if phase!=PLAY: return
	chime = maxf(0.,chime-delta)
	landing = maxf(0.,landing-delta)
	var old_notes := track.notes
	var old_tickets := track.tickets
	lag += minf(delta,.20)
	bump = maxf(0.,bump-delta)
	while lag >= Track.STEP and track.tickets>0:
		var flying := track.airtime>0.
		track.step()
		if flying and track.airtime<=0.:
			land()
		lag -= Track.STEP
	score_sound(old_notes, old_tickets)
	if track.tickets==0:
		_save()
		phase = BELL
		if club_role < 0:
			_finish_tickets("Lily’s Midway", ticket_tier(track.cleared, 3, 6, 12))
		chime = 0.
		landing = 0.

func land() -> void:
	landing = .12
	pedal.pitch_scale = 1.28
	pedal.play()

func score_sound(old_notes: int, old_tickets: int) -> void:
	if old_tickets!=track.tickets:
		bump = .28
		pedal.pitch_scale = .64
		pedal.play()
		bell.stop()
	elif old_notes!=track.notes:
		chime = .28
		bell.pitch_scale = [1.,1.189,1.335,1.498,1.782][(track.notes-1)%5]
		bell.play()
