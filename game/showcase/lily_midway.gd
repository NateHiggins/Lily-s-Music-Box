extends "res://showcase/encore_cabinet.gd"
## A paper theatre on a continuous chain. No world input polling or timers
## outside an active credit. The promenade drives a silent 12 Hz exhibition.
const Track := preload("res://showcase/midway_track.gd")
const BELT := 364.
const RED := Color("#cc3954")
const BRASS := Color("#b16b38")
const BOOK := "user://vantry_records.cfg"
var credit := 3
var best := 0
var record_key: String
var track: Track
var art := {}
var lag := 0.
var bump := 0.
var record_path := BOOK
var demo_lag := 0.
var chime := 0.
var landing := 0.
var bow := 0.
var pedal := AudioStreamPlayer.new()
var bell := AudioStreamPlayer.new()

func install(parent: Node, glass: MeshInstance3D, card: Dictionary) -> void:
	credit = int(card.rounds[0])
	record_key = "lily_midway_%d" % credit
	read_record()
	var pieces := ["bg_gallery","platform_gallery","floor_guardian","lily_jump_f_1","lily_fall_f_1"]
	for i in 6: pieces.append("lily_walk_f_%d" % i)
	for pose in ["jump","fall"]:
		for i in [0,2]: pieces.append("lily_%s_f_%d"%[pose,i])
	for i in 3: pieces.append("lily_bow_f_%d"%i)
	for piece in pieces:
		var image := Image.load_from_file("res://showcase/midway/%s.png" % piece)
		art[piece] = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	if phase!=PLAY or not track or track.score()<=best: return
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
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func begin() -> void:
	reset(true)
	phase = PLAY
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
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
	return Device.pick("Space / click","A")+("   Jump" if phase==PLAY else "   Play")+Device.pick("     Esc   Leave","     B   Leave")

func _process(delta: float) -> void:
	if phase==BELL:
		bow = minf(.54,bow+delta)
		for item in track.obstacles:
			if item.hit: item.compression = minf(1.,item.compression+delta/.15)
		bump = maxf(0.,bump-delta)
		if bow>=.54: set_process(false)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()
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
			landing = .12
			pedal.pitch_scale = 1.28
			pedal.play()
		lag -= Track.STEP
	if old_tickets!=track.tickets:
		bump = .28
		pedal.pitch_scale = .64
		pedal.play()
		bell.stop()
	elif old_notes!=track.notes:
		chime = .28
		bell.pitch_scale = [1.,1.189,1.335,1.498,1.782][(track.notes-1)%5]
		bell.play()
	if track.tickets==0:
		_save()
		phase = BELL
		chime = 0.
		landing = 0.
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _wheel(center: Vector2, radius: float, paint: Color, turn: float) -> void:
	draw_circle(center,radius+2.,INK)
	draw_circle(center,radius,GOLD)
	draw_circle(center,radius-3.,paint)
	for i in 8:
		var ray := Vector2.from_angle(turn+i*TAU/8.)
		draw_line(center,center+ray*(radius-4.),CREAM if i%2 else BRASS,4.)
	draw_circle(center,8.,INK)
	draw_circle(center,4.,GOLD)

func _belt() -> void:
	draw_rect(Rect2(0,BELT,720,146),INK)
	# Upper and return flights touch the same 34 px pitch circle.
	var turn := -track.distance/34.
	var pins := PackedVector2Array()
	for i in 9:
		var hub := Vector2(90*i,422)
		_wheel(hub,34.,Color("#306161"),turn)
		pins.append(hub+Vector2.from_angle(turn)*21.)
	draw_polyline(pins,INK,11.,true)
	draw_polyline(pins,BRASS,7.,true)
	draw_polyline(pins,GOLD,2.,true)
	for pin in pins:
		draw_circle(pin,7.,INK)
		draw_circle(pin,4.,CREAM)
	for i in 17:
		var x := 48.*i-fmod(track.distance,48.)
		draw_texture_rect(art.floor_guardian,Rect2(x,BELT,48,26),false)
		draw_texture_rect(art.platform_gallery,Rect2(720-x-48,457,48,26),false)
		draw_circle(Vector2(x+24,BELT+12),3.,GOLD)
	for y in [BELT,388,456,483]:
		draw_line(Vector2(0,y),Vector2(720,y),GOLD,3.)
	for x in range(0,721,30):
		draw_circle(Vector2(x,496),4.,CREAM if (x/30+int(track.distance/45))%3==0 else RED)

func _obstacle(item: Dictionary) -> void:
	var x: float = item.x
	var h := Track.top(item)
	# Retract into the belt, keeping the feet of the mechanism fixed.
	if item.hit:
		var squash := .9*smoothstep(0.,1.,item.compression)
		draw_set_transform(Vector2(0,BELT*squash),0.,Vector2(1.,1.-squash))
	draw_line(Vector2(x-26,BELT-1),Vector2(x+26,BELT-1),BRASS,6.)
	if item.kind==Track.JACK:
		draw_line(Vector2(x,BELT),Vector2(x,BELT-h+9),INK,8.)
		draw_line(Vector2(x,BELT),Vector2(x,BELT-h+9),CREAM,3.)
		var last := Vector2(x,BELT)
		for i in range(1,9):
			var pin := Vector2(x+(-1 if i%2 else 1)*14.,BELT-i*(h-14.)/8.)
			draw_line(last,pin,GOLD,5.)
			last = pin
		draw_rect(Rect2(x-22,BELT-h,44,18),CREAM)
		for i in 4: draw_rect(Rect2(x-22+12*i,BELT-h,7,18),RED)
		draw_rect(Rect2(x-22,BELT-h,44,18),INK,false,2.)
	elif item.kind==Track.PAIR:
		for side in [-1,1]: _wheel(Vector2(x+side*26,BELT-24),24.,RED,-track.distance/24.)
	else:
		_wheel(Vector2(x,BELT-28),28.,RED,-track.distance/28.)
	if item.hit: draw_set_transform(Vector2.ZERO)
	if phase!=BELL and not item.taken and not item.hit and not item.passed:
		var p := Vector2(x,BELT-181.)
		draw_circle(p,19.,INK)
		draw_arc(p,18.,0.,TAU,32,JADE,2.)
		draw_circle(p+Vector2(-3,6),6.,CREAM)
		draw_line(p+Vector2(2,6),p+Vector2(2,-10),CREAM,3.)
		draw_line(p+Vector2(2,-9),p+Vector2(10,-5),CREAM,4.)

func _stage() -> void:
	for i in 2:
		var x := i*720.-fmod(track.distance*.12,720.)
		draw_texture_rect(art.bg_gallery,Rect2(x,-62,720,480),false,Color(.68,.66,.84))
	# Scenery runs on a slower drum, behind the obstacle chain.
	for i in 6:
		var x := i*168.-fmod(track.distance*.32,168.)
		var mount_at := Vector2(x,146)
		draw_arc(mount_at+Vector2(84,0),84,PI,TAU,28,Color("#b78a5a90"),5.,true)
		draw_line(mount_at,Vector2(x,BELT),Color("#27152a9c"),12.)
		draw_line(mount_at,Vector2(x,BELT),Color("#f9d58566"),2.)
		draw_circle(mount_at,9.,BRASS)
		draw_circle(mount_at,5.,CREAM)
	for j in 6:
		draw_circle(Vector2(148,248),138.-j*15.,Color("#ffc77a0a"))
	draw_rect(Rect2(0,344,720,20),Color("#18182685"))
	_belt()

func _lily() -> void:
	var pose := "lily_walk_f_%d" % (int(track.distance/20.)%6)
	if track.airtime>0.:
		var frame := mini(5,int((Track.FLIGHT-track.airtime)*6./Track.FLIGHT))
		pose = "lily_%s_f_%d"%["jump" if frame<3 else "fall",frame%3]
	if phase==BELL: pose = "lily_bow_f_%d"%mini(2,int(bow*6.))
	var sprite: Texture2D = art[pose]
	var rise := track.height*(1.-smoothstep(0.,.16,bow))
	var feet := Vector2(Track.RUNNER,BELT-rise)
	var lift := Vector2(Track.RUNNER,feet.y-49.)
	var joint := Vector2(Track.RUNNER-sqrt(110.*110.-pow((49.+rise)*.5,2.)),BELT-(49.+rise)*.5)
	draw_line(Vector2(Track.RUNNER,BELT),joint,INK,8.)
	draw_line(Vector2(Track.RUNNER,BELT),joint,GOLD,3.)
	draw_line(joint,lift,BRASS,5.)
	draw_circle(joint,7.,INK)
	draw_circle(joint,4.,GOLD)
	draw_set_transform(Vector2(Track.RUNNER,BELT),0.,Vector2(1.-rise/240.,.16))
	draw_circle(Vector2.ZERO,41.,Color("#180f28ba"))
	draw_set_transform(Vector2.ZERO)
	var stretch := sin(PI*landing/.12)*.09
	var extent := sprite.get_size()*Vector2(2.+stretch,2.-stretch)
	var rect := Rect2(feet-extent*Vector2(.5,1.),extent)
	draw_texture_rect(sprite,Rect2(rect.position+Vector2(5,4),extent),false,Color("#130d22bf"))
	draw_texture_rect(sprite,rect,false,RED if bump>0. else Color.WHITE)
	if chime>0.:
		var p := Vector2(Track.RUNNER+72.,BELT-185.-(.28-chime)*182.)
		draw_circle(p,21.,INK)
		_line("+50",p.y+6,16,JADE,p.x-20,40)

func _draw() -> void:
	if not track: return
	_stage()
	for item in track.obstacles: _obstacle(item)
	_lily()
	for i in 2:
		var x := float(i*720)
		var side := 1.-2.*i
		for j in 3:
			var a := Vector2(x+side*j*8,56)
			var b := Vector2(x+side*(68.-j*16),56)
			var c := Vector2(x+side*(12.-j*4),338.-j*25)
			draw_colored_polygon(PackedVector2Array([a,b,c]),[Color("#510f2b"),Color("#942745"),RED][j])
			draw_line(b,c,GOLD,2.,true)
	draw_rect(Rect2(0,0,720,56),INK)
	for i in 12:
		var p := Vector2(i*60.+30.,55.)
		draw_arc(p,29.,0.,PI,16,GOLD,3.,true)
		draw_circle(p+Vector2(0,12),5.,JADE if i==track.notes%12 else BRASS)
	if phase==CARD:
		_line("Lily’s Midway",42,37,GOLD,0,720,true)
		return
	_line("%06d" % track.score(),39,31,CREAM,10,166)
	_line("BEST   %06d" % best,37,22,GOLD,200,282)
	_line("TICKETS",37,16,JADE,475,90)
	for i in credit:
		var x := 578.+i*42.
		draw_rect(Rect2(x,14,34,26),GOLD if i<track.tickets else BRASS)
		for j in [14,40]: draw_circle(Vector2(x+17,j),3.,INK)
		_line(str(i+1) if i<track.tickets else "×",33,16,INK,x,34)
	if phase in [READY,BELL]:
		draw_rect(Rect2(64,94,592,136),INK)
		draw_rect(Rect2(69,99,582,126),GOLD,false,2.)
		_line("Lily’s Midway" if phase!=BELL else "Last Bell",159,52,GOLD,76,568,true)
		var words := "Jump the drums and catch the notes"
		if phase==BELL:
			words = "%d cleared    /    %d %s    /    %d points" % [track.cleared,track.notes,"note" if track.notes==1 else "notes",track.score()]
		_line(notice if notice!="" else words,202,23,CREAM)
