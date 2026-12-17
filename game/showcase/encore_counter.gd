extends CanvasLayer
## A flip-tile challenge, listening counter and photographic viewfinder.
signal tickets_won(machine: String, amount: int)

const Device := preload("res://showcase/input_device.gd")
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
const Timing := preload("res://scripts/device/wyrm_stack_play.gd")
const Midway := preload("res://showcase/lily_midway.gd")
const WYRM_INKS := [
	Color("#332636"), Color("#fccc90"), Color("#ec8497"), Color("#ffe053"),
	Color("#60dfc9"), Color.WHITE, Color("#4b3843")
]
var tracks: Array
var next_month: Array = []
const Face := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const PRINTS := ["Cel", "Sunday comic", "Midnight noir"]
const WYRM := 0
const RECORDS := 1
const PHOTO := 2
const HUSH := 3
const MOTH := 4
const LIFT := 5
const POSTMAN := 6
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
# These are supplied by the V4 arcade on arrival. A normal arcade has
# neither a network dependency nor a second charge at the play key.
var ticket_balance: Callable
var bonus
var club_wyrm
var club_paper
var club_relevo
var relevo_mode := -1
var ring_mode := -1
var club_lift
var lift_solo := false
var _lift_deck
var club_post
var post_solo := false
var _post_deck
var club_memory
var memory_solo := false
var _memory_deck
var club_orbit
var orbit_solo := false
var _orbit_deck
var club_midway
var midway_mode := -1
var midway_solo := false
var _midway_deck
var paper_mode := -1
var paper_solo := false
var solo_credit = Callable()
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
var _paper_deck
var _shared_board := false
var _club_pad := false
var _showing_round := false
var _last_cells := PackedByteArray()
var _short_change := 0.
var save_error_until := 0
var _stamp := ArcadeStamp.new()
var _turned := false
var _wyrm_tickets := 0
var _hush_paid := 0
var _hush_tickets := 0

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
	# The stamp needs the entire left inset, including on long score cards.
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	guide.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.size = Vector2(58, 28)
	guide.add_child(_stamp)
	# Reflow the pinned pack's first-run warning at viewport resolution.
	# The shell still owns acknowledgement and accessibility settings.
	add_child(notice)
	notice.hide()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.text = ("Before you play\n\nPictures move and flash in this game.\n"
		+ "Reduce flashing is on. Change it in Settings.\nNothing is sent anywhere.")
	var card := strip.duplicate() as StyleBoxFlat
	card.bg_color = Color("211a28")
	card.set_border_width_all(2)
	notice.add_theme_stylebox_override("normal",card)
	notice.add_theme_color_override("font_color",Color("fff2cf"))
	title.add_theme_font_override("font",Face)
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

# A tiny showcard inside the existing control strip. It rides with
# the label, including when a photograph hides the entire strip.
class ArcadeStamp:
	extends Control

	const PAPER := Color("fff1ce")
	const GOLD := Color("ffc66a")
	const MINT := Color("73e4cf")
	const ROSE := Color("ff88a3")
	const INK := Color("181225")
	var picture := ""

	func _ink(x1, y1, x2, y2, tint := MINT, width := 2.0):
		draw_line(Vector2(x1, y1), Vector2(x2, y2), tint, width, true)

	func _dot(x, y, r, tint := GOLD):
		draw_circle(Vector2(x, y), r, tint, true, -1., true)

	func _note(x, y):
		_dot(x, y, 3)
		_ink(x + 2, y, x + 2, y - 10, GOLD)
		_ink(x + 2, y - 10, x + 6, y - 8, GOLD)

	func _jump():
		for n in 9:
			var t := n / 8.
			_dot(4 + 42 * t, 21 - 60 * t * (1 - t), 1.35, MINT)
		_ink(41, 20, 47, 22)
		_ink(47, 22, 48, 16)

	func _draw() -> void:
		_ink(57, 2, 57, 26, Color("906d49"), 1.)
		match picture:
			"wyrm":
				for i in 4:
					draw_rect(Rect2(2 + 7*i, 17 if i < 2 else 10, 7, 7), MINT)
				draw_rect(Rect2(26, 9, 10, 10), PAPER)
				_dot(33, 12, 1.6, INK)
				_dot(46, 14, 4)
			"record":
				_dot(15, 14, 12, MINT)
				_dot(15, 14, 10, INK)
				_dot(15, 14, 5)
				_dot(15, 14, 1.5, INK)
				_note(38, 20)
			"photo":
				draw_rect(Rect2(9, 7, 33, 18), MINT)
				draw_rect(Rect2(17, 3, 13, 5), MINT)
				_dot(25, 16, 7, INK)
				_dot(25, 16, 4, PAPER)
				_ink(41, 5, 45, 1, GOLD)
				_ink(45, 9, 51, 9, GOLD)
			"organ":
				for i in 5:
					draw_rect(Rect2(4 + 9*i, 4, 8, 20), GOLD if i == 1 else PAPER)
					if i in [1, 2, 4]:
						draw_rect(Rect2(1 + 9*i, 4, 5, 12), INK)
			"maze":
				_dot(6, 6, 4, PAPER)
				_ink(6, 12, 6, 22)
				_ink(6, 22, 21, 22)
				_ink(21, 22, 21, 9)
				_ink(21, 9, 32, 9)
				_dot(43, 9, 7)
				_dot(43, 9, 4, INK)
				_dot(43, 9, 2)
			"puzzle":
				draw_colored_polygon(PackedVector2Array([
					Vector2(5, 23), Vector2(5, 4), Vector2(27, 23)]), MINT)
				draw_colored_polygon(PackedVector2Array([
					Vector2(20, 4), Vector2(42, 4), Vector2(42, 23)]), GOLD)
			"pairs":
				for x in [4, 30]:
					draw_rect(Rect2(x, 3, 16, 22), PAPER)
					_dot(x + 8, 14, 6, INK)
					_dot(x + 8, 14, 3)
			"lift":
				draw_rect(Rect2(4, 3, 21, 22), MINT, false, 2.)
				_dot(14, 10, 3, PAPER)
				_ink(14, 15, 14, 22, PAPER, 6.)
				_ink(39, 25, 39, 4, GOLD)
				_ink(32, 11, 39, 4, GOLD)
				_ink(39, 4, 46, 11, GOLD)
			"mail":
				draw_rect(Rect2(6, 2, 36, 18), PAPER)
				_ink(6, 2, 24, 14, INK)
				_ink(24, 14, 42, 2, INK)
				_ink(2, 25, 46, 25, GOLD, 3.)
			"tram":
				draw_rect(Rect2(14, 2, 24, 16), GOLD)
				for x in [17, 25, 33]:
					draw_rect(Rect2(x, 5, 4, 6), INK)
				_dot(19, 19, 3, PAPER)
				_dot(33, 19, 3, PAPER)
				_ink(9, 25, 43, 25, MINT, 3.)
			"lights":
				for i in 9:
					var tint := GOLD if i % 3 == 1 or i / 3 == 1 else MINT
					draw_rect(Rect2(13 + i%3 * 9, 1 + i/3 * 9, 7, 7), tint)
				_dot(25.5, 13.5, 2, INK)
			"pinball":
				_ink(4, 15, 19, 24, MINT, 5.)
				_ink(48, 15, 33, 24, MINT, 5.)
				_dot(37, 14, 4, PAPER)
				_ink(30, 12, 20, 2, GOLD)
				_ink(20, 2, 20, 9, GOLD)
				_ink(20, 2, 27, 2, GOLD)
			"jump":
				_jump()
				draw_rect(Rect2(18, 15, 14, 10), ROSE)
				_ink(18, 16, 32, 16, GOLD)
				_note(46, 11)
			"mask":
				_dot(25, 14, 13, MINT)
				_ink(16, 9, 23, 12, INK, 4.)
				_ink(34, 9, 27, 12, INK, 4.)
				_ink(21, 20, 29, 20, INK, 3.)
				for side in [-1, 1]:
					_ink(25 + 15*side, 14, 25 + 24*side, 8, GOLD)
			"rings":
				for i in 5:
					_dot(4 + i*5, 20 - i*3, 1.5, MINT)
				_ink(37, 5, 37, 25, PAPER, 4.)
				_ink(27, 25, 47, 25, PAPER)
				draw_set_transform(Vector2(37, 12), 0., Vector2(1., .45))
				draw_arc(Vector2.ZERO, 11, 0., TAU, 28, GOLD, 3., true)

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
		# The Midway's proscenium sits above the other upright marquees.
		# Keep its full title in frame and the two pedals above the guide.
		var centre := 1.277
		if mode == relevo_mode:
			centre = 1.3 if machine.zoom else 1.287
			var margin := .263 if machine.zoom else .496
			var wide := .44 if machine.zoom else .552
			distance = maxf(margin, wide * size.y / size.x) / tan(deg_to_rad(camera.fov * .5)) + .025
		if machine.get_script() == Midway:
			centre = 1.302
			distance = maxf(.381, .522 * size.y / size.x) / tan(deg_to_rad(camera.fov * .5))
		camera.global_transform = machine.box.global_transform * Transform3D(Basis.IDENTITY,Vector3(0,centre,.295+distance))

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

func paper_slot() -> int:
	return paper_mode


func midway_slot() -> int:
	return midway_mode


func bind_club(club, target: int) -> void:
	club_lift = club.lift if club and club.lift_enabled else null
	club_post = club.post_sort if club and club.post_enabled else null
	club_memory = club.memory if club and club.memory_enabled else null
	club_orbit = club.orbit if club and club.orbit_enabled else null
	club_relevo = club.relevo if club else null
	club_paper = club.paper if club else null
	club_midway = club.midway if club else null
	club_wyrm = club.wyrm if club else null
	var link = club_game(mode if mode >= 0 else target)
	if not link:
		return
	link.at_glass = mode >= 0
	if mode < 0:
		link.facing = true
	elif mode == LIFT:
		link.facing = not lift_solo
	elif mode == POSTMAN:
		link.facing = not post_solo
	elif mode == MOTH:
		link.facing = not memory_solo
	elif mode == WYRM:
		link.facing = not running and board.over.is_empty()
	elif mode == relevo_mode:
		link.facing = machines[mode - MOTH].phase == Penny.READY
	elif mode == paper_mode:
		link.facing = not paper_solo
	elif mode == ring_mode:
		link.facing = not orbit_solo
	else:
		link.facing = not midway_solo


func club_game(which: int):
	if which == LIFT:
		return club_lift
	if which == POSTMAN:
		return club_post
	if which == MOTH:
		return club_memory
	if which >= MOTH and which == relevo_mode:
		return club_relevo
	if which == WYRM:
		return club_wyrm
	if which >= MOTH and which == paper_mode:
		return club_paper
	if which >= MOTH and which == midway_mode:
		return club_midway
	if which >= MOTH and which == ring_mode:
		return club_orbit
	return null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		var link = club_game(mode)
		if mode >= MOTH and mode == ring_mode and _orbit_deck and not orbit_solo:
			_orbit_deck.blur(link, machines[mode - MOTH])
		elif link and link.active():
			link.leave()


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
		var cabinet := machines[mode - MOTH]
		if not cabinet.local_prize.is_connected(_pay_cabinet):
			cabinet.local_prize.connect(_pay_cabinet)
		cabinet.reset(true)
		if mode == LIFT:
			lift_solo = not club_lift
			if club_lift:
				_lift_deck = club_lift.deck
				_lift_deck.step_up(Device.is_pad())
		elif mode == POSTMAN:
			post_solo = not club_post
			if club_post:
				_post_deck = club_post.deck
				_post_deck.step_up(Device.is_pad())
		elif mode == MOTH:
			memory_solo = not club_memory
			if club_memory:
				_memory_deck = club_memory.deck
				_memory_deck.step_up(Device.is_pad())
		elif mode == paper_mode:
			paper_solo = not club_paper
			if club_paper:
				_paper_deck = club_paper.deck
				_paper_deck.step_up(Device.is_pad())
		elif mode == ring_mode:
			orbit_solo = not club_orbit
			if club_orbit:
				_orbit_deck = club_orbit.deck
				_orbit_deck.step_up(Device.is_pad())
		elif mode == midway_mode:
			midway_solo = not club_midway
			if club_midway:
				_midway_deck = club_midway.deck
				_midway_deck.step_up(Device.is_pad())
	result = ""
	if mode == HUSH:
		music.stream_paused = music.playing
		hush.relay_enabled = relevo_mode >= MOTH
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
		_club_pad = Device.is_pad()
		_reset()
	_refresh()
	_layout()
	controls.engage()
	show()

func close() -> void:
	if mode < 0: return
	if bonus:
		bonus.clear()
	var link = club_game(mode)
	if link and link.active():
		link.leave()
	if mode == LIFT:
		if _lift_deck:
			_lift_deck.detach(machines[LIFT - MOTH])
			_lift_deck.clear()
		lift_solo = false
	elif mode == POSTMAN:
		if _post_deck:
			_post_deck.detach(machines[POSTMAN - MOTH])
			_post_deck.clear()
		post_solo = false
	elif mode == MOTH:
		if _memory_deck:
			_memory_deck.detach(machines[0])
			_memory_deck.clear()
		memory_solo = false
	elif mode == paper_mode:
		if _paper_deck:
			_paper_deck.clear()
		paper_solo = false
	elif mode == midway_mode:
		if _midway_deck:
			_midway_deck.clear()
		midway_solo = false
	elif mode == ring_mode:
		if _orbit_deck:
			_orbit_deck.clear()
		orbit_solo = false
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
	if mode == WYRM:
		running = false
	mode = -1
	solo_credit = Callable()
	save_error_until = 0
	_short_change = 0.
	_shared_board = false
	_last_cells.clear()
	player.camera.fov = home_fov
	player.camera.transform = camera_home
	player.set_physics_process(true)
	hide()

# V4 saves on the signal. Print only what reached the book.
func _award(machine: String, amount: int) -> int:
	if amount <= 0: return 0
	var before := int(ticket_balance.call()) if ticket_balance.is_valid() else -1
	tickets_won.emit(machine, amount)
	return amount if before < 0 else int(ticket_balance.call()) - before

func _pay_cabinet(source: Control, machine: String, amount: int) -> void:
	if mode >= MOTH and machines[mode - MOTH] == source:
		machines[mode - MOTH].earned_tickets = _award(machine, amount)

func _settle_hush() -> void:
	# The pack keeps a paused game alive between visits. Pay only the
	# local body when the whole match has ended, once per match host.
	if not is_instance_valid(hush.shell) or hush.shell.get("state") != "ended":
		return
	var match_node = hush.shell.get("game")
	if not is_instance_valid(match_node) or _hush_paid == match_node.host.get_instance_id():
		return
	_hush_paid = match_node.host.get_instance_id()
	var bodies: Dictionary = match_node.host.snapshot().get("bodies", {})
	var row: Dictionary = bodies.get(match_node.player_seat.body_id, {})
	var amount := Penny.ticket_tier(int(row.get("true_strikes", 0)), 1, 3, 6)
	_hush_tickets = _award("Hushbreakers", amount)

func _receipt(amount: int) -> String:
	if amount < 1:
		return ""
	return ("You won 1 ticket" if amount == 1 else "You won %d tickets" % amount) + "   ·   "


func _reset() -> void:
	_turned = false
	_wyrm_tickets = 0
	_last_cells.clear()
	board.reset(1929)
	step = 0.
	drift = 0.
	score = 0
	running = false
	_paint()

func _paint() -> void:
	paint_board(board,dots)

static func paint_board(game: RefCounted, image: Image) -> void:
	image.fill(WYRM_INKS[0])
	for y in Board.ROWS:
		for x in Board.COLS:
			var cell := Vector2i(x,y)
			if x <= Board.WELL_LAST: image.set_pixelv(cell,WYRM_INKS[6])
			if game.solid(cell): image.set_pixelv(cell, WYRM_INKS[1])
	for v in game.piece: image.set_pixelv(v,WYRM_INKS[2])
	for v in game.wyrm: image.set_pixelv(v,WYRM_INKS[4])
	image.set_pixelv(game.wyrm[0],WYRM_INKS[5])
	if game.inside(game.pellet): image.set_pixelv(game.pellet,WYRM_INKS[3])

# A shared round paints only the host's cells into the existing 32 × 12
# mechanical display. Keep board and its local best exclusively for solo.
func _display_club_board() -> void:
	if not club_wyrm or not club_wyrm.active():
		if _shared_board:
			_shared_board = false
			_last_cells.clear()
			_reset()
		return
	_shared_board = true
	_paint_club_tiles(club_wyrm.cells)


func show_from_aisle() -> bool:
	if (
		club_wyrm and not _shared_board and not club_wyrm.active() and not running
		and mode in [-1, WYRM] and club_wyrm.window.size() == Board.COLS * Board.ROWS
	):
		_showing_round = true
		_paint_club_tiles(club_wyrm.window)
		return true
	if _showing_round:
		_showing_round = false
		_last_cells.clear()
		if mode == WYRM and not _shared_board:
			_paint()
	return false


func _paint_club_tiles(cells: PackedByteArray) -> void:
	if cells.size() != Board.COLS * Board.ROWS or cells == _last_cells:
		return
	_last_cells = cells.duplicate()
	for y in Board.ROWS:
		for x in Board.COLS:
			var tile := cells[y * Board.COLS + x]
			if tile == 0:
				tile = 6 if x <= Board.WELL_LAST else 0
			dots.set_pixel(x, y, WYRM_INKS[tile])


func _keys(key: String, pad: String) -> String:
	return pad if _club_pad else key


func _club_guide(back: String) -> void:
	var link = club_wyrm
	var stage: int = link.phase
	var role: int = link.role
	var exit_key := _keys("F10", "Y") if role == 3 else _keys("F9", "X")
	var action := ""
	var line := "Joining…"
	var hint := ""
	if stage == 1:
		var waiting := "Watching" if role == 3 else "Waiting for a partner"
		line = waiting + "   ·   " + link.lobby()
		hint = "Score 5 as a team. Slam pink left once."
	elif stage in [2, 3]:
		var part := "Watching"
		if role == link.slammer() and link.team > 2:
			part = "You slam pink"
			action = _keys("Space   Slam left", "A   Slam left")
		elif role == link.stacker() and link.team > 2:
			part = "You move pink"
			action = _keys("↑ ↓   Move pink", "D-pad ↑ ↓   Move pink")
		elif link.team == 4 and role in [1, 2]:
			part = "You steer up and down" if role == 1 else "You steer left and right"
			action = "↑ ↓   Steer" if role == 1 else "← →   Steer"
		elif role == 1:
			part = "You steer"
			action = _keys("Arrows or WASD   Steer", "D-pad   Steer")
		elif role == 2:
			part = "You move the pink blocks"
			action = _keys("↑ ↓   Move pink    Space   Slam", "D-pad ↑ ↓   Move pink    A   Slam")
		if stage == 2:
			line = "%s    ·    Start in %d" % [part, link.seconds]
			hint = "Score 5 as a team. Slam pink left once."
		else:
			line = "%s    ·    %d / 5    ·    %ds" % [part, link.score, link.seconds]
			var slam := "Slam done!" if link.slams else "Slam pink once"
			hint = "%s    ·    %d watching" % [slam, link.audience]
			if role != 3 and not link.cells.has(2):
				hint = "Eat gold to get more pink blocks" if role == 1 else "Gold brings more pink blocks"
	elif stage >= 4:
		line = ["You win!", "Wyrm crashed", "Stack full", "Game over"][stage - 4]
		if link.paid and role != 3:
			line += "    ·    +1¢ in the club"
		var points := "1 point" if link.score == 1 else "%d points" % link.score
		var slams := "1 slam" if link.slams == 1 else "%d slams" % link.slams
		hint = points + "    ·    " + slams
	detail.text = line + "\n" + hint
	if action:
		action += "     ·     "
	guide.text = action + exit_key + "   Leave round     ·     " + back


func _club_key(code: int, pad: int, direction: Vector2i, accept: bool) -> bool:
	if club_wyrm.pick(code, pad):
		return true
	var pair := code == KEY_F9 or pad == JOY_BUTTON_X
	var watch := code == KEY_F10 or pad == JOY_BUTTON_Y
	if pair or watch:
		_short_change = 0.
		controls.tap()
		if club_wyrm.active():
			club_wyrm.leave()
		else:
			club_wyrm.join(watch)
		_display_club_board()
		return true
	if not club_wyrm.active():
		return false
	# Neither spectator inputs nor the other player's controls should
	# depress a key on this player's cabinet or start a local game.
	if club_wyrm.phase == 3:
		var kind = club_wyrm.act(direction, accept)
		if kind == club_wyrm.PULSE:
			controls.tap()
		elif kind:
			controls.steer(direction)
	return true


# A dropped club still owes the mechanism one reset. While the player
# remains seated keep that deck alive to offer a paid local credit.
func _present_guest(slot: int, link, previous, delta: float):
	var deck = link.deck if link else previous
	if deck:
		deck.update(link, machines[slot - MOTH], mode == slot, delta)
	return deck if link or mode == slot else null


func _process(delta: float) -> void:
	if not lift_solo and machines.size() > LIFT - MOTH and (_lift_deck or club_lift):
		_lift_deck = _present_guest(LIFT, club_lift, _lift_deck, delta)
	if not post_solo and machines.size() > POSTMAN - MOTH and (_post_deck or club_post):
		_post_deck = _present_guest(POSTMAN, club_post, _post_deck, delta)
	if not memory_solo and not machines.is_empty() and (_memory_deck or club_memory):
		_memory_deck = _present_guest(MOTH, club_memory, _memory_deck, delta)
	if paper_mode >= MOTH and not paper_solo:
		_paper_deck = _present_guest(paper_mode, club_paper, _paper_deck, delta)
	if ring_mode >= MOTH and not orbit_solo:
		_orbit_deck = _present_guest(ring_mode, club_orbit, _orbit_deck, delta)
	if midway_mode >= MOTH and not midway_solo:
		_midway_deck = _present_guest(midway_mode, club_midway, _midway_deck, delta)
	if mode < 0: return
	if mode == HUSH:
		hush.advance(delta)
		_settle_hush()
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
	if bonus and mode in [PHOTO, RECORDS]:
		bonus.tick(delta)
	if mode == WYRM and not running:
		_short_change = maxf(0., _short_change - delta)
		_display_club_board()
	if mode == WYRM and running:
		step += delta
		drift += delta
		if step >= Timing.STEP or drift >= Timing.DRIFT or not board.events.is_empty():
			if step >= Timing.STEP:
				step = fmod(step,Timing.STEP)
				board.step()
				_turned = _turned or board.heading != Vector2i.RIGHT
			if drift >= Timing.DRIFT:
				drift = fmod(drift,Timing.DRIFT)
				board.drift()
			for action in board.events:
				if action in ["eat","carve","clear"]: score += 3 if action == "clear" else 1
			best = maxi(score,best)
			board.events.clear()
			if not board.over.is_empty():
				running = false
				if _turned:
					_wyrm_tickets = _award("Wyrm Stack", Penny.ticket_tier(score, 2, 5, 10))
			_paint()
	_refresh()

func _picture() -> String:
	if mode == MOTH and not memory_solo and _memory_deck:
		return "pairs"
	if mode < MOTH:
		return "" if mode < 0 else ["wyrm", "record", "photo", "organ"][mode]
	if mode in [relevo_mode, ring_mode]:
		return "mask" if mode == relevo_mode else "rings"
	var machine := machines[mode - MOTH]
	if machine.deck:
		return "pinball"
	if machine.get_script() == Midway:
		return "jump"
	if machine.get_script() == preload("res://showcase/guest_cabinet.gd"):
		return "tram" if machine.get("track") else "lights"
	return ["maze", "puzzle", "pairs", "lift", "mail"][machine.choice]


func _fit_guide() -> void:
	var size := get_viewport().get_visible_rect().size
	var unit := minf(size.x/960.,size.y/540.)
	var strip := guide.get_theme_stylebox("normal") as StyleBoxFlat
	strip.content_margin_left = roundf(73. * unit)
	strip.content_margin_right = roundf(11. * unit)
	strip.content_margin_top = roundf(5. * unit)
	strip.content_margin_bottom = strip.content_margin_top
	# Size with the actual face, including extra players and the longest pad prompts.
	var font := guide.get_theme_font("font")
	var points := maxi(1, roundi(17. * unit))
	var room := size.x - 110. * unit
	var wide := font.get_string_size(guide.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	if wide > room and room > 0.:
		points = maxi(1, floori(points * room / wide))
	guide.add_theme_font_size_override("font_size",points)
	guide.reset_size()
	var top := size.y*.012 if mode==HUSH else size.y*.988-guide.size.y
	guide.position=Vector2((size.x-guide.size.x)*.5,top).round()
	var scale := minf(unit, guide.size.y / 31.)
	_stamp.scale = Vector2.ONE * scale
	_stamp.position = Vector2(8. * unit, (guide.size.y - 28. * scale) * .5).round()
	var picture := _picture()
	if picture != _stamp.picture:
		_stamp.picture = picture
		_stamp.queue_redraw()

func _refresh() -> void:
	var old := guide.text
	_refresh_text()
	if save_error_until > Time.get_ticks_msec() and solo_credit.is_valid():
		var message := "Couldn’t save. No charge. Try again."
		if mode == WYRM:
			detail.text = message
		else:
			guide.text = message + "    ·    " + _keys("Esc   Back", "B   Back")
	if old != guide.text or (mode == MOTH and _stamp.picture != _picture()):
		_fit_guide()

func _refresh_text() -> void:
	if mode != HUSH: notice.hide()
	if mode == LIFT and not lift_solo and _lift_deck:
		guide.text = _lift_deck.guide(club_lift, solo_credit.is_valid())
		return
	if mode == POSTMAN and not post_solo and _post_deck:
		guide.text = _post_deck.guide(club_post, solo_credit.is_valid())
		return
	if mode == MOTH and not memory_solo and _memory_deck:
		guide.text = _memory_deck.guide(club_memory, solo_credit.is_valid())
		return
	if mode == paper_mode and not paper_solo and _paper_deck:
		guide.text = _paper_deck.guide(club_paper, solo_credit.is_valid())
		return
	if mode == ring_mode and not orbit_solo and _orbit_deck:
		guide.text = _orbit_deck.guide(club_orbit, solo_credit.is_valid())
		return
	if mode == midway_mode and not midway_solo and _midway_deck:
		guide.text = _midway_deck.guide(club_midway, solo_credit.is_valid())
		return
	if mode>=MOTH:
		var cabinet := machines[mode - MOTH]
		var award := cabinet.earned_tickets if cabinet.phase == Penny.BELL else 0
		guide.text = _receipt(award) + cabinet.hint()
		return
	var back := Device.pick("Esc   Back","B   Back")
	match mode:
		HUSH:
			title.text = ""
			detail.text = result
			# The cabinet pack owns its warning, title menu and in-game pause.
			# Only advertise moves after the visitor has made those choices.
			var state := str(hush.shell.get("state")) if is_instance_valid(hush.shell) else ""
			notice.visible = state == "notice"
			var award := _hush_tickets if state == "ended" else 0
			guide.text = _receipt(award) + hush.guide_for(state, Device.is_pad())
		WYRM:
			title.text = ""
			if club_wyrm:
				back = _keys("Esc   Back", "B   Back")
			if _shared_board:
				_club_guide(back)
				return
			detail.text = "Get 5 points!\nEat gold or pink   +1   ·   Fill a column   +3"
			if running: detail.text = "Best %d\nEat gold or pink   +1   ·   Fill a column   +3" % best
			if not board.over.is_empty():
				detail.text = "You beat Vantry!" if score >= 5 else "Try again!"
				detail.text += "    ·    Best %d" % best
			detail.text = "%d / 5    •    "%score+detail.text
			var move := Device.pick("Arrows or WASD   Steer    ·    Space", "D-pad   Steer    ·    A")
			guide.text = move + ("   Slam pink left" if running else "   Play") + "    ·    " + back
			if not running and (club_wyrm or solo_credit.is_valid()):
				var price := " 1¢" if solo_credit.is_valid() else ""
				var solo := _keys("Space   Solo", "A   Solo") + price
				guide.text = solo + "     ·     " + back
				if club_wyrm:
					var other: String = club_wyrm.billing(_club_pad) + _keys("    F10   Watch", "    Y   Watch")
					if club_wyrm.display:
						detail.text = club_wyrm.display
						if club_wyrm.display == "Partner wanted":
							detail.text = "Join %d/%d" % [club_wyrm.filled, club_wyrm.team]
						else:
							other = _keys("F10   Watch free", "Y   Watch free")
					guide.text = solo + "     ·     " + other + "     ·     " + back
					if club_wyrm.note:
						detail.text = club_wyrm.note
				if _short_change > 0.:
					detail.text = "You need 1¢ to play alone"
			if _wyrm_tickets > 0:
				guide.text = _receipt(_wyrm_tickets) + guide.text
		RECORDS:
			guide.text = Device.pick(
				"↑ ↓   Pick a song   ·   Enter   Play or stop",
				"D-pad   Pick a song   ·   A   Play or stop") + "   ·   " + back
		PHOTO:
			title.text = "Vantry Arcade    •    " + PRINTS[negative]
			detail.text = result
			guide.text = Device.pick(
				"Mouse   Aim   ·   ← →   Pick a look   ·   Enter   Save photo",
				"Right stick   Aim   ·   D-pad   Pick a look   ·   A   Save photo") + "   ·   " + back
	if bonus and mode in [PHOTO, RECORDS]:
		guide.text = bonus.guide(guide.text, Device.is_pad())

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
		if mode == relevo_mode:
			machine.handle(event, Vector2.ZERO)
			return
		var pos := Vector2.ZERO
		if event is InputEventMouse:
			pos = machine.pointer(player.camera,event.position)
		if mode == LIFT and not lift_solo and _lift_deck:
			_lift_deck.handle(self, machine, event, pos)
			return
		if mode == POSTMAN and not post_solo and _post_deck:
			_post_deck.handle(self, machine, event, pos)
			return
		if mode == MOTH and not memory_solo and _memory_deck:
			_memory_deck.handle(self, machine, event, pos)
			return
		if mode == ring_mode:
			if not orbit_solo and _orbit_deck:
				_orbit_deck.handle(self, machine, event, pos)
			else:
				machine.handle(event, pos)
			return
		if mode == paper_mode and not paper_solo and _paper_deck:
			_paper_deck.handle(self, machine, event, pos)
			return
		if mode == midway_mode and not midway_solo and _midway_deck:
			_midway_deck.handle(self, machine, event, pos)
			return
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
			if k in [KEY_ENTER,KEY_SPACE] or b==JOY_BUTTON_A or (k==KEY_UP and machine.get_script()==Midway):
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
	if bonus and mode in [PHOTO, RECORDS] and bonus.handle(code, pad, accept):
		return
	if mode == WYRM and not running:
		_club_pad = pad >= 0
		# Never charge a solo credit for a pulse while a lost line is
		# still being shown on the mechanical plate.
		if _shared_board and (not club_wyrm or not club_wyrm.active()):
			_display_club_board()
			return
		if club_wyrm and _club_key(code, pad, direction, accept):
			return
		if accept and solo_credit.is_valid() and not solo_credit.call():
			_short_change = 2.
			return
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


func restock(sides: Array) -> void:
	if current >= 0:
		next_month = sides
	else:
		tracks = sides
		next_month = []
		if mode == RECORDS:
			_refresh()


func _advance_record() -> void:
	if next_month:
		current = -1
		restock(next_month)
		_play_record(0)
		if mode == RECORDS:
			_refresh()
	elif current >= 0:
		_play_record((current + 1) % tracks.size())
		if mode == RECORDS: _refresh()

func _play_record(index: int) -> void:
	music.stop()
	current = index
	if index < 0 and next_month:
		restock(next_month)
	if index >= 0:
		music.stream = load(str(catalog[tracks[index]].path))
		if music.stream == null:
			current = -1
			return
		music.play()
