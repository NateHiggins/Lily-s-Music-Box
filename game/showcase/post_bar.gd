extends Node
## First-person access to the venue after the set. Exhibition and reader input
## stay local to this detached world and never enter the campaign inventory.
signal credits_requested
signal pause_requested

const READABLES := "res://showcase/readables.gd"
const CREATURES := "res://showcase/bar_creatures.gd"
const InputDevice := preload("res://showcase/input_device.gd")

var world: OrisonV2RuntimeRoot
var player: PlayerController
var room: OrisonV2BarRegion
var readables: Node3D
var jukebox: Node3D
var creatures: Node3D
var pool: Node3D
var darts: Node3D
var games: Node3D
var before_show := false
var on_stage := false
var song_hint := Label.new()
var exhibits: Array[Node3D] = []
var aimed_exhibit: Node3D
var has_opened_exhibit := false
var floor_rect: Rect2
var entry: Vector3
var threshold: Vector3
var active := false
var encore: Node3D
var pad_mode := false
var hud: CanvasLayer
var hint: Label
var reticle: Label
var waypoints := {}
var banter: Node
var whole_song_heard := false
var escort: Node
var stage_performer: Node3D
var stacy_bar: Node3D
var _stage_dwell := 0.0
var _vantry_quips := {"Harukiya nickel phonograph": "vantry_jukebox", "Tardi": "vantry_tardi", "Waking cell": "vantry_waking_cell"}


func setup(runtime: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	world = runtime
	player = viewer
	room = world.bar_region
	var aisle := room.destination.get_node("Navigation/main_aisle_e") as Node3D
	threshold = room.to_local(room.destination.get_node("Navigation/entry_threshold").global_position)
	entry = aisle.global_position + Vector3.UP * .05
	_close_exits()
	games = _exhibit("res://showcase/akane_games.gd")
	readables = _exhibit(READABLES)
	creatures = _exhibit(CREATURES)
	jukebox = _exhibit("res://showcase/jukebox.gd")
	pool = _exhibit("res://showcase/pool_table.gd")
	darts = _exhibit("res://showcase/rainbow_round.gd")
	stacy_bar = _exhibit("res://showcase/stacy_bar.gd")
	if is_instance_valid(darts) and darts.equipped:
		waypoints["Rainbow Round darts by the stairs"] = darts.ledge.global_position
	if is_instance_valid(readables) and readables.anchors.size() == 3:
		waypoints["Read a comic at the counter"] = readables.anchors[1].global_position
	if is_instance_valid(jukebox) and is_instance_valid(jukebox.cabinet):
		waypoints["Play music at the jukebox"] = jukebox.aim_point()
	if is_instance_valid(creatures):
		waypoints["Look down by the stage"] = room.to_global(creatures.CELL_FLOOR)
	_light_gallery()
	_period_counter_lamps()
	_stair_sconce()
	_open_gallery_occluder()
	_make_hud()
	hud.hide()
	banter = preload("res://showcase/patron_banter.gd").new()
	banter.name = "PatronBanter"
	add_child(banter)
	banter.setup(world, player, self)
	escort = world.get_meta("showcase_escort") if world.has_meta("showcase_escort") else null
	if is_instance_valid(escort):
		escort.hold = func() -> bool: return (not active and encore == null) or (encore != null and encore.counter.mode >= 0) or _open_exhibit() != null or not banter.quiet() or get_tree().paused
		banter.busy = func() -> bool: return escort.speaking()
		escort.avoid = func() -> Variant: return banter.speaker_head() if is_instance_valid(banter) else null
		banter.third_line_heard.connect(func(_who: String) -> void: escort.comment("vantry_patrons", "amused"))


func _light_gallery() -> void:
	# Four banks of prints share the north and west walls. Rake each bank
	# from above once the house lights come up so the paper stays readable.
	var cell := room.get_node("RetainedBarGeometry") as Node3D
	for target: Vector3 in [Vector3(-7.0, -.95, 28.75), Vector3(1.9, -.95, 28.75),
			Vector3(-11.45, -.95, 29.8), Vector3(-11.45, -.95, 35.1)]:
		var wall_light := SpotLight3D.new()
		wall_light.light_color = Color("#ffe9cb")
		wall_light.light_energy = 2.6
		wall_light.light_specular = .12
		wall_light.spot_range = 3.7
		wall_light.spot_angle = 53.0
		cell.add_child(wall_light)
		var inward := Vector3.RIGHT if target.x < -11 else Vector3.BACK
		wall_light.position = target + inward * 1.6 + Vector3.UP * .85
		wall_light.look_at(cell.to_global(target), Vector3.UP)
	# After the set, the red counterlight falls off and the front bench picks
	# up cooler house light. The performance keeps its own lighting cues.
	if is_instance_valid(world.finale) and is_instance_valid(world.finale.lights):
		for spot: SpotLight3D in world.finale.lights.get_children():
			if spot.light_color.r > .8 and spot.light_color.g < .1:
				spot.light_energy *= .26
	var bench := room.destination.get_node_or_null("SeatSockets/floor_bench_01") as Marker3D
	var neighbour := room.destination.get_node_or_null("SeatSockets/floor_bench_02") as Marker3D
	if bench != null and neighbour != null:
		var middle := bench.global_position.lerp(neighbour.global_position, .5)
		var fill := SpotLight3D.new()
		fill.light_color = Color("#cbe0e8")
		fill.light_energy = 2.0
		fill.light_specular = .22
		fill.spot_range = 3.5
		fill.spot_angle = 40.0
		room.add_child(fill)
		fill.global_position = middle + room.global_basis * Vector3(.35, 1.85, 1.05)
		fill.look_at(middle + Vector3.UP * .53, Vector3.UP)
	var landing := room.destination.get_node_or_null("Navigation/stair_top") as Node3D
	var foot := room.destination.get_node_or_null("Navigation/stair_lower") as Node3D
	if landing == null or foot == null:
		return
	# Spill from the landing across the winding stair, below the house glow.
	var rake := SpotLight3D.new()
	rake.light_color = Color("#d8ba9c")
	rake.light_energy = 2.8
	rake.spot_range = 7.0
	rake.spot_angle = 43.0
	rake.light_specular = .28
	rake.shadow_enabled = false
	room.add_child(rake)
	rake.global_position = landing.global_position + room.global_basis * Vector3(-.70, 1.95, .38)
	rake.look_at(landing.global_position.lerp(foot.global_position, .62), Vector3.UP)


## The common brick wall's occlusion proxy (ExactWall_1) culls Lena's
## gallery seat and its rail from the public approach, though the real view
## there is open railing (Codex, native same-eye A/B, qa/encounter-integrated06
## /gallery-ab). The showcase turns that one proxy off; the wall itself, its
## collision and the other three proxies are untouched.
func _open_gallery_occluder() -> void:
	var occlusion: Node = room.get("wall_occlusion")
	if not is_instance_valid(occlusion):
		return
	var proxy := occlusion.get_node_or_null("ExactWall_1") as OccluderInstance3D
	var records: Array = occlusion.get("records")
	if proxy == null or records.size() < 2 or not str(records[1].path).contains("brick"):
		push_warning("showcase: gallery occluder not where expected; left on")
		return
	proxy.visible = false
	print("SHOWCASE OCCLUDER off ", records[1].identity, " ", records[1].path)


## The two counter lights over the house copies are the linear kitchen
## fitting, which reads as a fluorescent tube under the red wash. Show the
## venue's own brass caged bulb in their place; their light stays as it was.
func _period_counter_lamps() -> void:
	var source := room.actors.get_node_or_null("F01_BAR_LT_STAGE0") as Node3D
	if source == null:
		return
	for id: String in ["F01_BAR_LT_CAN0", "F01_BAR_LT_CAN1"]:
		var fitting := room.actors.get_node_or_null(id) as Node3D
		if fitting == null:
			continue
		var centre := Vector3.ZERO
		var hidden := 0
		for part: MeshInstance3D in fitting.find_children("kitchen_linear*", "MeshInstance3D", true, false):
			if str(part.name).contains("Mount"):
				centre = part.global_position
			part.visible = false
			hidden += 1
		if hidden == 0:
			continue
		var anchor := Node3D.new()
		anchor.name = "PeriodLamp"
		fitting.add_child(anchor)
		anchor.global_transform = Transform3D(source.global_basis, centre if centre != Vector3.ZERO else fitting.global_position)
		for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			var copy := part.duplicate(0) as MeshInstance3D
			anchor.add_child(copy)
			copy.transform = source.global_transform.affine_inverse() * part.global_transform
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The venue lamp hangs on a stage-length drop; over the counter it
		# would cross the faces of those seated there (Juno). Shorten the drop:
		# the cage sits at most 0.45 m under the mount, its rod above hidden in
		# the ceiling. The counter light itself is unchanged.
		var lowest := INF
		for copy: MeshInstance3D in anchor.get_children():
			var box := copy.global_transform * copy.get_aabb()
			lowest = minf(lowest, box.position.y)
		var drop := anchor.global_position.y - lowest
		if drop > .45 and drop < 4.0:
			anchor.global_position += Vector3.UP * (drop - .45)


## A warm practical at the top of the west stair: a light to walk toward from
## the floor, and a face for whoever sits on the gallery beside it.
func _stair_sconce() -> void:
	var landing := room.destination.get_node_or_null("Navigation/stair_top") as Node3D
	var source := room.actors.get_node_or_null("F01_BAR_LT_DECK0") as Node3D
	if landing == null or source == null:
		return
	var head := landing.global_position + Vector3.UP * 1.95
	var space := room.get_world_3d().direct_space_state
	var nearest := {}
	for step in 8:
		var heading := room.global_basis * Vector3(sin(step * TAU / 8.0), 0.0, cos(step * TAU / 8.0))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + heading * 1.6))
		if not hit.is_empty() and (nearest.is_empty() or head.distance_to(hit.position) < head.distance_to(nearest.position)):
			nearest = hit
	if nearest.is_empty():
		return
	var wall: Vector3 = nearest.normal
	var mount := Node3D.new()
	mount.name = "StairTopSconce"
	room.add_child(mount)
	# Face the room: the source sconce's own outward axis follows the wall normal.
	var out := source.global_basis.z.normalized()
	var turn := atan2(wall.x, wall.z) - atan2(out.x, out.z)
	mount.global_transform = Transform3D(source.global_basis.rotated(Vector3.UP, turn), nearest.position)
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var copy := part.duplicate(0) as MeshInstance3D
		mount.add_child(copy)
		copy.transform = source.global_transform.affine_inverse() * part.global_transform
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ffc58f")
	glow.light_energy = 1.4
	glow.omni_range = 3.6
	glow.omni_attenuation = 1.4
	glow.light_specular = .2
	glow.shadow_enabled = false
	mount.add_child(glow)
	glow.global_position = nearest.position + wall * .28


func _exhibit(source: String) -> Node3D:
	if not ResourceLoader.exists(source):
		push_error("SHOWCASE EXHIBIT missing " + source)
		return null
	var script := load(source) as GDScript
	if script == null or not script.can_instantiate():
		push_error("SHOWCASE EXHIBIT unable to load " + source)
		return null
	var exhibit: Node3D = script.new()
	if not is_instance_valid(exhibit) or not exhibit.has_method("setup"):
		push_error("SHOWCASE EXHIBIT unable to create " + source)
		if is_instance_valid(exhibit):
			exhibit.free()
		return null
	add_child(exhibit)
	exhibit.setup(world, player)
	exhibits.append(exhibit)
	return exhibit


func _close_exits() -> void:
	# The installed floor has one opening onto the street. Use its actual
	# rectangle for the demonstration boundary, including access to the loft.
	var floor_y := -2.8
	for storey: Dictionary in room.source_layout.floors:
		if storey.id != "F01":
			continue
		for piece: Dictionary in storey.furniture:
			if piece.id != "retail_bar_floor":
				continue
			var r: Array = piece.rect
			floor_rect = Rect2(float(r[0]), -float(r[3]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
			floor_y = float(piece.z0) + float(piece.h)
			break
	var perimeter := StaticBody3D.new()
	perimeter.name = "ShowcaseBarBoundary"
	room.add_child(perimeter)
	var center := floor_rect.get_center()
	for edge in [floor_rect.position.x, floor_rect.end.x]:
		_wall(perimeter, Vector3(edge, floor_y + 3.0, center.y), Vector3(.14, 7.0, floor_rect.size.y))
	for edge in [floor_rect.position.y, floor_rect.end.y]:
		_wall(perimeter, Vector3(center.x, floor_y + 3.0, edge), Vector3(floor_rect.size.x, 7.0, .14))


func _wall(body: StaticBody3D, at: Vector3, dimensions: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


func _make_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 65
	add_child(hud)
	reticle = Label.new()
	reticle.text = "·"
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reticle.add_theme_constant_override("outline_size", 3)
	hud.add_child(reticle)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint = Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size", 5)
	hud.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -46
	hint.offset_bottom = -12
	song_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	song_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	song_hint.add_theme_font_size_override("font_size", 19)
	song_hint.add_theme_constant_override("outline_size", 5)
	hud.add_child(song_hint)
	song_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	song_hint.offset_top = -84
	song_hint.offset_bottom = -50
	hint.add_theme_font_size_override("font_size",20)
	for caption in [hint,song_hint]:
		var backing := StyleBoxFlat.new()
		backing.bg_color=Color("100f19ce")
		backing.set_corner_radius_all(6)
		caption.add_theme_stylebox_override("normal",backing)
		preload("res://showcase/world_prompt.gd").mount(caption)
		caption.offset_left=22
		caption.offset_right=-22
		caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	song_hint.hide()
	hud.hide()


func place_visitor() -> void:
	player.global_position = entry
	player.global_rotation = Vector3(0.0, room.global_rotation.y + deg_to_rad(16.0), 0.0)
	player.camera.transform = Transform3D(Basis.IDENTITY, Vector3.UP * PlayerController.STANDING_EYE)
	player.camera.fov = 74.0
	player.camera.make_current()

var resident_hall: Node3D

func prepare_arcade(from_street := false) -> Node3D:
	if is_instance_valid(resident_hall): return resident_hall
	var hall := preload("res://showcase/encore.gd").new()
	add_child(hall)
	if not hall.prepare(self,from_street):
		hall.queue_free()
		return null
	resident_hall = hall
	hall.furnish()
	hall.park()
	return hall

func visit_arcade(from_street := false) -> void:
	if not active or on_stage or encore != null or _open_exhibit()!=null: return
	var hall = prepare_arcade(from_street)
	if not is_instance_valid(hall): return
	suspend()
	encore = hall
	player.camera.environment = get_parent().street_air
	hall.enter(from_street)

func show_floor() -> void:
	player.camera.environment = get_parent().club_air
	# A first visit through the arcade can inherit the open street mask.
	# Every return to the room is sheltered, regardless of entry route.
	player.camera.set_cull_mask_value(19,false)
	active = true
	player.velocity = Vector3.ZERO
	player.mouse_released = false
	player.set_physics_process(true)
	get_viewport().gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show()
	_refresh_prompt()
	banter.active = not on_stage
	if on_stage and is_instance_valid(escort):
		escort.withdraw()
	elif is_instance_valid(escort):
		escort.narrow = false
		escort.reappear()
		if whole_song_heard:
			escort.owe("vantry_after_show", "amused")
	print("SHOWCASE BAR EXPLORING")


func suspend() -> void:
	active = false
	if is_instance_valid(games):
		games.put_down()
	if is_instance_valid(darts):
		darts.put_down()
	if is_instance_valid(pool):
		pool.put_down()
	if is_instance_valid(jukebox) and (jukebox.current >= 0 or jukebox.pending >= 0):
		if jukebox.fade != null:
			jukebox.fade.kill()
		jukebox._change_record(-1)
	if is_instance_valid(banter):
		banter.stop()
	if is_instance_valid(escort):
		escort.withdraw()
	hud.hide()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func can_start_song() -> bool:
	return active and before_show and not on_stage and _open_exhibit() == null


func _physics_process(delta: float) -> void:
	if encore != null:
		encore.walk(delta)
		return
	if not active:
		return
	var reading := _open_exhibit() != null
	var should_walk := not reading and (pad_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if player.is_physics_processing() != should_walk:
		player.velocity = Vector3.ZERO
		player.set_physics_process(should_walk)
	if should_walk:
		player.apply_look_rate(Input.get_vector("look_left", "look_right", "look_up", "look_down"), delta * preload("res://showcase/preferences.gd").gain())
		var at := room.to_local(player.global_position)
		if not on_stage and _at_exit(at) and Input.is_action_pressed("move_forward"):
			room.doors["F01_BAR_RED_DOOR"].request_passage(player)
			get_parent().get_parent().return_to_street(true)
			return
		if not floor_rect.grow(.1).has_point(Vector2(at.x, at.z)) or at.y < -3.65:
			player.global_position = entry
			player.velocity = Vector3.ZERO
	if should_walk and not on_stage and is_instance_valid(stage_performer) and is_instance_valid(escort) and not escort.heard("vantry_stage"):
		_study_stage(delta)
	else:
		_stage_dwell = 0.0
	_refresh_prompt()


func _study_stage(delta: float) -> void:
	var eye := player.camera.global_position
	var target := stage_performer.global_position + Vector3.UP * 1.25
	var toward := target - eye
	if toward.length_squared() > 64.0 or (-player.camera.global_basis.z).dot(toward.normalized()) < .975:
		_stage_dwell = 0.0
		return
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 0xFFFFFFFF, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.position.distance_to(target) > .4:
		_stage_dwell = 0.0
		return
	_stage_dwell += delta
	if _stage_dwell >= 1.0:
		escort.comment("vantry_stage", "curious")


func _open_exhibit() -> Node3D:
	for exhibit: Node3D in exhibits:
		if exhibit.is_open():
			return exhibit
	return null


func _target_label(exhibit: Node3D) -> String:
	var result: Variant = exhibit.aim_target()
	return result if result is String else ""


func _at_exit(at: Vector3) -> bool:
	return is_instance_valid(get_parent().get_parent().street_scene) and absf(at.y-threshold.y) < .5 \
		and absf(at.z-threshold.z) < .84 and at.x > threshold.x-1.15 \
		and (-player.global_basis.z).dot(room.global_basis.x) > .65


func _refresh_prompt() -> void:
	aimed_exhibit = null
	if on_stage:
		hud.hide()
		return
	if _open_exhibit() != null:
		has_opened_exhibit = true
		hud.hide()
		return
	hud.show()
	pad_mode = InputDevice.is_pad()
	song_hint.modulate.a = 1.0
	song_hint.visible = not on_stage and banter.quiet() and (not escort or not escort.speaking())
	song_hint.text = "LB   Arcade" if pad_mode else "Q   Arcade"
	if before_show:
		song_hint.text = (
			("Y   " if pad_mode else "F   ")
			+ "Start show   ·   "
			+ str(get_parent().selection())
			+ (
				"    •    ← →   Pick show    •    "
				if pad_mode
				else "    •    T   Next show    •    "
			)
			+ song_hint.text
		)
	reticle.visible = pad_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not reticle.visible:
		hint.text = "Click   Play   ·   Esc   Menu"
		return
	if _at_exit(room.to_local(player.global_position)):
		song_hint.hide()
		hint.text = "Up the steps   •   Turn right for Vantry Arcade"
		return
	for exhibit: Node3D in exhibits:
		var label := _target_label(exhibit)
		if not label.is_empty():
			song_hint.modulate.a = .74
			aimed_exhibit = exhibit
			var action := label
			if label == "Harukiya nickel phonograph":
				action = "Play a record"
			elif label in ["Tardi", "Waking cell"]:
				action = "Look at " + label
			hint.text = ("A   " if pad_mode else "E / click   ") + action
			if is_instance_valid(escort):
				var quip: String = "vantry_readables" if label.begins_with("Read ") else str(_vantry_quips.get(label, ""))
				escort.comment(quip, "curious")
			return
	if not banter.quiet() or (escort and escort.speaking()):
		hint.text = ""
		return
	var listener: String = banter.aimed_name() if is_instance_valid(banter) else ""
	if not listener.is_empty():
		hint.text = listener + ("   ·   Start   Menu" if pad_mode else "   ·   Esc   Menu")
		return
	if room.to_local(player.global_position).y > -.45:
		hint.text = "Harukiya gallery" + ("   ·   Start   Menu" if pad_mode else "   ·   Esc   Menu")
		return
	if is_instance_valid(creatures):
		var movement: String = creatures.floor_movement_hint()
		if not movement.is_empty():
			hint.text = movement + ("   ·   Start   Menu" if pad_mode else "   ·   Esc   Menu")
			return
	if not has_opened_exhibit:
		hint.text = "Find Akane by the jukebox   ·   " + ("A" if pad_mode else "E") + "   Ask to play"
		return
	var nearest := 3.2 * 3.2
	var guide := "Look at a game or a book"
	for name: String in waypoints:
		var distance := player.global_position.distance_squared_to(waypoints[name])
		if distance < nearest:
			nearest = distance
			guide = name
	hint.text = guide + ("   ·   Start   Menu" if pad_mode else "   ·   Esc   Menu")


# A challenge has its own temporary board. Exit restores practice, but
# intermission must leave the board and its active turn intact.
func _pause_challenge(opened: Node3D) -> bool:
	if opened == null: return false
	var mouse := Input.MOUSE_MODE_CAPTURED
	if opened == games:
		games.carried = false
		mouse = Input.MOUSE_MODE_VISIBLE
	elif opened == pool:
		if not pool.opponent and pool.drawing:
			pool.drawing = false
			pool.power = 0.
			pool.refresh_input_hint(pad_mode)
	elif opened == darts:
		darts.holding = false
		darts.hold_time = 0.
	else:
		return false
	var route = get_parent().get_parent()
	route.show_pause_menu()
	route.pause_card.previous_mouse = mouse
	return true


func _input(event: InputEvent) -> void:
	if event.is_echo(): return
	# F4 opens the V4 playbill over the venue. Its rejoin key (R) also
	# leaves the arcade, and its controller buttons can start a machine.
	if encore != null or active:
		var playbill = get_parent().get_parent().get("bill")
		if is_instance_valid(playbill) and playbill.visible and playbill.menu:
			return
	if encore != null:
		if encore.handle(event): get_viewport().set_input_as_handled()
		return
	if not active:
		return
	var previous := pad_mode
	InputDevice.observe(event)
	pad_mode = InputDevice.is_pad()
	var opened := _open_exhibit()
	if previous != pad_mode:
		if opened != null and opened.has_method("refresh_input_hint"):
			opened.refresh_input_hint(pad_mode)
		else:
			_refresh_prompt()
	if opened != null:
		var pause_key: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P
		if (pause_key or InputDevice.is_pause(event)) and _pause_challenge(opened):
			get_viewport().set_input_as_handled()
			return
		if opened in [pool,darts] and opened.finished and event.is_pressed() and not event.is_echo():
			if (event is InputEventKey and event.physical_keycode == KEY_R) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X):
				opened.put_down()
				games.interact()
				get_viewport().set_input_as_handled()
				return
		if opened.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.screen_relative * preload("res://showcase/preferences.gd").gain())
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	# No single press ends the visit: Start or Esc opens the intermission, which
	# offers the curtain call. B is "back" and there is nothing open to close.
	if InputDevice.is_pause(event) or InputDevice.is_escape(event):
		pause_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if InputDevice.is_pad_back(event):
		get_viewport().set_input_as_handled()
		return
	if on_stage:
		return
	if (event is InputEventKey and event.physical_keycode==KEY_Q) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER):
		get_viewport().set_input_as_handled()
		visit_arcade()
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	# E, a click and A or X always use; a rebound interact (the pause card's
	# Controls screen) uses too.
	var use: bool = event is InputEventKey and event.physical_keycode == KEY_E \
			or not click and event.is_action_pressed("interact")
	if not (use or click or InputDevice.is_use(event)):
		return
	if click and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		for exhibit: Node3D in exhibits:
			if not _target_label(exhibit).is_empty():
				exhibit.interact()
				if exhibit.is_open():
					player.set_physics_process(false)
					player.velocity = Vector3.ZERO
				break
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and encore != null:
		encore.pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		if _pause_challenge(_open_exhibit()): return
		if is_instance_valid(games):
			games.put_down()
		if is_instance_valid(darts):
			darts.put_down()
		if is_instance_valid(pool):
			pool.put_down()
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
