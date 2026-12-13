extends Node
## Two exhibition matches. No input actions, score, settings file or bank
## are shared with the playable games.
const Hush := preload("res://showcase/hushbreakers.gd")
const Counter := preload("res://showcase/encore_counter.gd")
const Idle := preload("res://showcase/vantry_idle.gd")
var pilot := Idle.new()
var pixels := Image.create(32,12,false,Image.FORMAT_RGB8)
var tiles: ImageTexture
var cabinet: Counter
var view: SubViewport
var exhibition: Node
var elapsed := 0.
var round_no := 0

func setup(counter: Counter, screens: Dictionary) -> void:
	cabinet = counter
	pilot.board.reset(1929)
	tiles = ImageTexture.create_from_image(pixels)
	_step()
	_glass(screens[Counter.WYRM], tiles, true)
	if not Hush.mount(): return
	view = Hush.make_view()
	add_child(view)
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_glass(screens[Counter.HUSH], view.get_texture(), false)
	_new_round()

func _glass(part: MeshInstance3D, picture: Texture2D, wyrm: bool) -> void:
	var screen := ShaderMaterial.new()
	screen.shader = preload("res://showcase/cabinet_screen.gdshader")
	screen.set_shader_parameter("picture",picture)
	screen.set_shader_parameter("height",.27 if wyrm else .42)
	screen.set_shader_parameter("flip_tiles",wyrm)
	part.material_override = screen
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _step() -> void:
	pilot.advance_board()
	Counter.paint_board(pilot.board,pixels)
	tiles.update(pixels)

func _new_round() -> void:
	if exhibition:
		exhibition.free()
	round_no += 1
	# Same canvas width as the interactive shell. Keep its static camera
	# scale in sync even when the shell has not yet been opened.
	var camera_script = load("res://view/room_camera.gd")
	camera_script.held_width = Hush.CANVAS.x
	exhibition = load("res://main.tscn").instantiate()
	exhibition.asks_next = false
	exhibition.settings = load("res://settings.gd").new()
	exhibition.settings.volume = 0
	exhibition.settings.reduce_flashing = true
	# Seat zero must exist during construction, before the match creates
	# its navigation map. Give that seat to the native bot before tick one.
	var seat = load("res://host/seat.gd").new()
	exhibition.player_seat = seat
	view.add_child(exhibition)
	var bot = load("res://bots/bot_seat.gd").new(exhibition.host,exhibition.nav,"vantry-%d" % round_no)
	bot.crew = seat.crew
	bot.body_id = seat.body_id
	bot.seat_id = seat.seat_id
	exhibition.host._seats[seat.seat_id] = bot
	exhibition.player_seat = bot
	exhibition.sound_view.process_mode = Node.PROCESS_MODE_DISABLED

func _process(delta: float) -> void:
	if cabinet.mode != Counter.WYRM:
		elapsed += delta
		if elapsed >= .22:
			elapsed = fmod(elapsed,.22)
			_step()
	if not exhibition: return
	var occupied := cabinet.mode == Counter.HUSH
	if exhibition.held != occupied:
		exhibition.hold(occupied)
	if not occupied and exhibition.end_screen.offers_next():
		_new_round()
