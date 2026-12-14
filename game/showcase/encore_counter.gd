extends CanvasLayer
## A flip-tile challenge, listening counter and photographic viewfinder.
const Device := preload("res://showcase/input_device.gd")
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
const Timing := preload("res://scripts/device/wyrm_stack_play.gd")
var tracks: Array
const Face := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const PRINTS := ["Cel", "Sunday comic", "Midnight noir"]
const WYRM := 0
const RECORDS := 1
const PHOTO := 2
const HUSH := 3
const MOTH := 4
const Penny := preload("res://showcase/encore_cabinet.gd")
var machines: Array[Penny] = []
var home_fov: float
var organ_key := -1
var organ_strike := 0.
var organ_action := &""
const HUSH_VALVES := {&"hb_move_left":1, &"hb_move_down":2, &"hb_move_up":3, &"hb_move_right":4,
	&"hb_swing":7, &"hb_swap":8, &"hb_tool":9, &"hb_interact":10, &"hb_accept":11}
var signal_boxes: Array
var hush_panel: MeshInstance3D
var idle_picture: Texture2D
var hush := preload("res://showcase/hushbreakers.gd").new()
var controls := preload("res://showcase/arcade_hands.gd").new()
var mode := -1
var board := Board.new()
var running := false
var step := 0.
var drift := 0.
var score := 0
var best := 0
var pick := 0
var current := -1
var negative := 0
var camera_home: Transform3D
var printing := false
var shutter := 0.
var postcard_folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Vantry Arcade")
var result := ""
var music := AudioStreamPlayer.new()
var paper := ColorRect.new()
var title := Label.new()
var detail := Label.new()
var guide := Label.new()
var notice := Label.new()
var dots := Image.create(32,12,false,Image.FORMAT_RGB8)
var catalog: Dictionary
var player: PlayerController

func setup(post: Node) -> void:
	layer = 180
	player = post.player
	tracks = post.jukebox.tracks
	catalog = post.jukebox.cabinet._jukebox_catalog
	add_child(music)
	music.volume_db = -13
	music.finished.connect(_advance_record)
	add_child(paper)
	add_child(hush)
	hush.returned.connect(close)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.color = Color("#120f1ff5")
	for label: Label in [title,detail,guide]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_color_override("font_color", Color("#ffe3b3") if label == title else Color("#b5f5ed"))
	# Hands, flashing bulbs and white keys all cross the lower edge.
	# Let the label own the backing so it vanishes during postcard exposure.
	var strip := StyleBoxFlat.new()
	strip.bg_color=Color("#130f1bea")
	strip.border_color=Color("#c79959")
	strip.set_border_width_all(1)
	strip.set_corner_radius_all(5)
	strip.content_margin_left=12
	strip.content_margin_right=12
	strip.content_margin_top=3
	strip.content_margin_bottom=3
	guide.add_theme_stylebox_override("normal",strip)
	guide.add_theme_constant_override("outline_size",0)
	guide.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Reflow the pinned pack's first-run warning at viewport resolution.
	# The shell still owns acknowledgement and accessibility settings.
	add_child(notice)
	notice.hide()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.text = "Before you play\n\nThis game has moving and flashing images.\nReduce flashing is on. Change it in Settings.\nNothing is sent anywhere."
	var card := strip.duplicate() as StyleBoxFlat
	card.bg_color = Color("211a28")
	card.set_border_width_all(2)
	notice.add_theme_stylebox_override("normal",card)
	notice.add_theme_color_override("font_color",Color("fff2cf"))
	title.add_theme_font_override("font",Face)
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

func mount_skills(screens: Dictionary) -> void:
	for i in 3:
		var machine := Penny.new()
		machines.append(machine)
		machine.mount(self,screens[MOTH+i],i)

func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var scale := minf(size.x/960.,size.y/540.)
	for label: Label in [title,detail,guide]:
		label.size = Vector2(size.x,90*scale)
		label.add_theme_font_size_override("font_size",roundi(scale*(32 if label == title else 20 if label == detail else 17)))
	if mode == HUSH:
		notice.add_theme_font_size_override("font_size", roundi(22.*scale))
		notice.size = Vector2(548.,212.)*scale
		notice.position = (size*Vector2(.5,.54)-notice.size*.5).round()
	title.position.y = size.y*(.17 if mode==WYRM else .11)-title.size.y*.5
	_fit_guide()
	detail.size.y = (300. if mode == RECORDS else 90.)*scale
	detail.position.y = size.y*(.795 if mode == WYRM else .50)-detail.size.y*.5
	if mode>=MOTH:
		var machine := machines[mode-MOTH]
		var camera := player.camera
		camera.fov = 38.
		var distance := maxf(.344,.506*size.y/size.x)/tan(deg_to_rad(camera.fov*.5))
		if machine.deck:
			camera.fov = 60.
			var angle := Basis(Vector3.RIGHT,-.855)
			var aim := Vector3(0,1.044,.190)
			var reach := maxf(.837,.49*size.y/size.x)/tan(deg_to_rad(camera.fov*.5))
			camera.global_transform = machine.box.global_transform * Transform3D(angle,aim+angle.z*reach)
			return
		camera.global_transform = machine.box.global_transform * Transform3D(Basis.IDENTITY,Vector3(0,1.277,.295+distance))

	elif mode==RECORDS and signal_boxes.size()>mode:
		var eye := player.camera
		eye.fov = 37.
		var dz := maxf(.453,.365*size.y/size.x)/tan(deg_to_rad(eye.fov*.5))
		eye.global_transform = signal_boxes[mode].global_transform * Transform3D(Basis.IDENTITY,Vector3(0,.845,.319+dz))
	elif mode in [WYRM,HUSH] and signal_boxes.size()>mode:
		var eye := player.camera
		eye.fov = 36.
		var dz := maxf(.35,.514*size.y/size.x)/tan(deg_to_rad(eye.fov*.5))
		eye.global_transform = signal_boxes[mode].global_transform * Transform3D(Basis.IDENTITY,Vector3(0,1.25,.295+dz))

func open(which: int) -> void:
	mode = which
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	camera_home = player.camera.transform
	home_fov = player.camera.fov
	paper.visible = mode==PHOTO
	title.visible = mode==PHOTO
	detail.visible = mode < MOTH and mode!=RECORDS
	paper.material = null
	if mode>=MOTH:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		machines[mode-MOTH].reset(true)
	result = ""
	if mode == HUSH:
		music.stream_paused = music.playing
		if not hush.play(): result = "Hushbreakers unavailable   ·   Check the game pack"
		elif hush_panel and idle_picture:
			hush.hide()
			hush_panel.material_override.set_shader_parameter("picture",hush.view.get_texture())
	elif mode == PHOTO:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://showcase/encore_print.gdshader")
		paper.material = mat
		layer = 178
		# Look back down the nave from the photo counter.
		player.camera.look_at(get_parent().to_global(Vector3(14,2.5,54)),Vector3.UP)
	elif mode == WYRM:
		_reset()
	_refresh()
	_layout()
	controls.engage()
	show()

func close() -> void:
	if mode < 0: return
	if mode>=MOTH:
		machines[mode-MOTH].reset(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if mode == HUSH:
		if hush_panel and idle_picture: hush_panel.material_override.set_shader_parameter("picture",idle_picture)
		hush.hold()
		music.stream_paused = false
	organ_key = -1
	organ_strike = 0.
	shutter = 0.
	organ_action = &""
	controls.reset()
	layer = 180
	mode = -1
	player.camera.fov = home_fov
	player.camera.transform = camera_home
	player.set_physics_process(true)
	hide()

func _reset() -> void:
	board.reset(1929)
	step = 0.
	drift = 0.
	score = 0
	running = false
	_paint()

func _paint() -> void:
	paint_board(board,dots)

static func paint_board(game: RefCounted, image: Image) -> void:
	image.fill(Color("#332636"))
	for y in Board.ROWS:
		for x in Board.COLS:
			var cell := Vector2i(x,y)
			if x <= Board.WELL_LAST: image.set_pixelv(cell,Color("#4b3843"))
			if game.solid(cell): image.set_pixelv(cell, Color("#fccc90"))
	for v in game.piece: image.set_pixelv(v,Color("#ec8497"))
	for v in game.wyrm: image.set_pixelv(v,Color("#60dfc9"))
	image.set_pixelv(game.wyrm[0],Color.WHITE)
	if game.inside(game.pellet): image.set_pixelv(game.pellet,Color("#ffe053"))

func _process(delta: float) -> void:
	if mode < 0: return
	if mode == HUSH and organ_action != &"" and InputMap.has_action(organ_action) and Input.is_action_pressed(organ_action):
		# A held direction keeps its valve down for as long as the game moves.
		organ_strike = maxf(organ_strike,.62)
	if mode == PHOTO:
		# Give the shutter a visible downstroke before hiding the keys
		# and gloves for the single clean exposure.
		if shutter>0.:
			shutter=maxf(0.,shutter-minf(delta,.05))
			if shutter==0.: _print()
		var turn := Input.get_vector("look_left","look_right","look_up","look_down")
		_pan(turn*delta*1.5)
	if mode == WYRM and running:
		step += delta
		drift += delta
		if step >= Timing.STEP or drift >= Timing.DRIFT or not board.events.is_empty():
			if step >= Timing.STEP:
				step = fmod(step,Timing.STEP)
				board.step()
			if drift >= Timing.DRIFT:
				drift = fmod(drift,Timing.DRIFT)
				board.drift()
			for action in board.events:
				if action in ["eat","carve","clear"]: score += 3 if action == "clear" else 1
			best = maxi(score,best)
			board.events.clear()
			if not board.over.is_empty(): running = false
			_paint()
	_refresh()

func _fit_guide() -> void:
	var size := get_viewport().get_visible_rect().size
	guide.reset_size()
	var top := size.y*.012 if mode==HUSH else size.y*.988-guide.size.y
	guide.position=Vector2((size.x-guide.size.x)*.5,top).round()

func _refresh() -> void:
	var old := guide.text
	_refresh_text()
	if old!=guide.text:_fit_guide()

func _refresh_text() -> void:
	if mode != HUSH: notice.hide()
	if mode>=MOTH:
		guide.text = machines[mode-MOTH].hint()
		return
	var back := Device.pick("Esc   Back","B   Back")
	match mode:
		HUSH:
			title.text = ""
			detail.text = result
			# The cabinet pack owns its warning, title menu and in-game pause.
			# Only advertise moves after the visitor has made those choices.
			var state := str(hush.shell.get("state")) if is_instance_valid(hush.shell) else ""
			var leave := Device.pick("E  Leave","Back  Leave")
			notice.visible = state == "notice"
			if notice.visible:
				guide.text = Device.pick("Enter  Continue","A  Continue") + "     •     " + leave
			elif state == "title" or state == "pause" or state == "":
				guide.text = Device.pick("↑ ↓  Choose    Enter  Select","D-pad  Choose    A  Select") + "     •     " + leave
			else:
				guide.text = Device.pick("WASD  Move   Space  Swing   J  Swap   K  Tool   L  Use   Esc  Menu",
					"Stick  Move   B  Swing   X  Swap   Y  Tool   A  Use   Start  Menu") + "   •   " + leave
		WYRM:
			title.text = ""
			detail.text = "Beat Vantry at 5\nEat gold +1   ·   Carve pink +1   ·   Clear +3"
			if running: detail.text = "Best %d\nEat gold or carve +1  ·  Clear column +3" % best
			if not board.over.is_empty(): detail.text = ("You beat Vantry!" if score >= 5 else "The house wins") + "    ·    Best %d" % best
			detail.text = "%d / 5    •    "%score+detail.text
			guide.text = Device.pick("Arrows or WASD   Steer     Space   ","D-pad   Steer     A   ") + ("Pulse pink left" if running else "Play") + "       " + back
		RECORDS:
			guide.text = Device.pick("↑ ↓   Select      Enter   Play or stop","D-pad   Select      A   Play or stop")+"       "+back
		PHOTO:
			title.text = "Vantry Arcade    •    " + PRINTS[negative]
			detail.text = result
			guide.text = Device.pick("Mouse   Frame     ← →   Filter     Enter   Save postcard","Right stick   Frame     D-pad   Filter     A   Save postcard")+"       "+back

func _pan(turn: Vector2) -> void:
	var camera := player.camera
	camera.rotation.y -= turn.x
	camera.rotation.x = clampf(camera.rotation.x-turn.y,-1.2,1.2)

func _print() -> void:
	printing = true
	# Hide the camera-mounted keys and hands for the exposure itself.
	layer = 180
	title.hide()
	guide.hide()
	detail.hide()
	await RenderingServer.frame_post_draw
	if is_inside_tree() and mode == PHOTO and not get_tree().paused:
		var image := get_viewport().get_texture().get_image()
		var folder := postcard_folder
		var path := folder.path_join("Postcard-%d.png" % int(Time.get_unix_time_from_system()*1000))
		if DirAccess.make_dir_recursive_absolute(folder) == OK and image.save_png(path) == OK:
			result = "Saved to Pictures / Vantry Arcade"
		else:
			result = "Couldn’t save to Pictures / Vantry Arcade"
	title.show()
	guide.show()
	detail.show()
	if mode == PHOTO:
		layer = 178
	printing = false

func handle(event: InputEvent) -> void:
	if mode>=MOTH:
		if event.is_pressed() and (Device.is_escape(event) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B)):
			close()
			return
		var machine := machines[mode-MOTH]
		var pos := Vector2.ZERO
		if event is InputEventMouse:
			pos = machine.pointer(player.camera,event.position)
		if event.is_pressed() and not event.is_echo() and not machine.deck:
			var k: int = event.physical_keycode if event is InputEventKey else 0
			var b: int = event.button_index if event is InputEventJoypadButton else -1
			var m: int = event.button_index if event is InputEventMouseButton else -1
			var dir := Vector2.ZERO
			if k in [KEY_LEFT,KEY_A,KEY_Q] or b in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]: dir.x = -1
			if k in [KEY_RIGHT,KEY_D,KEY_E] or b in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER]: dir.x = 1
			if k in [KEY_UP,KEY_W] or b==JOY_BUTTON_DPAD_UP or m==MOUSE_BUTTON_WHEEL_UP: dir.y = -1
			if k in [KEY_DOWN,KEY_S] or b==JOY_BUTTON_DPAD_DOWN or m==MOUSE_BUTTON_WHEEL_DOWN: dir.y = 1
			if m==MOUSE_BUTTON_LEFT and Rect2(0,0,720,510).has_point(pos):
				controls.tap()
				dir = pos-Vector2(360,255)
			if k in [KEY_ENTER,KEY_SPACE] or b==JOY_BUTTON_A or (k==KEY_UP and machine.get_script()==preload("res://showcase/lily_midway.gd")):
				controls.tap()
			controls.steer(dir)
		machine.handle(event,pos)
		return
	if mode == HUSH:
		if event.is_pressed() and not event.is_echo():
			# One valve per control the game reads: the left hand walks
			# the four moves, the right takes the buttons in H J K L order.
			for action: StringName in HUSH_VALVES:
				if InputMap.has_action(action) and event.is_action_pressed(action):
					organ_key = HUSH_VALVES[action]
					organ_action = action
					organ_strike = 1.
					break
		hush.handle(event)
		return
	if printing: return
	if mode == PHOTO and event is InputEventMouseMotion:
		_pan(event.screen_relative*.002*preload("res://showcase/preferences.gd").gain())
		return
	if not event.is_pressed() or event.is_echo(): return
	if Device.is_escape(event) or Device.is_pad_back(event):
		close()
		return
	var code: int = event.physical_keycode if event is InputEventKey else 0
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var direction := Vector2i.ZERO
	if code in [KEY_W,KEY_UP] or pad == JOY_BUTTON_DPAD_UP: direction = Vector2i.UP
	if code in [KEY_S,KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN: direction = Vector2i.DOWN
	if code in [KEY_A,KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT: direction = Vector2i.LEFT
	if code in [KEY_D,KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT: direction = Vector2i.RIGHT
	var accept := code in [KEY_ENTER,KEY_SPACE,KEY_E] or pad == JOY_BUTTON_A
	controls.steer(direction)
	if accept: controls.tap()
	match mode:
		WYRM:
			if running:
				board.steer(direction)
				if accept: board.pulse()
			elif accept:
				_reset()
				running = true
		RECORDS:
			pick = posmod(pick+direction.y,tracks.size())
			if accept:
				_play_record(pick if pick != current else -1)
		PHOTO:
			if direction.x != 0:
				result = ""
				negative = posmod(negative+direction.x,PRINTS.size())
				paper.material.set_shader_parameter("style",negative)
			if accept and shutter==0.: shutter=.10


func _advance_record() -> void:
	if current >= 0:
		_play_record((current + 1) % tracks.size())
		if mode == RECORDS: _refresh()

func _play_record(index: int) -> void:
	music.stop()
	current = index
	if index >= 0:
		music.stream = load(str(catalog[tracks[index]].path))
		if music.stream == null:
			current = -1
			return
		music.play()
