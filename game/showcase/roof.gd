extends "res://scripts/building/roof_weather_preview.gd"
## Standalone showcase only. The preview owns the detached year and the camera.
signal drop_requested

const DECK_Y := 19.2
const FRONT_Z := -12.35
const SCOPE_AT := Vector3(-1.5, 19.26, -10.2)
const SPEEDS := [-3600.0, -60.0, 0.0, 1.0, 12.0, 60.0, 3600.0, 86400.0]
const SPEED_LABELS := ["Reverse: an hour per second", "Reverse: a minute per second", "Paused",
	"Real time", "12 seconds per second", "A minute per second", "An hour per second", "A day per second"]
const TOUR_SECONDS := 9.0
const OPENING_MINUTE := 18 * 60 + 10
const FIRST_SIGHTS := ["aurora", "mammatus", "rainbow", "tornado", "red_sprite"]

var roof_active := true
var _touring := false
var _tour_left := 0.0
var _sky_speed := 1.0
var _sky_index := -1
var _stops: Array[Dictionary] = []
var _roof_panel: PanelContainer
var _roof_hint: Label
var _sky_picker: ItemList
var _view_stop: Button
var _speed_picker: OptionButton
var _date_entry: LineEdit
var _validation: Label
var _flight := 0.0
var _flight_lead := Vector3.FORWARD
var _bot: Node3D
var _bot_carrier: Node
var _scope: Node3D
var _scoping := false
var _scope_fov := 12.0
var _scope_eye_home := Vector3.ZERO
var _ground_home := ROOF_STANCE
var _sky_flash_left := 0.0

func _ready() -> void:
	super()
	(loading.get_child(0) as Label).text = "THE ORISON\nPreparing the rooftop and the city..."

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 90
	add_child(overlay)
	_roof_hint = Label.new()
	overlay.add_child(_roof_hint)
	_roof_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_roof_hint.offset_bottom = -18
	_roof_hint.offset_top = -84
	_roof_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roof_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_roof_hint.add_theme_constant_override("outline_size", 6)
	_roof_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roof_panel = PanelContainer.new()
	overlay.add_child(_roof_panel)
	_roof_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_roof_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_roof_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#111824f6")
	skin.content_margin_left = 22
	skin.content_margin_right = 22
	skin.content_margin_top = 16
	skin.content_margin_bottom = 16
	skin.border_color = Color("#49d4ce")
	skin.border_width_left = 3
	_roof_panel.add_theme_stylebox_override("panel", skin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	_roof_panel.add_child(box)
	var title := Label.new()
	title.text = "VANTRY   /   ROOFTOP OBSERVATORY"
	title.add_theme_color_override("font_color", Color("#8ef4e2"))
	box.add_child(title)
	label = Label.new()
	box.add_child(label)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	box.add_child(columns)
	var travel := VBoxContainer.new()
	travel.custom_minimum_size.x = 202
	columns.add_child(travel)
	var calendar_label := Label.new()
	calendar_label.text = "Local date and time"
	travel.add_child(calendar_label)
	_date_entry = LineEdit.new()
	_date_entry.placeholder_text = "YYYY-MM-DD HH:MM"
	_date_entry.tooltip_text = "November 10, 1928 through November 9, 1929"
	travel.add_child(_date_entry)
	_date_entry.text_submitted.connect(func(_s: String): _apply_date())
	_add_button(travel, "Travel to date and time", _apply_date)
	_speed_picker = OptionButton.new()
	for description: String in SPEED_LABELS:
		_speed_picker.add_item(description)
	_speed_picker.tooltip_text = "Passage of time"
	_speed_picker.select(SPEEDS.find(1.0))
	travel.add_child(_speed_picker)
	_speed_picker.item_selected.connect(func(i: int): _sky_speed = SPEEDS[i])
	_add_button(travel, "Take the guided sky tour", _begin_tour)
	var sky := VBoxContainer.new()
	columns.add_child(sky)
	var catalogue_label := Label.new()
	catalogue_label.text = "Weather phenomena"
	sky.add_child(catalogue_label)
	_collect_stops()
	_sky_picker = ItemList.new()
	_sky_picker.custom_minimum_size = Vector2(246, 158)
	_sky_picker.focus_mode = Control.FOCUS_ALL
	for stop: Dictionary in _stops:
		_sky_picker.add_item(stop.title)
	sky.add_child(_sky_picker)
	_sky_picker.select(0)
	_sky_picker.item_activated.connect(_view_weather)
	_view_stop = Button.new()
	_view_stop.text = "View selected phenomenon"
	sky.add_child(_view_stop)
	_view_stop.pressed.connect(_view_selected_weather)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	_add_button(actions, "Return to rooftop", _roof_menu.bind(false))
	_add_button(actions, "Quit showcase", close_preview)
	_validation = Label.new()
	_validation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_validation)
	_roof_panel.hide()

func _add_button(box: Control, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	box.add_child(button)
	button.pressed.connect(action)

func _view_selected_weather() -> void:
	var selected := _sky_picker.get_selected_items()
	if not selected.is_empty():
		_view_weather(selected[0])

func _view_weather(index: int) -> void:
	if index >= 0 and index < _stops.size():
		_touring = false
		_visit_stop(index, true)
		_roof_menu(false)

func _collect_stops() -> void:
	# Use the dated native calendar for precipitation and the authored optimum
	# time and azimuth for every spectacle, including the rare electrical events.
	CampaignWeather.load_calendar()
	var best := {}
	for date_key: String in CampaignWeather._dates:
		var day: Dictionary = CampaignWeather._days[date_key]
		for frame: Dictionary in day.frames:
			var minute := int(frame.minute)
			if minute < 420 or minute > 1100:
				continue
			var choices := {"Rain": float(frame.rain_mm), "Snow": float(frame.snowfall_cm),
				"Hail": float(frame.hail), "Coastal cyclone": float(frame.cyclone),
				"Fog": 1.0 if int(frame.weather_code) in [45, 48] else 0.0,
				"Thunderstorm": 1.0 if int(frame.weather_code) >= 95 else 0.0}
			for title: String in choices:
				if float(choices[title]) > float(best.get(title, {}).get("strength", 0.0)):
					best[title] = {"title": title, "strength": choices[title],
						"minute": manager.schedule.ordinal_of(date_key) * 1440.0 + minute - preview_clock.epoch_minutes}
	for title: String in best:
		_stops.append(best[title])
	var epoch := float(Time.get_unix_time_from_datetime_string("1928-11-10T00:00:00"))
	for episode: Dictionary in CampaignWeather._fallout:
		var at := (float(episode.start) + float(episode.end)) * .5
		_stops.append({"title": "Blood rain" if episode.kind == "blood" else "Frog fall",
			"minute": (at - epoch) / 60.0})
	var seen := {}
	for entry: Dictionary in manager.schedule.occurrences:
		var id := str(entry.id)
		if seen.has(id):
			continue
		seen[id] = true
		var fact: Dictionary = manager.schedule.phenomena[id]
		_stops.append({"id": id, "title": str(fact.label).capitalize(),
			"minute": (float(entry.start) + float(entry.end)) * .5 - preview_clock.epoch_minutes,
			"bearing": float(entry.bearing), "slot": int(fact.slot), "flash": bool(fact.get("flash", false))})

	# Open the tour on instantly recognisable daylight/night contrasts. Every
	# other dated stop remains available in the same repeatable cycle.
	var opening: Array[Dictionary] = []
	for id: String in FIRST_SIGHTS:
		for i in _stops.size():
			if _stops[i].get("id", "") == id:
				opening.append(_stops.pop_at(i))
				break
	_stops = opening + _stops

func _preview_ready() -> void:
	# Translate the four original wall/collision assemblies together. A short
	# lip remains for a deliberate jump. The native cap follows its walls.
	var deck: Node3D = world.adapter.root
	preload("res://showcase/roof_finishes.gd").install(world)
	for side: String in ["SOUTH", "NORTH", "EAST", "WEST"]:
		for prefix: String in ["ROOF_PARAPET_", "ROOF_COPING_"]:
			var wall := deck.get_node_or_null(prefix + side) as Node3D
			if wall != null:
				wall.position.y -= .90
	var coping := deck.get_node_or_null("FittedRoofCoping") as Node3D
	if coping != null:
		coping.position.y -= .90
	# Solid plugs occupy the two door apertures even if a native door auto-opens.
	for at: Vector3 in [Vector3(-2.2, DECK_Y + 1.1, 0), Vector3(9.5, DECK_Y + 1.1, 3)]:
		var gate := StaticBody3D.new()
		deck.add_child(gate)
		gate.position = at
		var shape := BoxShape3D.new()
		shape.size = Vector3(.28, 2.3, 1.35)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		gate.add_child(collision)
	_scope = (load("res://assets/props/skywatch_telescope.glb") as PackedScene).instantiate() as Node3D
	deck.add_child(_scope)
	_scope.position = SCOPE_AT
	_bot_carrier = world.service_set_carrier
	if _bot_carrier.acquire_story_absence(self) and _bot_carrier.begin_story_world(self):
		_bot_carrier.set_capture_hidden(false)
		_bot = _bot_carrier.motion
		_bot_carrier.rig.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.7), Vector3.ZERO)
		_bot_carrier.rig.set_process(true)
		_bot_carrier.rig.process_mode = Node.PROCESS_MODE_ALWAYS
		_bot_carrier.rig.display.set_expression("grinning")
	else:
		_bot = (load("res://assets/props/service_companion_v2.glb") as PackedScene).instantiate() as Node3D
		deck.add_child(_bot)
		_bot.scale = Vector3.ONE * 1.7
	# The calendar dates these sunbeams over Manhattan for this very evening.
	# Stage the observer in the open front strip with the low western sun just
	# off-centre. City rooflines and water towers stay in the lower third.
	preview_clock.seek((CampaignClock._ordinal(1929, 8, 15) - CampaignClock._ordinal(1928, 11, 10)) * 1440.0 + OPENING_MINUTE)
	refresh_weather()
	var opening := Vector3(sin(deg_to_rad(272.)), 0., -cos(deg_to_rad(272.)))
	player.global_position = deck.to_global(Vector3(-3.0, 19.29, -9.45))
	player.global_rotation.y = atan2(-opening.x, -opening.z)
	player.camera.rotation = Vector3(.10, 0., 0.)
	_flight_lead = deck.global_basis.inverse() * opening
	var fill := OmniLight3D.new()
	_bot.add_child(fill)
	fill.position = Vector3(.25, .32, .44)
	fill.omni_range = 1.15
	fill.light_color = Color(.89, .92, 1.)
	fill.light_energy = .82
	fill.light_cull_mask = 1 << (ServiceSetProp.DEVICE_LAYER - 1)
	fill.shadow_enabled = false
	_move_bot(0.0)
	set_exploration(true, true)
	_update_hint()

func _apply_date() -> void:
	var words := _date_entry.text.strip_edges().split(" ", false)
	if words.size() != 2:
		_invalid_date()
		return
	var fields := words[0].split("-")
	var hm := words[1].split(":")
	var ordinal: int = manager.schedule.ordinal_of(words[0])
	if fields.size() != 3 or hm.size() != 2 or not hm[0].is_valid_int() or not hm[1].is_valid_int() or ordinal < 0:
		_invalid_date()
		return
	var pos := ordinal * 1440.0 - preview_clock.epoch_minutes
	var hour := int(hm[0])
	var minute := int(hm[1])
	if pos < 0 or pos >= preview_clock.YEAR_MINUTES or hour < 0 or hour > 23 or minute < 0 or minute > 59:
		_invalid_date()
		return
	_touring = false
	_sky_index = -1
	_sky_picker.select(0)
	manager.forced_phenomena.clear()
	preview_clock.seek(pos + hour * 60 + minute)
	_published_position = INF
	refresh_weather()
	_roof_menu(false)

func _invalid_date() -> void:
	_validation.text = "Choose November 10, 1928 through November 9, 1929. Use a 24-hour time."

func _visit_stop(index: int, hold_phenomenon := false) -> void:
	_sky_index = index
	var stop := _stops[index]
	manager.forced_phenomena.clear()
	preview_clock.seek(stop.minute)
	# A chosen sky event holds while the user explores. Emergence follows its
	# dated animation progress, which the calendar occurrence supplies.
	if hold_phenomenon and stop.has("id") and stop.id != "emergence":
		manager.force_phenomenon(stop.id, 1.0, rad_to_deg(float(stop.bearing)))
	if stop.get("id", "") == "aurora":
		# The surveyed northern sky station faces the open horizon beyond the
		# two roof bulkheads; the curtains rise from this low northern sector.
		player.global_position = world.adapter.root.to_global(Vector3(-11., 19.33, 6.))
		player.velocity = Vector3.ZERO
	_published_position = INF
	refresh_weather()
	if stop.has("bearing"):
		var a := float(stop.bearing)
		var aim := Vector3(sin(a), 0.0, -cos(a))
		if stop.id in ["halo_22", "sun_dogs", "circumhorizontal_arc", "circumzenithal_arc", "green_flash", "crepuscular_rays", "anticrepuscular_rays", "rainbow", "glory"]:
			var solar: Variant = manager.sky.get_shader_parameter("sun_direction")
			if solar is Vector3 and solar.length_squared() > .01:
				aim = solar.normalized()
				if stop.id in ["anticrepuscular_rays", "rainbow", "glory"]:
					aim = -aim
		player.global_rotation.y = atan2(-aim.x, -aim.z)
		player.camera.rotation = Vector3(clampf(asin(aim.y) + (.30 if stop.id == "aurora" else .16), -.08, 1.25), 0., 0.)
	_sky_flash_left = 0.0
	_sky_picker.select(index)
	_sky_picker.ensure_current_is_visible()

func _begin_tour() -> void:
	if _stops.is_empty():
		return
	_touring = true
	_tour_left = TOUR_SECONDS
	_sky_speed = 12.0
	_speed_picker.select(SPEEDS.find(12.0))
	_visit_stop(0)
	_roof_menu(false)

func _move_bot(delta: float) -> void:
	if not is_instance_valid(_bot):
		return
	_flight += delta
	var observer: Vector3 = world.adapter.root.to_local(player.global_position)
	var lead := observer + _flight_lead * 1.8 + _flight_lead.cross(Vector3.UP) * .35
	var center := Vector3(clampf(lead.x, -14., 14.), DECK_Y + 1.55, clampf(lead.z, -11.5, 10.))
	if _touring or _scoping:
		center = observer + Vector3.UP * 1.7 + world.adapter.root.global_basis.inverse() * player.camera.global_basis.z * 2.8
	var drift := Vector3(sin(_flight * .52) * .85, sin(_flight * 1.23) * .15, sin(_flight * .82) * .32)
	var dest: Vector3 = world.adapter.root.to_global(center + drift)
	_bot.global_position = dest if delta == 0 else _bot.global_position.lerp(dest, 1.0 - exp(-delta * 2.1))
	var eye := player.camera.global_position
	eye.y = _bot.global_position.y + .04
	if eye.distance_squared_to(_bot.global_position) > .01:
		_bot.look_at(eye, Vector3.UP, true)

func _aim_score(node: Node3D, height: float, distance: float) -> float:
	if not is_instance_valid(node):
		return -1.
	var offset := node.global_position + Vector3.UP * height - player.camera.global_position
	if offset.length() > distance or offset.length_squared() < .0001:
		return -1.
	return (-player.camera.global_basis.z).dot(offset.normalized())

func _aimed_instrument() -> Node3D:
	var scope_score := _aim_score(_scope, 1.1, 2.8)
	var bot_score := _aim_score(_bot, 0., 4.5)
	if maxf(scope_score, bot_score) <= .78:
		return null
	return _scope if scope_score > bot_score else _bot

func _roof_menu(open: bool) -> void:
	if open:
		_touring = false
		_roof_panel.show()
		var d := preview_clock.local_datetime()
		_date_entry.text = "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]
		_validation.text = ""
	else:
		_roof_panel.hide()
	set_exploration(not open, not open)
	if _touring:
		player.set_physics_process(false)
	_update_hint()

func update_label() -> void:
	if is_instance_valid(label):
		var d := preview_clock.local_datetime()
		var hour := int(d.hour) % 12
		label.text = "%s %d, %d   |   %d:%02d %s\n%s" % [CampaignWeather.MONTHS[int(d.month) - 1],
			d.day, d.year, 12 if hour == 0 else hour, d.minute, "AM" if int(d.hour) < 12 else "PM",
			str(manager.atmosphere_state.get("scenario_label", ""))]

func _update_hint() -> void:
	if _roof_panel.visible:
		_roof_hint.text = ""
	elif _scoping:
		_roof_hint.text = "Telescope   |   Mouse to aim   |   Wheel to magnify   |   E to leave"
	elif _touring:
		_roof_hint.text = "%s    |    %d / %d\nE to leave tour" % [_stops[_sky_index].title, _sky_index + 1, _stops.size()]
	elif _aimed_instrument() == _scope:
		_roof_hint.text = "E   Look through telescope"
	elif _aimed_instrument() == _bot:
		_roof_hint.text = "E   Speak to Vantry\nWASD to walk   |   Space to jump over the front parapet"
	else:
		var place: Vector3 = world.adapter.root.to_local(player.global_position)
		_roof_hint.text = "Space   Jump to the street" if place.z < -10.5 else "Meet Vantry to change the sky   |   Telescope at the front parapet"

func rotate_view(motion: Vector2) -> void:
	super(motion)
	if _scoping:
		player.camera.global_position = _scope.to_global(Vector3(0, 1.50, -.76))

func _set_scope(active: bool) -> void:
	_scoping = active
	player.set_physics_process(not active)
	player.velocity = Vector3.ZERO
	if active:
		_scope_eye_home = player.camera.position
		# Place the optical centre just outside the objective glass.
		player.global_rotation.y = _scope.global_rotation.y
		player.camera.global_position = _scope.to_global(Vector3(0, 1.50, -.76))
		player.camera.rotation.x = .17
	else:
		player.camera.position = _scope_eye_home
	player.camera.fov = _scope_fov if active else 78.0
	_update_hint()

func _finish_roof() -> void:
	roof_active = false
	_touring = false
	overlay.hide()
	if is_instance_valid(_bot_carrier):
		_bot_carrier.set_capture_hidden(true)
		_bot_carrier.end_story_world(self)
		_bot_carrier.release_story_absence(self)
	if is_instance_valid(_bot) and _bot.get_parent() == world.adapter.root:
		_bot.hide()
	drop_requested.emit()

func _process(delta: float) -> void:
	if not ready_for_input or not roof_active or _closing:
		return
	_move_bot(delta)
	var pos: Vector3 = world.adapter.root.to_local(player.global_position)
	if pos.z < FRONT_Z - .05:
		_finish_roof()
		return
	if pos.y < DECK_Y - .3 or absf(pos.x) > 15.7 or pos.z > 11.7:
		player.global_position = world.adapter.root.to_global(_ground_home)
		player.velocity = Vector3.ZERO
	elif player.is_on_floor() and pos.y >= DECK_Y - .1 and absf(pos.x) < 15.1 and pos.z < 11.0 and pos.z > -11.6:
		_ground_home = pos
	if not pointer:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		rotate_view(look * delta * (0.3 if _scoping else 2.0))
	if _touring:
		_tour_left -= delta
		if _tour_left <= 0.0:
			_tour_left = TOUR_SECONDS
			_visit_stop((_sky_index + 1) % _stops.size())
	preview_clock.seek(preview_clock.position_minutes + _sky_speed * delta / 60.0)
	tick_left -= delta
	if tick_left <= 0.0:
		tick_left = .15
		refresh_weather()
		_update_hint()
	if _sky_index >= 0 and bool(_stops[_sky_index].get("flash", false)):
		_sky_flash_left -= delta
		if _sky_flash_left <= 0.0:
			_sky_flash_left = 3.0
			manager.trigger_flash(3, _stops[_sky_index].slot)
			manager._push_spectacle()

func _input(event: InputEvent) -> void:
	if not ready_for_input or not roof_active or _closing:
		return
	if event is InputEventMouseMotion and mouse_look:
		rotate_view(event.relative * .002 * (_scope_fov / 78.0 if _scoping else 1.0))
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and _scoping and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scope_fov = clampf(_scope_fov * (.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25), 3.0, 28.0)
			player.camera.fov = _scope_fov
			get_viewport().set_input_as_handled()
			return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		if _scoping:
			_set_scope(false)
		else:
			_roof_menu(not _roof_panel.visible)
		get_viewport().set_input_as_handled()
		return
	if _roof_panel.visible:
		return
	var interact := key != null and key.pressed and not key.echo and key.physical_keycode == KEY_E
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		interact = true
	if interact:
		if _scoping:
			_set_scope(false)
		elif _touring:
			_touring = false
			player.set_physics_process(true)
			_update_hint()
		elif _aimed_instrument() == _scope:
			_set_scope(true)
		elif _aimed_instrument() == _bot:
			_roof_menu(true)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_input and roof_active and not _closing:
		if _scoping:
			_set_scope(false)
		_roof_menu(true)
