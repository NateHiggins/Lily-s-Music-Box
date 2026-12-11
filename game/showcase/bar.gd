extends Node
## The detached showcase world ends here. It never advances the campaign finale.
signal replay_requested

const Session := preload("res://scripts/characters/harukiya_show_session.gd")
const Walk := preload("res://scripts/characters/harukiya_show_walk.gd")
const Audience := preload("res://scripts/characters/harukiya_show_audience.gd")
const FilmTitle := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BodyFont := preload("res://assets/fonts/oldstandardtt/OldStandard-Regular.ttf")
const FILM := "res://showcase/pull_up_a_chair.ogv"
const CONTACT_FILE := "employment-contact.txt"
const GUESTS := ["juno_kells", "omar_bell", "evelyn_marsh", "cam_ortiz", "peter_wren"]
const ORDER := ["adela_voss", "stacy", "lily"]
const PLACES := {"adela_voss": 6, "stacy": 5, "lily": 12}

enum Act { WAITING, HOUSE, APPROACH, DOWNBEAT, FILM, CREDITS }
var act := Act.WAITING
var world: OrisonV2RuntimeRoot
var player: PlayerController
var room: OrisonV2BarRegion
var cast: Node3D
var session: Session
var actors := {}
var legs := {}
var house_walks := {}
var walking: Walk
var performer := 0
var elapsed := 0.0
var paused_film := false
var dissolve: Tween
var screen: CanvasLayer
var background: ColorRect
var frame: AspectRatioContainer
var film: VideoStreamPlayer
var card: CenterContainer
var clock_label: Label
var prior_disable_3d := false
var saved_buses := {}
var has_screen := false


func start(runtime: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	if act != Act.WAITING:
		return
	world = runtime
	player = viewer
	room = world.bar_region
	act = Act.HOUSE
	print("SHOWCASE BAR START")
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(world.player_avatar):
		world.player_avatar.hide()
	_build_screen()
	if not is_instance_valid(room) or not is_instance_valid(world.harukiya_counter):
		_begin_film("venue unavailable")
		return
	var aisle := room.destination.get_node_or_null("Navigation/main_aisle_c") as Node3D if is_instance_valid(room.destination) else null
	if aisle == null:
		_begin_film("venue aisle unavailable")
		return
	player.global_position = aisle.global_position
	player.camera.make_current()
	player.camera.fov = 54.0
	player.camera.cull_mask |= (1 << 14) | (1 << 15) | (1 << 17)
	_house_camera(0.0)
	if is_instance_valid(world.finale):
		world.finale._light(room)
	_seat_guests()
	cast = world.harukiya_counter.get("cast") as Node3D
	if not _prepare_cast():
		_begin_film("venue cast or wardrobe unavailable")


func _seat_guests() -> void:
	var guests := 0
	for id: String in GUESTS:
		var owner: Node3D = world.resident_routes.get(id)
		if not is_instance_valid(owner) or not is_instance_valid(owner.get("actor")):
			continue
		var route: RefCounted = owner.get("_bar_route")
		if route == null:
			continue
		if route.visit == null:
			route.bind_actor()
		var approach := int(route._approach_id)
		if approach < 0 or route.visit == null:
			continue
		owner.force_destination = "harukiya_bar"
		owner._sample = 0.0
		if str(route.visit.phase()) != "occupied":
			owner.current_id = approach
			owner.path.clear()
			owner.planned_id = -1
			owner._set_outside(false)
			owner.actor.global_position = owner.graph.get_point_position(approach)
		owner.actor.show()
		owner.set_physics_process(true)
		guests += 1
	print("SHOWCASE BAR PATRONS ", guests)


func _prepare_cast() -> bool:
	if not is_instance_valid(cast) or not cast.ready_ok or not is_instance_valid(cast.stage_show):
		return false
	# The roof clock may point to any hour the visitor chose. Borrow the
	# venue's attendance override for this detached presentation only.
	cast.finale = true
	cast.refresh_presence()
	cast.set_process(false)
	cast.stage_show.shutdown()
	if is_instance_valid(cast.rehearsal):
		cast.rehearsal.shutdown()
	actors = cast.actors.duplicate()
	actors.merge(cast.performers)
	for id: String in ORDER:
		var actor: Node3D = actors.get(id)
		if not is_instance_valid(actor):
			return false
		actor.set_storey_held(false)
		actor.set_active(true)
		if id != "adela_voss":
			var clothes: Array = cast._rules.parts_for(id, "occasion", {}, "1929-06-14").parts
			if not actor.wear(clothes) or not actor.set_makeup("stage"):
				push_warning("SHOWCASE BAR stage look refused for %s: %s" % [id, actor.last_refusal])
				return false
	session = Session.new()
	cast.add_child(session)
	if not session.prepare(room, actors):
		push_warning("SHOWCASE BAR native session could not bind the trio and their instruments")
		return false
	for id: String in ORDER:
		var path := session.route(id).slice(int(PLACES[id]) - 1)
		if path.size() < 3:
			push_warning("SHOWCASE BAR stage approach missing for " + id)
			return false
		var person: Node3D = actors[id]
		person.global_position = path[0]
		var facing := path[1] - path[0]
		person.global_rotation.y = atan2(facing.x, facing.z)
		var entrance := Walk.new()
		if not entrance.begin(person, path.slice(1, 2)):
			return false
		house_walks[id] = entrance
		legs[id] = path.slice(2)
	# The movie owns the only audible copy, starting on the live downbeat.
	session._transport._player.volume_db = -80.0
	print("SHOWCASE BAR CAST READY")
	return true


func _house_camera(weight: float) -> void:
	# Approach camera two from the film's east-aisle master. The gallery
	# columns, counter patrons and low pendant shades stay behind this axis.
	var at := Vector3(1.48, -1.02, 31.90).lerp(Vector3(1.50, -1.25, 33.10), weight)
	var aim := Vector3(-.22, -1.42, 34.85).lerp(Vector3(-1.60, -1.35, 35.60), weight)
	player.camera.global_position = room.to_global(at)
	player.camera.look_at(room.to_global(aim), Vector3.UP)


func _physics_process(delta: float) -> void:
	match act:
		Act.HOUSE:
			elapsed += delta
			for index in ORDER.size():
				var id: String = ORDER[index]
				if elapsed < index * .4 or not house_walks.has(id):
					continue
				var entrance: Walk = house_walks[id]
				entrance.advance(delta)
				if entrance.arrived:
					entrance.release()
					house_walks.erase(id)
			if elapsed >= 2.75 and house_walks.is_empty():
				_next_leg()
			elif elapsed >= 8.0:
				_begin_film("the cast did not clear the stage aisle")
		Act.APPROACH:
			elapsed += delta
			_house_camera(smoothstep(0.0, 1.0, (float(performer) + minf(elapsed / 3.0, 1.0)) / 3.0))
			walking.advance(delta)
			if walking.arrived:
				walking.release()
				walking = null
				performer += 1
				_next_leg()
			elif elapsed >= 8.0:
				_begin_film("stage approach blocked by " + walking.blocked_by)
		Act.DOWNBEAT:
			elapsed += delta
			if session._performing:
				_begin_film()
			elif elapsed >= 3.0:
				_begin_film("stage transfer timed out")


func _next_leg() -> void:
	elapsed = 0.0
	if performer == ORDER.size():
		session.set_listeners(Audience.collect(world))
		if not session.start():
			_begin_film("instrument transfer refused")
			return
		act = Act.DOWNBEAT
		print("SHOWCASE BAR TRIO IN PLACE")
		return
	var id: String = ORDER[performer]
	walking = Walk.new()
	if not walking.begin(actors[id], legs[id]):
		_begin_film("stage approach unavailable for " + id)
		return
	act = Act.APPROACH


func _build_screen() -> void:
	screen = CanvasLayer.new()
	screen.layer = 120
	add_child(screen)
	background = ColorRect.new()
	background.color = Color.BLACK
	screen.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.hide()
	frame = AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	background.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film = VideoStreamPlayer.new()
	film.expand = true
	film.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	film.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(film)
	film.finished.connect(_show_credits)
	clock_label = Label.new()
	clock_label.text = "Paused    ·    Space to resume    ·    Esc for credits"
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock_label.add_theme_constant_override("outline_size", 8)
	background.add_child(clock_label)
	clock_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clock_label.hide()


func _begin_film(reason := "") -> void:
	if not reason.is_empty():
		push_warning("SHOWCASE BAR live stage handoff: " + reason)
	if walking != null:
		walking.release()
		walking = null
	for entrance: Walk in house_walks.values():
		entrance.release()
	house_walks.clear()
	act = Act.FILM
	elapsed = 0.0
	paused_film = false
	if not FileAccess.file_exists(FILM):
		push_error("SHOWCASE BAR missing movie: " + FILM)
		_show_credits("The projection could not start.")
		return
	var reel := VideoStreamTheora.new()
	reel.file = FILM
	film.stream = reel
	film.volume_db = 0.0
	# Let the live trio read for one introductory beat through the dissolve.
	background.modulate.a = 0.0
	background.show()
	frame.show()
	film.play()
	if not film.is_playing():
		push_error("SHOWCASE BAR decoder could not open " + FILM)
		_show_credits("The projection could not start.")
		return
	print("SHOWCASE BAR FILM START")
	dissolve = create_tween()
	dissolve.tween_property(background, "modulate:a", 1.0, 1.25)
	_quiet_room()


func _quiet_room() -> void:
	# The video's audio is on Master. The venue and the street have their own
	# mix buses and must not bleed into the film.
	for index in range(1, AudioServer.bus_count):
		var bus := AudioServer.get_bus_name(index)
		saved_buses[bus] = AudioServer.is_bus_mute(index)
		AudioServer.set_bus_mute(index, true)


func _process(delta: float) -> void:
	if act == Act.FILM and not paused_film and not has_screen:
		elapsed += delta
		if elapsed >= 1.3:
			_close_curtain()


func _close_curtain() -> void:
	if has_screen:
		return
	has_screen = true
	prior_disable_3d = get_viewport().disable_3d
	get_viewport().disable_3d = true
	world.process_mode = Node.PROCESS_MODE_DISABLED


func _input(event: InputEvent) -> void:
	if act != Act.FILM or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE:
			paused_film = not paused_film
			film.paused = paused_film
			clock_label.visible = paused_film
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			_show_credits()
			get_viewport().set_input_as_handled()


func _show_credits(problem := "") -> void:
	if act == Act.CREDITS:
		return
	act = Act.CREDITS
	print("SHOWCASE BAR CREDITS")
	_close_curtain()
	if dissolve != null:
		dissolve.kill()
	film.stop()
	frame.hide()
	clock_label.hide()
	background.modulate.a = 1.0
	background.color = Color("#120e19")
	background.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	card = CenterContainer.new()
	background.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	if not problem.is_empty():
		_line(column, problem, 18, Color("#ffadae"))
	_line(column, "Pull Up a Chair", 40, Color("#ffb9c2"), FilmTitle)
	_line(column, "Adela Voss  ·  piano and voice", 20)
	_line(column, "Lily  ·  bass and voice     /     Stacy  ·  drums", 20)
	_line(column, "Thank you for spending an evening at the Orison.", 24)
	_line(column, "Lily Fern Higgins", 32, Color("#a1e6db"), FilmTitle)
	_line(column, "Open to Godot development and technical art roles", 21)
	_line(column, _contact_text(), 20, Color("#a1e6db"))
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(controls)
	var replay := Button.new()
	replay.text = "Return to roof"
	replay.pressed.connect(func(): replay_requested.emit(), CONNECT_ONE_SHOT)
	controls.add_child(replay)
	var exit_button := Button.new()
	exit_button.text = "Quit"
	exit_button.pressed.connect(func(): get_tree().quit())
	controls.add_child(exit_button)
	replay.grab_focus()


func _contact_text() -> String:
	var path := OS.get_executable_path().get_base_dir().path_join(CONTACT_FILE)
	if FileAccess.file_exists(path):
		var contact := FileAccess.get_file_as_string(path).strip_edges()
		if not contact.is_empty():
			return contact
	return "Contact details forthcoming"


func _line(parent: Control, words: String, size_px: int, tint := Color("#faece5"), font: Font = BodyFont) -> void:
	var line := Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.text = words
	line.add_theme_font_override("font", font)
	line.add_theme_font_size_override("font_size", size_px)
	line.add_theme_color_override("font_color", tint)
	parent.add_child(line)


func _exit_tree() -> void:
	if walking != null:
		walking.release()
	for entrance: Walk in house_walks.values():
		entrance.release()
	if has_screen:
		get_viewport().disable_3d = prior_disable_3d
	for bus: StringName in saved_buses:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_mute(index, saved_buses[bus])
