extends Node3D
## After the encore the original Harukiya cabinet accepts requests. The record
## stays on its own three-dimensional pickup when visitors leave the selector.
const Cabinet := preload("res://scripts/props/harukiya_jukebox.gd")
const FACE := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
var tracks: Array
var next_month: Array = []
# The house eight are shared with the arcade. Keep the guest side local
# and request-only. It leads back to record one when the side runs out.
var pressing
var guest: Button


func take_pressing(record) -> void:
	pressing = record
	if guest and not is_open():
		_sync_guest()


func _sync_guest() -> void:
	if not pressing:return
	pressing.poll()
	guest.visible = pressing.stream!=null
	if guest.visible:
		guest.text = (
			"9   Your record   ·   "
			+ pressing.label
			+ ("   · playing" if current == tracks.size() else "")
		)


func _process(_delta: float) -> void:
	if pressing and pressing.worker and guest:
		_sync_guest()


func _side(index:int) -> Dictionary:
	if index==tracks.size():
		return {"title":pressing.label}
	return cabinet._jukebox_catalog[tracks[index]]

const HOUSE_DB := -11.0
## Amber for the record now on the turntable.
const PLAYING := Color("#ffc46b")
var cabinet: Cabinet
var listener: PlayerController
var pickup: AudioStreamPlayer3D
var layer: CanvasLayer
var controls := Label.new()
var status: Label
var choices: Array[Button] = []
var stop_button: Button
var pressed_at := -1
var pressed_key: Button

# Use the actual laid-out edge so the glove can tap beside the lettering
# even when the title or the viewport changes the width of the selector.
func finger_target() -> Button:
	if tap_age()<.32 and pressed_key: return pressed_key
	for button in choices:
		if button.is_hovered(): return button
	if guest.visible and guest.is_hovered():return guest
	if stop_button.is_hovered(): return stop_button
	var focus := get_viewport().gui_get_focus_owner()
	if focus==guest or focus==stop_button or focus in choices: return focus as Button
	return null

func tap_age() -> float:
	return (Time.get_ticks_msec()-pressed_at)*.001 if pressed_at>=0 else 1.
var current := -1
var changing := false
var pending := -1
var fade: Tween
var old_mouse: Input.MouseMode
var old_physics := false


func setup(world: OrisonV2RuntimeRoot, player: PlayerController) -> void:
	listener = player
	for prop in world.bar_region.actors.get_children():
		if prop is Cabinet and prop.ready_for_play:
			cabinet = prop
			break
	if cabinet == null:
		push_error("Harukiya record cabinet is missing")
		return
	pickup = cabinet._jukebox_player
	pickup.finished.connect(_finished)
	# Soft spill from the cabinet's backlit title glass makes its controls
	# legible in the unlit corner even before the first record is chosen.
	var spill := OmniLight3D.new()
	spill.light_color = Color("#ffd5ae")
	spill.light_energy = .85
	spill.omni_range = 1.8
	spill.light_specular = .25
	cabinet.add_child(spill)
	spill.position = Vector3(0, 1.35, .75)
	_idle_sign()
	tracks = world.programme.records
	_build_selector()


func aim_point() -> Vector3:
	# Aim at the record window and buttons, below the milk-glass crown.
	return cabinet.to_global(Vector3(0, .72, .32))


func aim_target() -> String:
	if cabinet == null or is_open():
		return ""
	var eye := listener.camera.global_position
	var point := aim_point()
	var ray := point - eye
	if ray.length() > 2.45 or ray.normalized().dot(-listener.camera.global_basis.z) < .92:
		return ""
	var query := PhysicsRayQueryParameters3D.create(eye, point, 1, [listener.get_rid(), cabinet.get_rid()])
	if not listener.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return ""
	return "Harukiya nickel phonograph"


func _build_selector() -> void:
	layer = CanvasLayer.new()
	layer.layer = 178
	add_child(layer)
	var centre := CenterContainer.new()
	layer.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#1e1822")
	box.border_color = Color("#c29876")
	box.set_border_width_all(2)
	for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, 22.0)
	panel.add_theme_stylebox_override("panel", box)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Harukiya   •   Pick a record"
	title.add_theme_font_override("font", FACE)
	title.add_theme_font_size_override("font_size", 30)
	title.modulate = Color("#ffced5")
	column.add_child(title)
	status = Label.new()
	column.add_child(status)
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	for index in tracks.size():
		var record: Dictionary = cabinet._jukebox_catalog[tracks[index]]
		var button := Button.new()
		button.text = "%02d   %s" % [index + 1, record.title]
		button.tooltip_text = str(record.artist)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(265, 42)
		grid.add_child(button)
		choices.append(button)
		button.pressed.connect(_request.bind(index))
	guest = Button.new()
	guest.custom_minimum_size = Vector2(0,42)
	guest.add_theme_color_override("font_color", PLAYING)
	guest.pressed.connect(_request.bind(tracks.size()))
	guest.hide()
	column.add_child(guest)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	var stop := Button.new()
	stop_button = stop
	stop.text = "Stop record"
	stop.pressed.connect(_request.bind(-1))
	actions.add_child(stop)
	var back := Button.new()
	back.text = "Back to the bar"
	back.pressed.connect(_close)
	actions.add_child(back)
	column.add_child(controls)
	layer.hide()
	_refresh()


func _refresh() -> void:
	_sync_guest()
	var selected := pending if pending >= 0 else current
	if selected >= 0:
		var row: Dictionary = _side(selected)
		var following = next_month[0] if next_month else tracks[(selected + 1) % tracks.size() if selected < tracks.size() else 0]
		status.text = "%s  ·  Up next   %s" % [row.title, cabinet._jukebox_catalog[following].title]
	else:
		status.text = "Try this record   ·   "+str(cabinet._jukebox_catalog[tracks[0]].title)
	# The record on the turntable is marked in the list, apart from focus.
	for index in choices.size():
		var record: Dictionary = cabinet._jukebox_catalog[tracks[index]]
		var on := index == selected
		choices[index].text = ("%02d   %s   · playing" if on else "%02d   %s") % [index + 1, record.title]
		for state: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
			if on:
				choices[index].add_theme_color_override(state, PLAYING)
			else:
				choices[index].remove_theme_color_override(state)


func is_open() -> bool:
	return layer != null and layer.visible


func refresh_input_hint(pad: bool) -> void:
	controls.text = (
		"D-pad   Pick   ·   A   Play   ·   B   Leave"
		if pad
		else (
			"Click or press 1–9 to play   ·   Esc   Leave"
			if guest.visible
			else "Click or press 1–8 to play   ·   Esc   Leave"
		)
	)


func interact() -> void:
	if is_open() or aim_target().is_empty():
		return
	_refresh()
	refresh_input_hint(preload("res://showcase/input_device.gd").is_pad())
	old_mouse = Input.mouse_mode
	old_physics = listener.is_physics_processing()
	listener.set_physics_process(false)
	listener.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pressed_at = -1
	layer.show()
	(guest if current==tracks.size() else choices[maxi(0,current)]).grab_focus()


func _close() -> void:
	layer.hide()
	get_viewport().gui_release_focus()
	Input.mouse_mode = old_mouse
	listener.set_physics_process(old_physics)


func handle_overlay_input(event: InputEvent) -> bool:
	if not is_open() or not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_X]:
		_close()
		return true
	if event is InputEventKey:
		if event.physical_keycode in [KEY_ESCAPE, KEY_E]:
			_close()
			return true
		if event.physical_keycode==KEY_9 and guest.visible:
			_request(tracks.size())
			return true
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_8:
			_request(event.physical_keycode - KEY_1)
			return true
	return false


func _request(index: int) -> void:
	if is_open():
		pressed_at = Time.get_ticks_msec()
		pressed_key = guest if index==tracks.size() else (choices[index] if index>=0 else stop_button)
		pressed_key.grab_focus()
	if fade != null:
		fade.kill()
	changing = true
	pending = index
	if pickup.playing:
		fade = create_tween()
		fade.tween_property(pickup, "volume_db", -48.0, .18)
		fade.tween_callback(_change_record.bind(index))
	else:
		_change_record(index)
	_refresh()


func _change_record(index: int) -> void:
	changing = false
	pickup.stop()
	current = -1
	pending = -1
	if index < 0:
		if next_month:
			restock(next_month)
		cabinet._return_jukebox_coin()
		_idle_sign()
		_refresh()
		return
	var record: Dictionary = _side(index)
	var stream: AudioStream = pressing.stream if index==tracks.size() else load(str(record.path)) as AudioStream
	if stream == null:
		push_error("Harukiya could not load " + str(record.path))
		_finished()
		return
	current = index
	cabinet._jukebox_title = str(record.title).to_upper()
	cabinet._title_strip.text = cabinet._jukebox_title
	cabinet._jukebox_coin_state = "HELD"
	cabinet._jukebox_sign_material.emission_energy_multiplier = .70
	cabinet._jukebox_sign_material.emission_enabled = true
	cabinet._control_click.play()
	pickup.stream = stream
	pickup.volume_db = -48.0
	pickup.play()
	fade = create_tween()
	fade.tween_property(pickup, "volume_db", HOUSE_DB, .26)
	_refresh()


func restock(sides: Array) -> void:
	# A side in progress owns its title and index until the needle lifts.
	if current >= 0 or changing:
		next_month = sides
		if status:
			_refresh()
		return
	tracks = sides
	next_month = []
	if status:
		_refresh()


func _finished() -> void:
	# An explicit stop or selection during the fade always wins.
	if changing: return
	if next_month:
		current = -1
		restock(next_month)
		_change_record(0)
		return
	if current >= 0:
		_change_record(0 if current==tracks.size() else (current + 1) % tracks.size())
		return
	current = -1
	_idle_sign()
	_refresh()

func _idle_sign() -> void:
	cabinet._title_strip.text = "HARUKIYA RECORDS"
	cabinet._jukebox_sign_material.emission_energy_multiplier = .32
	cabinet._jukebox_sign_material.emission_enabled = true
