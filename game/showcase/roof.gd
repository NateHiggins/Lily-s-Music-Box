extends "res://scripts/building/roof_weather_preview.gd"
## Standalone showcase only. The preview owns the detached year and the camera.
signal drop_requested
signal arcade_requested
var programme: Dictionary = preload("res://showcase/programme.gd").current()

const DECK_Y := 19.2
const FRONT_Z := -12.35
const FRONT_JUMP_ZONE_Z := -10.5
const SCOPE_AT := Vector3(-1.5, 19.355, -10.2)
const SPEEDS := [-3600.0, -60.0, 0.0, 1.0, 12.0, 60.0, 3600.0, 86400.0]
const SPEED_LABELS := ["Back 1 hour each second", "Back 1 minute each second", "Stop time",
	"Normal speed", "12× faster", "1 minute each second", "1 hour each second", "1 day each second"]
const TOUR_SECONDS := 9.0
const OPENING_MINUTE := 18 * 60 + 10
# The guided programme mixes actual calendar weather, optics and astronomy.
# The rest of the catalogue follows once, without replaying the opening.
const REEL := ["aurora", "nacreous", "halo_22", "pileus", "mammatus",
	"tornado", "spider_lightning", "rainbow", "Snow", "volcanic_lightning",
	"moon", "lunar", "emergence", "star_god", "crepuscular_rays"]
# Vertical field, camera elevation in degrees. A high cloud and a distant
# funnel occupy very different parts of the dome. Unlisted formations use
# an open landscape composition.
const FRAMES := {
	"aurora": Vector2(74,23), "steve": Vector2(62,64),
	"mammatus": Vector2(74,43), "asperitas": Vector2(73,39),
	"fallstreak_hole": Vector2(66,42), "virga": Vector2(57,23),
	"red_sprite": Vector2(27,9), "blue_jet": Vector2(26,9),
	"gigantic_jet": Vector2(30,10), "elves": Vector2(38,12),
	"tornado": Vector2(41,9), "waterspout": Vector2(38,8),
	"noctilucent": Vector2(45,13), "nacreous": Vector2(44,13),
	"light_pillars": Vector2(52,10), "green_flash": Vector2(19,3),
	"fata_morgana": Vector2(27,4), "Fog": Vector2(45,3),
	"Snow": Vector2(54,4), "Rain": Vector2(48,5), "Hail": Vector2(56,5),
	"Frog fall": Vector2(67,15), "Blood rain": Vector2(59,10),
	"Thunderstorm": Vector2(60,12), "Coastal cyclone": Vector2(57,9),
	"star_god": Vector2(54,21), "emergence": Vector2(35,28)
}
const SKY_ROWS_HEIGHT := 158.0
const SUN_RADIUS := 0.004653 # 0.2666 degrees in radians
# A calendar weather stop keeps its title on screen only while that weather is
# actually present; these read the live conditions the sky is drawn from.
const STOP_WEATHER := {"Rain": "rain_intensity", "Snow": "snowing", "Hail": "hailing",
	"Thunderstorm": "thunderstorm", "Fog": "foggy"}
const FOG_LOOK := Vector3(-.9994, .035, -.0349) # the opening's Manhattan bearing, at the skyline

var roof_active := true
var _touring := false
var _tour_left := 0.0
var _tour_title := Label.new()
var _tour_duration := TOUR_SECONDS
var _tour_field := 78.
var _tour_free := false
var _tour_rate := 12.
var _sky_speed := 1.0
var _sky_index := -1
var _stops: Array[Dictionary] = []
var _roof_panel: PanelContainer
var _menu_columns: GridContainer
var _menu_content: VBoxContainer
const TRAVEL_SECONDS := 2.35
var _menu_speed := 1.0
var _travel_age := -1.0
var _travel_waiting := false
var _travel_start := 0.0
var _travel_target := 0.0
var _travel_stop := -1
var _vantry := preload("res://showcase/roof_vantry.gd").new()
var _roof_hint: Label
var _edge_intent := 0.0
var _jump_beacon := Label.new()
var _sky_picker: ItemList
var preview_tip := Label.new()
var _scope_rain_home := false
var _scope_near_home := .035
var _view_stop: Button
var _speed_picker: OptionButton
var _month_picker: OptionButton
var _day: SpinBox
var _hour: SpinBox
var _minute: SpinBox
var _period: OptionButton
var _tour_button: Button
var _date_button: Button
var _speed_before_tour := 1.0
var _pad_hints := false
var _flight := 0.0
var _flight_lead := Vector3.FORWARD
var _bot: Node3D
var _bot_carrier: Node
var _scope: Node3D
var _scope_mask: ColorRect
var _solar_level := 0.0
var _reel_size := 0
var _tour_all := false
var _tour_done := false
var _stop_when := ""
var _fog_level := 0.0
var _tour_voice: AudioStreamPlayer
var _tour_caption: VantrySubtitle
var _tour_lines: Dictionary = {}
var _remarks: Node
var _scoping := false
var _hint_target: Node3D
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
	_scope_mask = ColorRect.new()
	overlay.add_child(_scope_mask)
	_scope_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var optic := Shader.new()
	optic.code = """shader_type canvas_item;
uniform sampler2D city_view : hint_screen_texture, filter_linear, repeat_disable;
void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5)) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(p);
	float edge = smoothstep(0.435, 0.46, r);
	float rim = 1.0 - smoothstep(0.001, 0.0025, abs(r - 0.455));
	// Four etched marks leave the centre clear for small stars.
	vec2 a = abs(p);
	float tick = (1.0 - smoothstep(0.0007, 0.0017, min(a.x, a.y)))
			* smoothstep(0.005, 0.007, r) * (1.0 - smoothstep(0.012, 0.014, r));
	vec3 brass = vec3(0.66, 0.55, 0.36);
	// The glass magnifies without tinting the night sky.
	vec3 image = texture(city_view, SCREEN_UV).rgb;
	vec3 housing = mix(vec3(0.012,0.014,0.018), vec3(0.32,0.23,0.13), rim);
	COLOR = vec4(mix(mix(image,housing,edge),brass,tick*.64),1.0);
}"""
	var eyepiece := ShaderMaterial.new()
	eyepiece.shader = optic
	_scope_mask.material = eyepiece
	_scope_mask.hide()
	_roof_hint = Label.new()
	overlay.add_child(_roof_hint)
	preload("res://showcase/world_prompt.gd").mount(_roof_hint)
	_roof_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_roof_hint.offset_bottom = -18
	_roof_hint.offset_top = -84
	_roof_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roof_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_roof_hint.add_theme_constant_override("outline_size", 6)
	_roof_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_jump_beacon)
	_jump_beacon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jump_beacon.add_theme_font_size_override("font_size",22)
	_jump_beacon.add_theme_color_override("font_color",Color("#ffe094"))
	_jump_beacon.add_theme_constant_override("outline_size",7)
	_jump_beacon.hide()
	overlay.add_child(_tour_title)
	_tour_title.position = Vector2(28,22)
	_tour_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tour_title.add_theme_font_size_override("font_size",19)
	_tour_title.add_theme_color_override("font_color",Color("#ffedc7"))
	_tour_title.add_theme_constant_override("outline_size",5)
	_tour_title.hide()
	_roof_panel = PanelContainer.new()
	overlay.add_child(_roof_panel)
	_roof_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#111824f6")
	skin.content_margin_left = 22
	skin.content_margin_right = 22
	skin.content_margin_top = 16
	skin.content_margin_bottom = 16
	skin.border_color = Color("#49d4ce")
	skin.border_width_left = 3
	_roof_panel.add_theme_stylebox_override("panel", skin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_roof_panel.add_child(scroll)
	var box := VBoxContainer.new()
	_menu_content = box
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	scroll.add_child(box)
	var title := Label.new()
	title.text = "VANTRY    •    SKY TOUR"
	title.add_theme_color_override("font_color", Color("#8ef4e2"))
	box.add_child(title)
	label = Label.new()
	box.add_child(label)
	var columns := GridContainer.new()
	_menu_columns = columns
	columns.columns = 2
	columns.add_theme_constant_override("h_separation", 14)
	columns.add_theme_constant_override("v_separation", 12)
	box.add_child(columns)
	var travel := VBoxContainer.new()
	travel.custom_minimum_size.x = 202
	columns.add_child(travel)
	var calendar_label := Label.new()
	calendar_label.text = "Pick a day and time"
	calendar_label.tooltip_text = "From November 10, 1928 to November 9, 1929"
	_sky_heading(travel, calendar_label, true)
	var date_range := Label.new()
	date_range.text = "10 Nov 1928 — 9 Nov 1929"
	date_range.add_theme_color_override("font_color", Color("#adbabc"))
	date_range.add_theme_font_size_override("font_size", 14)
	travel.add_child(date_range)
	var date_row := HBoxContainer.new()
	travel.add_child(date_row)
	_month_picker = OptionButton.new()
	for i in 13:
		var month := (10 + i) % 12 + 1
		var year := 1928 if i < 2 else 1929
		_month_picker.add_item("%s %d" % [CampaignWeather.MONTHS[month - 1], year])
	date_row.add_child(_month_picker)
	_day = _number(date_row, 1, 31, "Day of month")
	_month_picker.item_selected.connect(_limit_days)
	var clock_row := HBoxContainer.new()
	travel.add_child(clock_row)
	_hour = _number(clock_row, 1, 12, "Hour")
	var colon := Label.new()
	colon.text = ":"
	clock_row.add_child(colon)
	_minute = _number(clock_row, 0, 59, "Minute")
	_minute.value_changed.connect(func(_value): _pad_minute.call_deferred())
	_minute.get_line_edit().focus_exited.connect(_pad_minute.call_deferred)
	_period = OptionButton.new()
	_period.add_item("AM")
	_period.add_item("PM")
	clock_row.add_child(_period)
	_date_button = _add_button(travel, "Go to this time", _apply_date)
	var speed_label := Label.new()
	speed_label.text = "How fast should time go?"
	travel.add_child(speed_label)
	_speed_picker = OptionButton.new()
	for description: String in SPEED_LABELS:
		_speed_picker.add_item(description)
	_speed_picker.tooltip_text = "Go back, stop or speed up."
	_speed_picker.select(SPEEDS.find(1.0))
	travel.add_child(_speed_picker)
	_speed_picker.item_selected.connect(func(i: int): _sky_speed = SPEEDS[i])
	_tour_button = _add_button(travel, "Start the sky tour", _begin_tour)
	var hub := _add_button(travel, "Visit Vantry Arcade", _visit_hub)
	hub.tooltip_text = programme.edition+"   ·   Harukiya and the arcade"
	_tour_button.tooltip_text = "See 15 skies in about 3 minutes. You can stop at any time."
	var tour_skin := StyleBoxFlat.new()
	tour_skin.bg_color = Color("#acdcd4")
	tour_skin.content_margin_top = 5
	tour_skin.content_margin_bottom = 5
	_tour_button.add_theme_stylebox_override("normal", tour_skin)
	_tour_button.add_theme_color_override("font_color", Color("#112726"))
	_tour_button.add_theme_color_override("font_focus_color", Color("#183735"))
	var sky := VBoxContainer.new()
	columns.add_child(sky)
	var catalogue_label := Label.new()
	catalogue_label.text = "Pick a sky"
	_sky_heading(sky, catalogue_label, false)
	preview_tip.text = "Enter or View   •   Go there"
	preview_tip.add_theme_font_size_override("font_size", 14)
	preview_tip.add_theme_color_override("font_color", Color("#adbabc"))
	sky.add_child(preview_tip)
	_collect_stops()
	_sky_picker = ItemList.new()
	_sky_picker.custom_minimum_size = Vector2(302, 158)
	_sky_picker.focus_mode = Control.FOCUS_ALL
	_sky_picker.allow_reselect = true
	_sky_picker.tooltip_text = "Pick a sky to see it. Esc or B takes you back."
	for stop: Dictionary in _stops:
		_sky_picker.add_item(stop.title)
	sky.add_child(_sky_picker)
	_sky_picker.select(0)
	_sky_picker.item_activated.connect(_view_weather)
	_view_stop = Button.new()
	_view_stop.text = "View this sky"
	sky.add_child(_view_stop)
	_view_stop.pressed.connect(_view_selected_weather)
	var actions := HFlowContainer.new()
	box.add_child(actions)
	_add_button(actions, "Back to roof", _return_to_roof)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(gap)
	if has_method("show_park_guide"):
		_add_button(actions, "How to play", Callable(self, "show_park_guide"))
	_add_button(actions, "Settings", Callable(self, "show_controls"))
	_add_button(actions, "Quit game", Callable(self, "confirm_quit"))
	_roof_panel.hide()
	get_viewport().size_changed.connect(_fit_roof_menu)
	_fit_roof_menu.call_deferred()

# Painted signs for the two ways to travel. The narrow layout keeps
# each sign with its own column when the columns stack.
func _sky_heading(parent: Control, caption: Label, clock: bool) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var sign := Control.new()
	sign.custom_minimum_size = Vector2(34, 26)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sign)
	row.add_child(caption)
	sign.draw.connect(_paint_sky_sign.bind(sign, clock))


func _paint_sky_sign(sign: Control, clock: bool) -> void:
	var centre := Vector2(16., sign.size.y * .5)
	var gold := Color("ffce75")
	var mint := Color("8ef4e2")
	var ink := Color("122333")
	if clock:
		sign.draw_circle(centre, 11., gold, true, -1., true)
		sign.draw_circle(centre, 9., ink, true, -1., true)
		for i in 4:
			sign.draw_circle(centre + Vector2.UP.rotated(i * PI * .5) * 7., 1., mint)
		sign.draw_line(centre, centre + Vector2(0, -5), gold, 2., true)
		sign.draw_line(centre, centre + Vector2(5, 3), gold, 2., true)
		return
	var sun := centre + Vector2(-6, -3)
	for i in 8:
		var ray := Vector2.UP.rotated(i * PI * .25)
		sign.draw_line(sun + ray * 7., sun + ray * 9., gold, 1.5, true)
	sign.draw_circle(sun, 5., gold, true, -1., true)
	for puff in [Vector3(-5, 5, 4), Vector3(2, 2, 7), Vector3(10, 5, 4)]:
		sign.draw_circle(centre + Vector2(puff.x, puff.y), puff.z, mint, true, -1., true)
	sign.draw_rect(Rect2(centre + Vector2(-5, 4), Vector2(15, 5)), mint)


func _fit_roof_menu() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var narrow := get_window().size.x < 850 or visible_size.x < 940.
	_menu_columns.columns = 1 if narrow else 2
	var zoom := clampf(940.0 / maxf(1.0, get_window().size.x), 1.0, 1.5) if narrow else 1.0
	var margin := 14.0 if narrow else 28.0
	var extent := (visible_size - Vector2.ONE * margin * 2.) / zoom
	_roof_panel.scale = Vector2.ONE * zoom
	var wanted := _menu_content.get_combined_minimum_size() + Vector2(60., 36.)
	_roof_panel.size = Vector2(minf(extent.x, wanted.x), minf(extent.y, wanted.y))
	_roof_panel.position = Vector2(margin, maxf(margin, (visible_size.y - _roof_panel.size.y * zoom) * .5))
	if _fit_sky_rows():
		_fit_roof_menu.call_deferred()

## Sizes the weather list to a whole number of rows so no title is cut in half.
## Returns true when the height changed and the panel needs fitting again.
func _fit_sky_rows() -> bool:
	if _sky_picker.item_count < 2:
		return false
	var pitch := _sky_picker.get_item_rect(1).position.y - _sky_picker.get_item_rect(0).position.y
	if pitch < 4.0:
		# Item rows are measured on the list's first draw; fit again after it.
		if _roof_panel.visible and not get_tree().process_frame.is_connected(_fit_roof_menu):
			get_tree().process_frame.connect(_fit_roof_menu, CONNECT_ONE_SHOT)
		return false
	var panel := _sky_picker.get_theme_stylebox("panel")
	var chrome := panel.get_margin(SIDE_TOP) + panel.get_margin(SIDE_BOTTOM) if panel != null else 0.0
	var rows := maxi(3, floori((SKY_ROWS_HEIGHT - chrome) / pitch))
	var height := rows * pitch + chrome
	if is_equal_approx(_sky_picker.custom_minimum_size.y, height):
		return false
	_sky_picker.custom_minimum_size.y = height
	return true

func _return_to_roof() -> void:
	var chosen_speed := _sky_speed
	_roof_menu(false)
	_sky_speed = chosen_speed
	_speed_picker.select(SPEEDS.find(chosen_speed))

func _add_button(box: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	box.add_child(button)
	button.pressed.connect(action)
	return button

func _pad_minute() -> void:
	var edit := _minute.get_line_edit()
	if not edit.has_focus(): edit.text = "%02d"%int(_minute.value)

func _number(parent: Control, low: int, high: int, hint: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.tooltip_text = hint
	spin.alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin.custom_minimum_size.x = 62
	parent.add_child(spin)
	return spin

func _limit_days(index: int) -> void:
	var month := (10 + index) % 12 + 1
	_day.min_value = 10 if index == 0 else 1
	_day.max_value = 9 if index == 12 else CampaignClock._days_in_month(1928 if index < 2 else 1929, month)

func _view_selected_weather() -> void:
	var selected := _sky_picker.get_selected_items()
	if not selected.is_empty():
		_view_weather(selected[0])

func _view_weather(index: int) -> void:
	if index >= 0 and index < _stops.size():
		_touring = false
		_roof_menu(false, true)
		_request_travel(float(_stops[index].minute), index, true)

func _request_travel(target: float, stop: int, press: bool) -> void:
	_travel_stop = stop
	_travel_target = _arrival(_stops[stop]) if stop >= 0 else target
	_travel_waiting = press
	_travel_age = -1.0
	if press:
		_vantry.press_enter(_depart)
	else:
		_vantry.cancel_activation()
		_depart()
	_update_hint()

func _cancel_travel() -> void:
	_vantry.cancel_activation()
	_travel_waiting = false
	_travel_age = -1.0

func _depart() -> void:
	if not roof_active or _closing:
		return
	_travel_waiting = false
	_hush_tour()
	_travel_start = preview_clock.position_minutes
	_travel_age = 0.0
	_sky_index = -1
	manager.forced_phenomena.clear()
	_update_hint()

func _advance_travel(delta: float) -> void:
	_travel_age += delta
	var fraction := clampf(_travel_age / TRAVEL_SECONDS, 0.0, 1.0)
	if fraction >= 1.0:
		_travel_age = -1.0
		if _travel_stop >= 0:
			_visit_stop(_travel_stop, true)
		else:
			preview_clock.seek(_travel_target)
			refresh_weather()
		_update_hint()
		return
	# Compress the trip to one continuous solar arc. Change the calendar date
	# once, at peak speed, instead of sampling a different storm every frame.
	var eased := smoothstep(0.,1.,fraction)
	var span := _travel_target - _travel_start
	var arc := fposmod(span + 720.,1440.) - 720.
	if not _touring:
		arc = signf(span)*minf(absf(span),fmod(absf(span),1440.)+1440.)
	var days := span - arc if fraction>=.5 else 0.
	preview_clock.seek(_travel_start + days + arc*eased)

func _collect_stops() -> void:
	# Use the dated native calendar for precipitation and the authored optimum
	# time and azimuth for every spectacle, including the rare electrical events.
	CampaignWeather.load_calendar()
	var best := {}
	for date_key: String in CampaignWeather._dates:
		var day: Dictionary = CampaignWeather._days[date_key]
		for frame: Dictionary in day.frames:
			var minute := int(frame.minute)
			var choices := {"Rain": float(frame.rain_mm), "Snow": float(frame.snowfall_cm),
				"Hail": float(frame.hail), "Coastal cyclone": float(frame.cyclone),
				"Fog": 1.0 if int(frame.weather_code) in [45, 48] else 0.0,
				"Thunderstorm": 1.0 if int(frame.weather_code) >= 95 else 0.0}
			for title: String in choices:
				# Snow reads against the night lights. Keep the daylight window
				# for the other precipitation and visibility records.
				if title != "Snow" and (minute < 420 or minute > 1100):
					continue
				if float(choices[title]) > float(best.get(title, {}).get("strength", 0.0)):
					best[title] = {"title": title, "strength": choices[title],
						"minute": manager.schedule.ordinal_of(date_key) * 1440.0 + minute - preview_clock.epoch_minutes}
	var fog := _daylight_fog()
	if not fog.is_empty():
		best["Fog"] = fog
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
		var caption := str(fact.label)
		_stops.append({"id": id, "title": caption.left(1).to_upper() + caption.substr(1),
			"minute": (float(entry.start) + float(entry.end)) * .5 - preview_clock.epoch_minutes,
			"bearing": float(entry.bearing), "slot": int(fact.slot), "flash": bool(fact.get("flash", false))})

	# Two dates on the existing Queens ephemeris. No synthetic Moon or phase.
	_stops.append({"title":"October moon","subject":"moon",
		"minute":manager.schedule.ordinal_of("1929-10-19")*1440.+1220.-preview_clock.epoch_minutes})
	_stops.append({"title":"Lunar eclipse","subject":"lunar",
		"minute":manager.schedule.ordinal_of("1928-11-27")*1440.+240.-preview_clock.epoch_minutes})
	var opening: Array[Dictionary] = []
	for key in REEL:
		for i in _stops.size():
			var stop := _stops[i]
			if stop.get("id",stop.get("subject",stop.title))==key:
				opening.append(_stops.pop_at(i))
				break
	_reel_size = opening.size()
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
	var station := preload("res://showcase/observatory.gd").new()
	station.name = "Observatory"
	deck.add_child(station)
	manager.sky.set_shader_parameter("showcase_fog", _fog_level)
	station.install(manager.sky, world.get_node_or_null("CityShells/QueensboroBridge") as Node3D)
	_bot_carrier = world.service_set_carrier
	if _bot_carrier.acquire_story_absence(self) and _bot_carrier.begin_story_world(self):
		_bot_carrier.set_capture_hidden(false)
		_bot = _bot_carrier.motion
		_bot_carrier.rig.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.7), Vector3.ZERO)
		_bot_carrier.rig.set_process(true)
		_bot_carrier.rig.process_mode = Node.PROCESS_MODE_ALWAYS
		_bot_carrier.rig.display.set_expression("grinning")
		_bot_carrier.rig.temporal_register.campaign_clock = preview_clock
		_bot_carrier.rig.temporal_register.refresh_campaign_date(0., true)
		_vantry.bind(_bot_carrier.rig)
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
	player.camera.rotation = Vector3(.15, 0., 0.)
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
	for spin: SpinBox in [_day, _hour, _minute]:
		spin.apply()
	var index := _month_picker.selected
	var year := 1928 if index < 2 else 1929
	var month := (10 + index) % 12 + 1
	var ordinal := CampaignClock._ordinal(year, month, int(_day.value))
	var pos := ordinal * 1440.0 - preview_clock.epoch_minutes
	var hour := int(_hour.value) % 12 + 12 * _period.selected
	var minute := int(_minute.value)
	_touring = false
	_sky_picker.select(0)
	_roof_menu(false, true)
	_request_travel(pos + hour * 60 + minute, -1, true)

## The calendar's only fog falls overnight (7-8 January 1929), where a dark
## sky hides it. The engine keeps a frame's weather until halfway to the next
## frame, so the same episode is shown at its lightest truthful minute, and the
## guided tour holds inside that window. Manual viewing follows the selected speed.
func _daylight_fog() -> Dictionary:
	var timeline: Array[Vector2] = []
	for date_key: String in CampaignWeather._dates:
		var start: float = manager.schedule.ordinal_of(date_key) * 1440.0
		for frame: Dictionary in CampaignWeather._days[date_key].frames:
			timeline.append(Vector2(start + float(frame.minute), float(int(frame.weather_code) in [45, 48])))
	var chosen := {}
	var nearest := INF
	for i in timeline.size() - 1:
		if timeline[i].y < .5:
			continue
		var from := timeline[i].x
		var until := (from + timeline[i + 1].x) * .5 - 20.0
		var noon := floorf(until / 1440.0) * 1440.0 + 720.0
		var at := clampf(noon, from, until)
		if absf(at - noon) < nearest and until > from:
			nearest = absf(at - noon)
			chosen = {"title": "Fog", "strength": 1.0, "minute": at - 25.0 - preview_clock.epoch_minutes,
				"hold_until": until - preview_clock.epoch_minutes, "look": FOG_LOOK}
	return chosen

## True while the chosen stop's sky is really what is showing.
func _stop_holds() -> bool:
	if _sky_index < 0 or _sky_index >= _stops.size():
		return false
	var stop := _stops[_sky_index]
	if stop.has("id"):
		return true # a held phenomenon is forced for as long as it is chosen
	var key := str(STOP_WEATHER.get(stop.title, ""))
	if key.is_empty():
		return absf(preview_clock.position_minutes - float(stop.minute)) < 60.0
	var value: Variant = manager.current.get(key, false)
	return float(value) > .01 if value is float else bool(value)

func _update_fog(delta: float) -> void:
	var wanted := 1.0 if _stop_holds() and _stops[_sky_index].title == "Fog" else 0.0
	_fog_level = move_toward(_fog_level, wanted, delta / 1.5)
	if manager.sky != null:
		manager.sky.set_shader_parameter("showcase_fog", _fog_level)

func _speak_tour_stop() -> void:
	_hush_tour()
	if not _touring or _sky_index < 0:
		return
	var id := str(_stops[_sky_index].get("id",_stops[_sky_index].get("subject","")))
	if _tour_voice == null:
		_tour_voice = AudioStreamPlayer.new()
		_tour_voice.bus = &"Dialogue"
		add_child(_tour_voice)
		_tour_caption = VantrySubtitle.new()
		add_child(_tour_caption)
		_tour_caption.layer = 181
		_tour_lines = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/scope_lines.json"))
	var path := "res://showcase/scope_voice/%s.ogg" % id
	if id.is_empty() or not _tour_lines.has(id) or not FileAccess.file_exists(path):
		return
	var clip := AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if clip == null:
		return
	_tour_caption.show_words(str(_tour_lines[id]))
	# show_words applies the shared accessibility settings first.
	for row in [_tour_caption._speaker,_tour_caption._line]:
		row.add_theme_constant_override("outline_size",7)
		row.add_theme_color_override("font_color",Color("#fff4d9"))
		if not row.has_theme_stylebox_override("normal"):
			var backing := StyleBoxFlat.new()
			backing.bg_color = Color("#150e209f")
			row.add_theme_stylebox_override("normal",backing)
	_tour_voice.stream = clip
	_tour_voice.play()

func _hush_tour() -> void:
	if _tour_voice != null:
		_tour_voice.stop()
		_tour_caption.clear()

func _arrival(stop: Dictionary) -> float:
	# Start just before totality so the native emergence and exit play through.
	return float(stop.minute) - (9. if _touring and stop.get("id","")=="star_god" else 0.)

func _visit_stop(index: int, hold_phenomenon := false) -> void:
	_sky_index = index
	var stop := _stops[index]
	manager.forced_phenomena.clear()
	preview_clock.seek(_arrival(stop))
	# A chosen sky event holds while the user explores. Emergence follows its
	# dated animation progress, which the calendar occurrence supplies.
	if hold_phenomenon and stop.has("id") and stop.id != "emergence":
		manager.force_phenomenon(stop.id, 1.0, rad_to_deg(float(stop.bearing)))
	_published_position = INF
	refresh_weather()
	_frame_sky(stop)
	_sky_flash_left = 0.0
	_stop_when = _when_text()
	_speak_tour_stop()
	_sky_picker.select(index)
	_sky_picker.ensure_current_is_visible()

# Poster trips persist on the street. A set called directly in the bar
# borrows its date for the music and gives the visitor their own sky back.
var borrowed_sky := {}
var booked_show := ""
var bill_elapsed := -1.
var bill_start := 0.
var bill_target := 0.
const BILL_SECONDS := 1.45

func concert_minute(id: String) -> float:
	var night: Array = preload("res://showcase/programme.gd").NIGHTS[id]
	var hm := str(night[1]).split(":")
	return manager.schedule.ordinal_of(night[0])*1440. + int(hm[0])*60 + int(hm[1]) - preview_clock.epoch_minutes

func book_show(id: String) -> void:
	booked_show = id
	bill_start = preview_clock.position_minutes
	bill_target = concert_minute(id)
	bill_elapsed = 0.
	_sky_index = -1
	manager.forced_phenomena.clear()
	_published_position = INF

func _advance_bill(delta: float) -> void:
	bill_elapsed += delta
	var t := smoothstep(0., BILL_SECONDS, bill_elapsed)
	var arc := wrapf(bill_target-bill_start, -720., 720.)
	var origin := bill_start if t<.5 else bill_target-arc
	preview_clock.seek(origin+arc*t if t<1. else bill_target)
	if t>=1.: bill_elapsed = -1.
	refresh_weather()

func concert_sky(id: String) -> void:
	if bill_elapsed>=0.: _advance_bill(BILL_SECONDS)
	borrowed_sky = {"at":preview_clock.position_minutes, "effects":manager.forced_phenomena.duplicate(true), "index":_sky_index}
	manager.forced_phenomena.clear()
	_sky_index = -1
	preview_clock.seek(concert_minute(id))
	_published_position = INF
	refresh_weather()

func restore_weather() -> void:
	if borrowed_sky.is_empty(): return
	manager.forced_phenomena.clear()
	manager.forced_phenomena.merge(borrowed_sky.effects)
	_sky_index = borrowed_sky.index
	preview_clock.seek(float(borrowed_sky.at))
	borrowed_sky.clear()
	_published_position = INF
	refresh_weather()

func refresh_weather() -> void:
	super()
	# The cyclone grade also desaturates the optical display after the
	# storm. Let the native colour through without changing storm lighting.
	if _touring and _sky_index>=0 and _stops[_sky_index].get("id","")=="rainbow":
		player.camera.get_world_3d().environment.adjustment_saturation = 1.

func _frame_sky(stop: Dictionary) -> void:
	var key := str(stop.get("id",stop.get("subject",stop.title)))
	var bearing := float(stop.get("bearing",deg_to_rad(272.)))
	var aim := Vector3(sin(bearing),0.,-cos(bearing))
	var framing: Vector2 = FRAMES.get(key, Vector2(61,16))
	var pitch := deg_to_rad(framing.y)
	var sun: Vector3 = manager.sky.get_shader_parameter("sun_direction")
	var moon: Vector3 = manager.sky.get_shader_parameter("moon_direction")
	match key:
		"moon", "lunar":
			aim = moon.normalized()
			pitch = asin(clampf(aim.y,-1.,1.))
			framing.x = 40. if key=="moon" else 5.
		"star_god", "green_flash", "nacreous", "noctilucent":
			aim = sun
		"emergence":
			# Native event at half progress, as in sky_spectacle.
			var az := deg_to_rad(lerpf(190.,105.,smoothstep(.05,.9,.5)))
			aim = Vector3(sin(az),0.,-cos(az))
		"halo_22","sun_dogs","circumhorizontal_arc","circumzenithal_arc","crepuscular_rays","iridescence":
			aim = sun
			pitch = clampf(asin(sun.y)+.048,.16,1.35)
			if key=="circumzenithal_arc": pitch = 1.16
			if key=="circumhorizontal_arc": pitch = .45
		"rainbow","glory","anticrepuscular_rays":
			aim = -sun
			pitch = .32 if key=="rainbow" else .15
			framing.x = 73.
		"Snow","Hail","Rain","Blood rain","Frog fall":
			# Keep the observatory and a dark skyline behind near particles.
			aim = FOG_LOOK
	var deck: Node3D = world.adapter.root
	var local := deck.global_basis.inverse()*aim
	# The north-west service hut fills the inner corner. Stand beyond
	# its outer wall, never at the mirrored south-west station.
	var at := Vector3(10. if local.x>0. else -11., DECK_Y+.12, 8. if local.z>0. else -8.)
	if local.x>0. and local.z>0.: at = Vector3(14.35,19.35,10.6)
	if key in ["red_sprite","blue_jet"]: at = Vector3(-11.,19.32,-8.)
	if key=="crepuscular_rays": at = Vector3(-3.,19.29,-9.45)
	if key=="aurora": at = Vector3(-11.,19.33,6.)
	if key in ["tornado","steve","morning_glory","green_flash"]: at = Vector3(-13.,DECK_Y+.12,9.)
	if key in ["Snow","Hail","Rain","Blood rain","Frog fall"]: at = Vector3(-3.,19.29,-9.45)
	player.global_position = deck.to_global(at)
	player.velocity = Vector3.ZERO
	player.global_rotation.y = atan2(-aim.x,-aim.z)
	player.camera.rotation = Vector3(pitch,0.,0.)
	player.reset_physics_interpolation()
	if _touring:
		_tour_field = framing.x
		_tour_left = TOUR_SECONDS
		if key=="star_god": _tour_left = 13.
		if key in ["Rain","Hail","Snow","Fog","Thunderstorm"]: _tour_left = 7.
		_tour_duration = _tour_left
		_tour_rate = 60. if key=="star_god" else 12.
		_tour_free = false
		_move_bot(0.)

func _when_text() -> String:
	var d := preview_clock.local_datetime()
	var hour := int(d.hour) % 12
	return "%d %s %d, %d:%02d %s" % [d.day, CampaignWeather.MONTHS[int(d.month) - 1], d.year,
		12 if hour == 0 else hour, d.minute, "AM" if int(d.hour) < 12 else "PM"]

func _tour_length() -> int:
	return _stops.size() if _tour_all or _reel_size <= 0 else _reel_size

func _begin_tour() -> void:
	if _stops.is_empty():
		return
	_speed_before_tour = _sky_speed
	_touring = true
	_tour_all = false
	_tour_done = false
	_tour_left = TOUR_SECONDS
	_sky_speed = 12.0
	_speed_picker.select(SPEEDS.find(12.0))
	_roof_menu(false, true)
	_request_travel(float(_stops[0].minute), 0, true)

func _end_tour() -> void:
	_cancel_travel()
	_hush_tour()
	_touring = false
	_tour_done = false
	player.camera.fov = 78.
	_published_position = INF
	refresh_weather()
	_sky_speed = _speed_before_tour
	_speed_picker.select(SPEEDS.find(_sky_speed))
	player.set_physics_process(true)
	_update_hint()

func _step_tour(direction: int) -> void:
	_tour_left = TOUR_SECONDS
	var length := _tour_length()
	var current := _travel_stop if _travel_age >= 0.0 or _travel_waiting else _sky_index
	var next := current + direction
	if direction > 0 and next >= length:
		_cancel_travel()
		if _sky_index != current: _visit_stop(current,true)
		_tour_done = true
		_update_hint()
		return
	_tour_done = false
	var index := posmod(next, length)
	_request_travel(float(_stops[index].minute), index, false)
	_update_hint()

func _continue_full_tour() -> void:
	_tour_all = true
	_tour_done = false
	_step_tour(1)

func _move_bot(delta: float) -> void:
	if not is_instance_valid(_bot):
		return
	_flight += delta
	var observer: Vector3 = world.adapter.root.to_local(player.global_position)
	var lead := observer + _flight_lead * lerpf(1.35, 1.8, smoothstep(4., 9., _flight)) + _flight_lead.cross(Vector3.UP) * .35
	var center := Vector3(clampf(lead.x, -14., 14.), DECK_Y + 1.55, clampf(lead.z, -11.5, 10.))
	if _touring or _scoping:
		center = observer + Vector3.UP * 1.7 + world.adapter.root.global_basis.inverse() * player.camera.global_basis.z * 2.8
	var drift := Vector3(sin(_flight * .52) * .85, sin(_flight * 1.23) * .15, sin(_flight * .82) * .32)
	var dest: Vector3 = world.adapter.root.to_global(center + drift)
	if _travel_waiting:
		var cam := player.camera.global_transform
		dest = cam.origin - cam.basis.z * 2.0 + cam.basis.x * .44 - cam.basis.y * .22
	var eye := player.camera.global_position
	# On a crossing course, drift to one side before the observer reaches the set.
	var travel := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if travel.length_squared() > 0.36 and not _scoping and not _touring:
		var forward := travel.normalized()
		var side := forward.cross(Vector3.UP)
		var ahead := dest - eye
		var along := ahead.dot(forward)
		var across := ahead.dot(side)
		if along > -0.5 and along < 3.4 and absf(across) < 1.65:
			var direction := -1.0 if across < -0.15 else 1.0
			dest += side * (direction * 1.65 - across)
	# Leave the keyboard visible while the listener is watching the organ.
	var organ: Vector3 = world.adapter.root.to_global(Vector3(-5.24,20.65,-6.7))
	var sight := eye.direction_to(organ)
	if not _travel_waiting and not _scoping and not _touring and sight.dot(-player.camera.global_basis.z)>.82:
		var lateral := sight.cross(Vector3.UP).normalized()
		var gap := (dest-eye).dot(lateral)
		var along := (dest-eye).dot(sight)
		if along>0. and along<eye.distance_to(organ)+.6:
			dest+=lateral*maxf(0.,1.3-gap)*smoothstep(.82,.96,sight.dot(-player.camera.global_basis.z))
	var next := dest if delta == 0.0 else _bot.global_position.lerp(dest, 1.0 - exp(-delta * 2.1))
	# Reserve room for the scaled case as well as the movement origin.
	var offset := Vector3(next.x - eye.x, 0.0, next.z - eye.z)
	if offset.length_squared() < 1.65 * 1.65:
		var away := offset.normalized() if offset.length_squared() > 0.0001 else player.global_basis.x
		next.x = eye.x + away.x * 1.65
		next.z = eye.z + away.z * 1.65
	if delta > 0.0 and not _scoping and not _touring:
		var query := PhysicsRayQueryParameters3D.create(eye, next, 1, [player.get_rid()])
		var space := player.get_world_3d().direct_space_state
		var wall := space.intersect_ray(query)
		if not wall.is_empty():
			# At the service door, hold on the observer's side of the wall.
			var horizontal := Vector3(next.x - eye.x, 0.0, next.z - eye.z)
			var tangent := Vector3.UP.cross(wall.normal).normalized()
			if horizontal.dot(tangent) < 0.0:
				tangent = -tangent
			for direction: Vector3 in [tangent, -tangent, Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()]:
				if direction.length_squared() < 0.01:
					continue
				var side_step := Vector3(eye.x, next.y, eye.z) + direction * 1.75
				query.to = side_step + direction * 0.25
				if space.intersect_ray(query).is_empty():
					next = side_step
					break
	_bot.global_position = next
	eye.y = _bot.global_position.y + .04
	if eye.distance_squared_to(_bot.global_position) > .01:
		_bot.look_at(eye, Vector3.UP, true)

var organ_case: StaticBody3D

func _aim_score(node: Node3D, height: float, distance: float) -> float:
	if not is_instance_valid(node):
		return -1.
	var offset := node.global_position + Vector3.UP * height - player.camera.global_position
	if offset.length() > distance or offset.length_squared() < .0001:
		return -1.
	var score:=(-player.camera.global_basis.z).dot(offset.normalized())
	if score>.78 and is_instance_valid(organ_case):
		var shape=organ_case.get_child(0).shape as BoxShape3D
		var box=AABB(-.5*shape.size,shape.size)
		var eye=player.camera.global_position
		if box.intersects_segment(organ_case.to_local(eye),organ_case.to_local(eye+offset))!=null:
			return -1.
	return score

func _aimed_instrument() -> Node3D:
	var scope_score := _aim_score(_scope, 1.1, 2.8)
	var bot_score := _aim_score(_bot, 0., 4.5)
	# A passing bot must not steal the telescope while the crosshair
	# is held on its eyepiece.
	if scope_score > .96: return _scope
	if maxf(scope_score, bot_score) <= .78:
		return null
	return _scope if scope_score > bot_score else _bot

func _roof_menu(open: bool, commit := false) -> void:
	if open and _roof_panel.visible:
		return
	if open:
		_vantry.rest_face()
	if is_instance_valid(_bot_carrier) and is_instance_valid(_bot_carrier.rig):
		_bot_carrier.rig.display.set_expression("listening" if open else "grinning")
	if open:
		_cancel_travel()
		if _touring:
			_end_tour()
		_menu_speed = _sky_speed
		overlay.layer = 182
		_roof_panel.show()
		_fit_roof_menu.call_deferred()
		var d := preview_clock.local_datetime()
		var index := (int(d.year) - 1928) * 12 + int(d.month) - 11
		_month_picker.select(index)
		_limit_days(index)
		_day.value = d.day
		_hour.value = 12 if int(d.hour) % 12 == 0 else int(d.hour) % 12
		_minute.value = d.minute
		_pad_minute.call_deferred()
		_period.select(0 if int(d.hour) < 12 else 1)
		_tour_button.grab_focus()
	else:
		if not commit:
			_sky_speed = _menu_speed
			_speed_picker.select(SPEEDS.find(_sky_speed))
			_sky_picker.select(maxi(0, _sky_index))
			_sky_picker.ensure_current_is_visible()
		overlay.layer = 90
		_roof_panel.hide()
	set_exploration(not open, not open)
	if _touring:
		player.set_physics_process(false)
	update_label()
	_update_hint()

func update_label() -> void:
	if is_instance_valid(_bot_carrier) and is_instance_valid(_bot_carrier.rig):
		_bot_carrier.rig.temporal_register.refresh_campaign_date(0., true)
	if is_instance_valid(label):
		# A chosen stop names its sky while that sky is showing; otherwise the
		# label describes the cloud the calendar has drawn.
		var sky_name := str(_stops[_sky_index].title) if _stop_holds() \
			else str(manager.atmosphere_state.get("scenario_label", ""))
		label.text = _when_text() + "\n" + sky_name

func _update_hint() -> void:
	_pad_hints = preload("res://showcase/input_device.gd").is_pad()
	var use := "A" if _pad_hints else "E"
	var back := "B" if _pad_hints else "Esc"
	_tour_title.visible = _touring and not _tour_done and _sky_index>=0 and not _travel_waiting
	if _tour_title.visible:
		_tour_title.text = "%02d / %02d     %s\n%s" % [_sky_index+1,_tour_length(),_stops[_sky_index].title,_stop_when]
		var elapsed := _tour_duration-_tour_left
		_tour_title.modulate.a = 1.-smoothstep(5.2,6.1,elapsed)
	preview_tip.text = "A   •   Go there" if _pad_hints else "Enter or View   •   Go there"
	if _roof_panel.visible:
		_roof_hint.text = ""
	elif _travel_waiting:
		_roof_hint.text = "Vantry is setting the clock…"
	elif _travel_age >= 0.0:
		_roof_hint.text = _stops[_travel_stop].title if _touring and _travel_stop>=0 else _when_text()
	elif _scoping:
		var lead := "" if _remarks != null and _remarks.identified() else "Hold still for a hint   •   "
		_roof_hint.text = lead + "%s   •   %s   Back" % [
			"Right stick   Aim   •   LB / RB   Zoom" if _pad_hints else "Mouse   Aim   •   Wheel   Zoom",
			back]
	elif _touring and _tour_done and _tour_all:
		_roof_hint.text = "All %d skies seen   •   %s   Back to roof" % [_stops.size(), back]
	elif _touring and _tour_done:
		_roof_hint.text = (
			"Tour over\n%s   See all %d skies   •   %s   Back to roof"
			% [use, _stops.size(), back]
		)
	elif _touring:
		_roof_hint.text = (
			"%s   Change sky   •   %s   End tour" % ["LB / RB" if _pad_hints else "← / →", back]
			if _tour_duration - _tour_left < 4.5
			else ""
		)
	else:
		var place: Vector3 = world.adapter.root.to_local(player.global_position)
		var sky := "Start" if _pad_hints else "Esc"
		var move := "Y" if _pad_hints else "Space"
		var action := "%s   Pick a sky"%sky
		_hint_target = _aimed_instrument()
		if _hint_target==_scope: action += "    •    %s   Telescope"%use
		elif _hint_target==_bot: action = "%s / %s   Ask Vantry to change the sky"%[use,sky]
		elif _stop_holds(): action = str(_stops[_sky_index].title)+"    •    "+action
		if place.z < FRONT_JUMP_ZONE_Z:
			# The rail is an action point. Keep weather controls on the
			# instruments themselves when the player is aiming at one.
			var jump := "%s   Jump" % move
			if not has_method("show_park_guide"):
				_roof_hint.text = action + "    •    Walk off or press %s to jump" % move
			elif _hint_target != null or _stop_holds():
				_roof_hint.text = action + "    •    " + jump
			else:
				_roof_hint.text = jump
		else:
			_roof_hint.text = action + "    •    Jump by the STREET sign"

func _guide_jump(pos: Vector3) -> void:
	_jump_beacon.hide()
	if _roof_panel.visible or _touring or _scoping or _travel_waiting or _travel_age>=0. or pos.z<FRONT_JUMP_ZONE_Z: return
	var eye := player.camera
	var goal: Vector3 = world.adapter.root.to_global(Vector3(pos.x,DECK_Y+.86,FRONT_Z))
	# A nearby support can hide the jump rail. Point toward a clear
	# side of that support until the straight line opens up.
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position,goal,1,[player.get_rid()])
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(ray)
	var detour: bool = not hit.is_empty() and hit.position.distance_to(goal)>1.5
	if detour:
		var offset := -2.6 if pos.x>0. else 2.6
		goal = world.adapter.root.to_global(Vector3(pos.x+offset,DECK_Y+1.,pos.z-.8))
	var local: Vector3 = world.adapter.root.global_basis.inverse()*eye.global_basis.z
	var screen := get_viewport().get_visible_rect().size
	var anchor := Vector2(screen.x*.5,screen.y*.56)
	var words := "▼  STREET"
	if eye.is_position_behind(goal):
		words = "STREET  ›" if local.x>0 else "‹  STREET"
		anchor.x = screen.x if local.x>0 else 0.
	else:
		anchor = eye.unproject_position(goal)
		if anchor.x<60: words = "‹  STREET"
		elif anchor.x>screen.x-60: words = "STREET  ›"
	_jump_beacon.text = words.replace("STREET","AROUND") if detour else words
	_jump_beacon.reset_size()
	var margin := _jump_beacon.size*.5+Vector2(22,65)
	_jump_beacon.position = anchor.clamp(margin,screen-margin)-_jump_beacon.size*.5
	_jump_beacon.show()

func rotate_view(motion: Vector2) -> void:
	if _touring and motion.length_squared() > .0000001: _tour_free = true
	super(motion * preload("res://showcase/preferences.gd").gain())
	if _scoping:
		player.camera.global_position = _scope.to_global(Vector3(0, 1.50, -.76))

func _frame_scope_landmark() -> void:
	var towers := world.get_node_or_null("CityShells/RooftopTanks")
	if towers == null: return
	# The timber barrel is made of separate staves. Aim at their combined
	# centre so the etched reticle rests on the tank, above its open legs.
	var barrels := {}
	for draw: MeshInstance3D in towers.find_children("*tank_staves", "MeshInstance3D", true, false):
		var site := str(draw.name).get_slice("__", 0)
		var bounds := draw.global_transform * draw.get_aabb()
		barrels[site] = bounds if not barrels.has(site) else (barrels[site] as AABB).merge(bounds)
	var eye := player.camera.global_position
	var best := INF
	var target := Vector3.INF
	for site: String in barrels:
		var centre := (barrels[site] as AABB).get_center()
		var distance := eye.distance_to(centre)
		if distance < 16.0 or (site != "site_nw3" and distance >= best): continue
		var ray := PhysicsRayQueryParameters3D.create(eye, centre, 1, [player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and not towers.is_ancestor_of(hit.collider): continue
		best = distance
		target = centre
		if site == "site_nw3": break
	if target.is_finite():
		var direction := eye.direction_to(target)
		player.global_rotation.y = atan2(-direction.x,-direction.z)
		player.camera.rotation = Vector3(asin(direction.y),0,0)
		player.camera.global_position = eye

func _set_scope(active: bool) -> void:
	if _scoping == active: return
	_scoping = active
	_scope_mask.visible = active
	# The physical tube has no collision proxy for its glass. When the head
	# swivels toward a landmark the inner wall can fill the entire field.
	# The observer is looking through the optical image while using it.
	_scope.visible = not active
	player.set_physics_process(not active)
	player.velocity = Vector3.ZERO
	if active:
		_hush_tour()
		_scope_eye_home = player.camera.position
		# Focus past the near roof furniture while looking through the objective.
		_scope_near_home = player.camera.near
		# Keep distant weather, exclude the camera-mounted rain from the optics.
		_scope_rain_home = player.camera.get_cull_mask_value(19)
		player.camera.set_cull_mask_value(19, false)
		player.camera.near = 8.0
		# Place the optical centre just outside the objective glass.
		player.global_rotation.y = _scope.global_rotation.y
		player.camera.global_position = _scope.to_global(Vector3(0, 1.50, -.76))
		player.camera.rotation = Vector3(.008, 0., 0.)
		_frame_scope_landmark()
		if _remarks == null:
			_remarks = preload("res://showcase/scope_commentary.gd").new()
			add_child(_remarks)
			_remarks.setup(self)
		_remarks.start()
	else:
		if _remarks != null:
			_remarks.stop()
		player.camera.near = _scope_near_home
		player.camera.set_cull_mask_value(19, _scope_rain_home)
		player.camera.position = _scope_eye_home
		_solar_level = 0.0
		if manager.sky != null:
			manager.sky.set_shader_parameter("scope_solar_detail", 0.0)
	player.camera.fov = _scope_fov if active else 78.0
	_update_hint()

func _update_solar_filter(delta: float) -> void:
	var sky: ShaderMaterial = manager.sky
	var camera: Camera3D = player.camera
	var wanted := 0.0
	var solar: Variant = sky.get_shader_parameter("sun_direction") if sky != null else null
	if _scoping and solar is Vector3 and (solar as Vector3).length_squared() > .5:
		var sun := (solar as Vector3).normalized()
		var cover: Variant = sky.get_shader_parameter("cloud_coverage")
		var gain: Variant = sky.get_shader_parameter("celestial_strength")
		var clear := (float(cover) if cover != null else 0.0) < .83 and (float(gain) if gain != null else 1.0) > .025
		var forward := -camera.global_basis.z
		if sun.y > .012 and clear and forward.dot(sun) > 0.0:
			var view := get_viewport().get_visible_rect().size
			var point := camera.unproject_position(camera.global_position + sun * 1000.0)
			var at := point / view
			var core: Variant = sky.get_shader_parameter("celestial_core_radius")
			var angle := maxf(SUN_RADIUS, float(core) if core != null else 0.0)
			var radius := tan(angle) / tan(deg_to_rad(camera.fov) * .5) * .5
			# Any part of the disc inside the eyepiece (radius .455 of height).
			var offset := (at - Vector2(.5, .5)) * Vector2(view.x / view.y, 1.0)
			if offset.length() < .455 + radius * 2.0:
				wanted = 1.0
	_solar_level = move_toward(_solar_level, wanted, delta / .25)
	if sky != null:
		sky.set_shader_parameter("scope_solar_detail", _solar_level)


func _visit_hub() -> void:
	if not roof_active or not _roof_panel.visible: return
	_roof_menu(false)
	_finish_roof(true)

func _finish_roof(arcade := false) -> void:
	# The preview's native focus-loss handler releases exploration while this
	# flag is true. The street, venue and their modals now own player movement.
	ready_for_input = false
	# A jump can beat the Enter stroke or interrupt the solar arc.
	# The street inherits the sky already on screen, never a pending trip.
	_cancel_travel()
	_vantry.release()
	if _scoping:
		_set_scope(false)
	if _remarks != null:
		_remarks.stop()
	_hush_tour()
	_fog_level = 0.0
	if manager.sky != null:
		manager.sky.set_shader_parameter("showcase_fog", 0.0)
	roof_active = false
	_touring = false
	overlay.hide()
	if is_instance_valid(_bot_carrier):
		_bot_carrier.set_capture_hidden(true)
		_bot_carrier.end_story_world(self)
		_bot_carrier.release_story_absence(self)
	if is_instance_valid(_bot) and _bot.get_parent() == world.adapter.root:
		_bot.hide()
	if arcade: arcade_requested.emit()
	else: drop_requested.emit()

func _draw_sky_motion() -> void:
	manager.present_sky_motion(preview_clock.position_minutes * 60.)

func _process(delta: float) -> void:
	if bill_elapsed>=0. and not _closing: _advance_bill(delta)
	if not ready_for_input or not roof_active or _closing:
		return
	_vantry.tick(delta, not (_roof_panel.visible or _touring or _scoping or _travel_waiting or _travel_age >= 0.0))
	_move_bot(delta)
	var pos: Vector3 = world.adapter.root.to_local(player.global_position)
	_guide_jump(pos)
	# A sustained walk into the front rail commits to the same leap as Jump.
	# Looking through the scope, strafing and backing up never commit.
	var facing := (-player.global_basis.z).dot(-world.adapter.root.global_basis.z)
	if pos.z < FRONT_Z + .98 and facing > .8 and Input.is_action_pressed("move_forward") \
			and not (pointer or _touring or _scoping or _roof_panel.visible or _travel_waiting or _travel_age >= 0.):
		_edge_intent += minf(delta,.08)
	else:
		_edge_intent = 0.
	if pos.z < FRONT_Z - .05 or _edge_intent >= .42:
		_finish_roof()
		return
	if pos.y < DECK_Y - .3 or absf(pos.x) > 15.7 or pos.z > 11.7:
		player.global_position = world.adapter.root.to_global(_ground_home)
		player.velocity = Vector3.ZERO
	elif player.is_on_floor() and pos.y >= DECK_Y - .1 and absf(pos.x) < 15.1 and pos.z < 11.0 and pos.z > -11.6:
		_ground_home = pos
	if not pointer:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		rotate_view(look * delta * 2.0 * (player.camera.fov / 78. if _scoping or _touring else 1.))
	if _scoping or _solar_level > 0.0:
		_update_solar_filter(delta)
	if _touring and not _tour_done and not _travel_waiting and _travel_age < 0.0:
		# Ease the lens into the frame, then settle. Looking around always wins.
		var progress := 1.-_tour_left/_tour_duration
		if not _tour_free or progress<.12:
			var field := _tour_field*(1.-.06*smoothstep(.12,.95,progress))
			player.camera.fov = lerpf(player.camera.fov,field,1.-exp(-delta*4.5))
		_tour_left -= delta
		if _tour_left <= 0.0:
			_step_tour(1)
	if _travel_age >= 0.0:
		if _touring: player.camera.fov = lerpf(player.camera.fov,78.,1.-exp(-delta*3.))
		_advance_travel(delta)
	elif not _roof_panel.visible and not _travel_waiting:
		var speed := (0. if _tour_done else _tour_rate) if _touring else _sky_speed
		preview_clock.seek(preview_clock.position_minutes + speed * delta / 60.0)
	if _sky_index >= 0 and _stops[_sky_index].has("hold_until") \
			and _touring and preview_clock.position_minutes > float(_stops[_sky_index].hold_until):
		preview_clock.seek(_stops[_sky_index].hold_until)
	_update_fog(delta)
	tick_left -= delta
	var refresh := tick_left <= 0.0 or _travel_age >= 0.0
	if refresh:
		tick_left = .15
		refresh_weather()
	if not refresh and preview_clock.position_minutes != _published_position:
		_draw_sky_motion()
	if refresh or (not _roof_panel.visible and not _scoping and not _touring and _aimed_instrument()!=_hint_target):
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
	var pad := event as InputEventJoypadButton
	var pad_down := pad != null and pad.pressed
	var device := preload("res://showcase/input_device.gd")
	if device.observe(event):
		_pad_hints = device.is_pad()
		_update_hint()
	if event is InputEventMouseMotion and mouse_look:
		rotate_view(event.relative * .002 * (player.camera.fov / 78. if _scoping or _touring else 1.))
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and _scoping and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scope_fov = clampf(_scope_fov * (.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25), 3.0, 28.0)
			player.camera.fov = _scope_fov
			get_viewport().set_input_as_handled()
			return
	var key := event as InputEventKey
	var key_down := key != null and key.pressed and not key.echo
	var back := key_down and key.physical_keycode == KEY_ESCAPE or pad_down and pad.button_index == JOY_BUTTON_B
	if back and _roof_panel.visible:
		for picker: OptionButton in [_month_picker, _period, _speed_picker]:
			if picker.get_popup().visible:
				picker.get_popup().hide()
				get_viewport().set_input_as_handled()
				return
	# B and Esc back out of the scope, the tour or the menu; Start (and Esc when
	# nothing is open) opens the menu. B alone never opens anything.
	var start := device.is_pause(event)
	if back or start:
		if _scoping:
			_set_scope(false)
		elif _touring:
			_end_tour()
		elif _roof_panel.visible:
			_return_to_roof()
		elif start or key_down:
			_roof_menu(true)
		get_viewport().set_input_as_handled()
		return
	if _roof_panel.visible:
		# D-pad is also useful for adjusting the numeric controls without text entry.
		if pad_down and pad.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			for spin: SpinBox in [_day, _hour, _minute]:
				if spin.get_line_edit().has_focus():
					spin.value += -1 if pad.button_index == JOY_BUTTON_DPAD_LEFT else 1
					get_viewport().set_input_as_handled()
					return
		return
	if not _touring and not _scoping and event.is_action_pressed("jump") and not event.is_echo():
		if world.adapter.root.to_local(player.global_position).z < FRONT_JUMP_ZONE_Z:
			get_viewport().set_input_as_handled()
			_finish_roof()
			return
	var direction := 0
	if pad_down and pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		direction = -1 if pad.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
	elif key_down and key.physical_keycode in [KEY_LEFT, KEY_RIGHT]:
		direction = -1 if key.physical_keycode == KEY_LEFT else 1
	if direction != 0 and (_touring or _scoping):
		if _touring:
			_step_tour(direction)
		else:
			_scope_fov = clampf(_scope_fov * (.8 if direction > 0 else 1.25), 3.0, 28.0)
			player.camera.fov = _scope_fov
		get_viewport().set_input_as_handled()
		return
	var interact := key_down and key.physical_keycode == KEY_E or event.is_action_pressed("interact") or device.is_use(event)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		interact = true
	if interact:
		if _scoping:
			_set_scope(false)
		elif _touring and _tour_done:
			if _tour_all: _end_tour()
			else: _continue_full_tour()
		elif _touring:
			pass # Only the advertised Back action exits an active tour.
		elif _hint_target == _scope:
			_set_scope(true)
		elif _hint_target == _bot or not event is InputEventMouseButton:
			_roof_menu(true)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_input and roof_active and not _closing:
		if _scoping:
			_set_scope(false)
		_roof_menu(true)
