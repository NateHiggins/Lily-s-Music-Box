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
var exhibits: Array[Node3D] = []
var floor_rect: Rect2
var entry: Vector3
var active := false
var pad_mode := false
var hud: CanvasLayer
var hint: Label
var reticle: Label
var waypoints := {}


func setup(runtime: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	world = runtime
	player = viewer
	room = world.bar_region
	var aisle := room.destination.get_node("Navigation/main_aisle_c") as Node3D
	entry = aisle.global_position + Vector3.UP * .05
	_close_exits()
	player.global_position = entry
	player.global_rotation = Vector3(0.0, room.global_rotation.y + deg_to_rad(104.0), 0.0)
	player.camera.transform = Transform3D(Basis.IDENTITY, Vector3.UP * PlayerController.STANDING_EYE)
	player.camera.fov = 74.0
	player.camera.make_current()
	readables = _exhibit(READABLES)
	creatures = _exhibit(CREATURES)
	jukebox = _exhibit("res://showcase/jukebox.gd")
	if is_instance_valid(readables) and readables.anchors.size() == 3:
		waypoints["Editions at the counter"] = readables.anchors[1].global_position
	if is_instance_valid(jukebox) and is_instance_valid(jukebox.cabinet):
		waypoints["Records at the jukebox"] = jukebox.aim_point()
	if is_instance_valid(creatures):
		waypoints["Look below the pool-table lamp"] = room.to_global(creatures.TARDI_FLOOR)
		waypoints["Look along the stage apron"] = room.to_global(creatures.CELL_FLOOR)
	_light_gallery()
	_make_hud()


func _light_gallery() -> void:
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
	hud.hide()


func show_floor() -> void:
	active = true
	player.velocity = Vector3.ZERO
	player.mouse_released = false
	player.set_physics_process(true)
	get_viewport().gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show()
	_refresh_prompt()
	print("SHOWCASE BAR EXPLORING")


func suspend() -> void:
	active = false
	hud.hide()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if not active:
		return
	var reading := _open_exhibit() != null
	var should_walk := not reading and (pad_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if player.is_physics_processing() != should_walk:
		player.velocity = Vector3.ZERO
		player.set_physics_process(should_walk)
	if should_walk:
		player.apply_look_rate(Input.get_vector("look_left", "look_right", "look_up", "look_down"), delta)
		var at := room.to_local(player.global_position)
		if not floor_rect.grow(.1).has_point(Vector2(at.x, at.z)) or at.y < -3.65:
			player.global_position = entry
			player.velocity = Vector3.ZERO
	_refresh_prompt()


func _open_exhibit() -> Node3D:
	for exhibit: Node3D in exhibits:
		if exhibit.is_open():
			return exhibit
	return null


func _target_label(exhibit: Node3D) -> String:
	var result: Variant = exhibit.aim_target()
	return result if result is String else ""


func _refresh_prompt() -> void:
	if _open_exhibit() != null:
		hud.hide()
		return
	hud.show()
	pad_mode = InputDevice.is_pad()
	reticle.visible = pad_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not reticle.visible:
		hint.text = "Click to resume   ·   Esc for the menu"
		return
	for exhibit: Node3D in exhibits:
		var label := _target_label(exhibit)
		if not label.is_empty():
			hint.text = ("A   ·   " if pad_mode else "E or click   ·   ") + label
			return
	var nearest := 3.2 * 3.2
	var guide := "Explore Harukiya"
	for name: String in waypoints:
		var distance := player.global_position.distance_squared_to(waypoints[name])
		if distance < nearest:
			nearest = distance
			guide = name
	hint.text = guide + ("   ·   Start for the menu" if pad_mode else "   ·   Esc for the menu")


func _input(event: InputEvent) -> void:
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
		if opened.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.screen_relative)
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
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var use: bool = event is InputEventKey and event.physical_keycode == KEY_E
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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
