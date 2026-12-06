class_name OrisonTitleScreen
extends Control

const AccessibilityCopyText := preload("res://scripts/ui/accessibility_copy.gd")
## The title is the night of the song: a 1929 comic cover of Adela and Lily
## playing Pull Up a Chair at the Harukiya, standing on a manila field with the
## menu beside it (owner rulings title_cover_format and title_cover_public,
## 2026-11-06). The song opens (owner direction 2026-11-05); the untouched waltz
## and its returned reconstruction follow. No record is excerpted or looped.

const HERO_ART := preload(
		"res://assets/ui/title/pull_up_a_chair_cover_v1.png")
const MANILA := Color(0.957, 0.886, 0.627)
# The cover stands this far in from the screen's edges, so its slow breathing
# never crops the masthead.
const COVER_MARGIN := 0.035
const RETURNED_THEME := preload(
		"res://assets/audio/music/title/clockwork_waltz_escapement_failure.ogg")
const ORIGINAL_THEME := preload(
		"res://assets/audio/music/title/clockwork_waltz_original.ogg")
const CHAIR_THEME := preload(
		"res://assets/audio/music/title/pull_up_a_chair.ogg")

const TRACK_RETURNED := 0
const TRACK_ORIGINAL := 1
const TRACK_CHAIR := 2
# Trims level the three masters' measured integrated loudness (-10.8, -12.3
# and -12.0 LUFS) without changing them.
const TRACK_TRIM_DB := [-8.0, -6.5, -6.8]
# Each record hands on to the next when it ends: the song, the waltz, its return.
const TRACK_NEXT := [TRACK_CHAIR, TRACK_RETURNED, TRACK_ORIGINAL]

var _tracks: Array[AudioStream] = [RETURNED_THEME, ORIGINAL_THEME, CHAIR_THEME]
var _track_names := [
	"ESCAPEMENT FAILURE",
	"THE CLOCKWORK WALTZ",
	"PULL UP A CHAIR",
]
var _track_notes := [
	"RETURNED TOO FAST  ·  ×1.414",
	"ORIGINAL SESSION  ·  1928",
	"ADELA VOSS & LILY  ·  THE HARUKIYA  ·  1929",
]
var _track_offers := [
	"PULL UP A CHAIR",
	"HEAR THE RETURN",
	"PLAY THE CLOCKWORK WALTZ",
]

var _hero_art: TextureRect
var _shade: TextureRect
var _menu_scroll: ScrollContainer
var _menu_card: PanelContainer
var _settings_layer: CenterContainer
var _settings_panel: PanelContainer
var _settings_scroll: ScrollContainer
var _first_menu_button: Button
var _services_button: Button
var _primary_button: Button
var _new_campaign_button: Button
var _debug_button: Button
var _save_notice: Label
var _replacement_layer: CanvasLayer
var _replacement_copy: Label
var _replacement_cancel: Button
var _replacement_confirm: Button
var _leave_tween: Tween
var _return_focus: Control
var _launch_modulate := Color.WHITE
var _launch_music_position := 0.0
var _quality: OptionButton
var _fullscreen: CheckBox
var _always_warn: CheckBox
var _dream_assist: CheckBox
var _sound_captions: CheckBox
var _live_local_weather: CheckBox
var _weather_network_enabled: CheckBox
var _cel_shading: CheckBox
var _weather_location: LineEdit
var _volume: HSlider
var _gameplay_volume: HSlider
var _voice_volume: HSlider
var _world_volume: HSlider
var _music_volume: HSlider
var _ui_volume: HSlider
var _controller_look_sensitivity: HSlider
var _controller_look_deadzone: HSlider
var _controller_look_curve: HSlider
var _controller_invert_y: CheckBox
var _reduce_flashing: CheckBox
var _reduce_roll: CheckBox
var _run_toggle: CheckBox
var _call_timer: CheckBox
var _text_size: HSlider
var _subtitle_size: HSlider
var _subtitle_background: HSlider
var _subtitle_position: OptionButton
var _look_sensitivity: HSlider
var _mouse_invert_y: CheckBox
var _controls_button: Button
var _controls: CanvasLayer
var _record_label: Label
var _record_note: Label
var _record_time: Label
var _record_progress: ProgressBar
var _record_button: Button
var _players: Array[AudioStreamPlayer] = []
var _music_fade: Tween
var _elapsed := 0.0
var _contact_left := 0.0
var _next_contact := 9.0
var _current_track := TRACK_CHAIR
## Lyric captions for the opening record, when the player has captions on.
var _song_captions := SongCaptions.new("pull_up_a_chair")
var _leaving := false
var _captions_waiting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_backdrop()
	_build_menu()
	_build_settings()
	_build_replacement_choice()
	_build_music()
	_refresh_save_actions()
	RealityState.player_notice_changed.connect(_on_save_notice_changed)
	var notice_layer := get_node_or_null("/root/SaveStatusNotice")
	if notice_layer != null:
		notice_layer.set_title_presenter(self)
	_first_menu_button.grab_focus()
	# Lyric captions keep to the cover's column, clear of the menu card.
	add_to_group("caption_lanes")
	_show_focus()
	get_viewport().size_changed.connect(_place_backdrop)
	get_viewport().size_changed.connect(_size_settings)
	get_viewport().size_changed.connect(_show_focus)
	_size_settings()
	_place_backdrop()
	# Read the city horizon's stock on worker threads while the title is up.
	preload("res://scripts/building/orison_v2_city_horizon_warmup.gd").request()


func _build_backdrop() -> void:
	var field := ColorRect.new()
	field.name = "ManilaField"
	field.color = MANILA
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	_hero_art = _art_layer("PullUpAChairCover", HERO_ART)
	# Sized and placed by _place_backdrop: whole, never cropped, on the left.
	_hero_art.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_hero_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_hero_art)

	# A horizontal falloff darkens the field toward the menu, leaving the cover
	# nearly untouched.
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.40, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.005, 0.008, 0.012, 0.0),
		Color(0.005, 0.008, 0.012, 0.04),
		Color(0.005, 0.008, 0.012, 0.88),
	])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 1024
	gradient_texture.height = 4
	gradient_texture.fill_from = Vector2(0.0, 0.5)
	gradient_texture.fill_to = Vector2(1.0, 0.5)
	_shade = TextureRect.new()
	_shade.name = "MenuFalloff"
	_shade.texture = gradient_texture
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

func _art_layer(label: String, texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.name = label
	art.texture = texture
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _build_menu() -> void:
	var safe := MarginContainer.new()
	safe.name = "TitleSafeArea"
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 54)
	safe.add_theme_constant_override("margin_top", 42)
	safe.add_theme_constant_override("margin_right", 54)
	safe.add_theme_constant_override("margin_bottom", 42)
	add_child(safe)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	safe.add_child(row)

	var panel := PanelContainer.new()
	panel.name = "TitleCard"
	panel.custom_minimum_size = Vector2(430, 0)
	_menu_card = panel
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.018, 0.022, 0.028, 0.70)
	panel_style.border_width_left = 1
	panel_style.border_color = Color(0.48, 0.36, 0.19, 0.58)
	panel_style.corner_radius_top_right = 3
	panel_style.corner_radius_bottom_right = 3
	panel.add_theme_stylebox_override("panel", panel_style)
	row.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_bottom", 28)
	_menu_scroll = ScrollContainer.new()
	_menu_scroll.name = "TitleMenuScroll"
	_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu_scroll.follow_focus = true
	panel.add_child(_menu_scroll)
	_menu_scroll.add_child(margin)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	margin.add_child(menu)

	var eyebrow := _label("THE ORISON  ·  NIGHT SERVICE", 14,
			Color(0.59, 0.58, 0.53))
	eyebrow.name = "Eyebrow"
	menu.add_child(eyebrow)
	var title := _label("PLEASE\nSTAY ON\nTHE LINE", 46,
			Color(0.90, 0.84, 0.70))
	title.name = "GameTitle"
	# Display type, larger than any TEXT SIZE asks of body text, and the cover
	# carries the name too: it keeps its base, so at 200% the menu keeps its room.
	title.remove_from_group(TextScale.GROUP)
	title.remove_meta(TextScale.BASE_META)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_font_override("font", _serif_font())
	title.add_theme_constant_override("line_spacing", -7)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	menu.add_child(title)
	var sub := _label("A FIRST-PERSON NIGHT AT THE ORISON", 14,
			Color(0.49, 0.61, 0.65))
	menu.add_child(sub)
	menu.add_child(HSeparator.new())

	var record_head := _label("NOW PLAYING", 13, Color(0.47, 0.43, 0.35))
	menu.add_child(record_head)
	_record_label = _label("", 17, Color(0.88, 0.71, 0.38))
	_record_label.name = "RecordTitle"
	_record_label.add_theme_font_override("font", _serif_font())
	menu.add_child(_record_label)
	_record_note = _label("", 13, Color(0.52, 0.55, 0.54))
	menu.add_child(_record_note)
	_record_progress = ProgressBar.new()
	_record_progress.name = "RecordProgress"
	_record_progress.custom_minimum_size.y = 3
	_record_progress.show_percentage = false
	_record_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var progress_bg := StyleBoxFlat.new()
	progress_bg.bg_color = Color(0.20, 0.19, 0.17, 0.62)
	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = Color(0.64, 0.43, 0.18, 0.82)
	_record_progress.add_theme_stylebox_override("background", progress_bg)
	_record_progress.add_theme_stylebox_override("fill", progress_fill)
	menu.add_child(_record_progress)
	_record_time = _label("00:00 / 00:00", 13, Color(0.44, 0.44, 0.42))
	_record_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu.add_child(_record_time)
	_record_button = _add_button(menu, "", _toggle_record, true)
	_record_button.name = "RecordSwitch"
	menu.add_child(HSeparator.new())
	_save_notice = _label("", 14, Color(0.83, 0.71, 0.49))
	_save_notice.name = "TitleSaveNotice"
	_save_notice.custom_minimum_size.x = 360
	_save_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(_save_notice)
	_primary_button = _add_button(menu, "", _primary_game)
	_primary_button.name = "PrimaryCampaignAction"
	_new_campaign_button = _add_button(menu, "NEW CAMPAIGN", _new_game, true)
	_new_campaign_button.name = "NewCampaignAction"
	_debug_button = _add_button(menu, "DEBUG BUILDING", _debug_game)
	_debug_button.name = "DebugBuildingAction"
	_debug_button.visible = OS.get_environment("ORISON_TITLE_DEBUG") == "1"
	_services_button = _add_button(menu, "BUILDING SERVICES", _open_settings)

	var foot := _label(
			"AN ORISON PROPERTY  ·  EST. 1912\nPARTIALLY REOPENED 1928",
			13, Color(0.40, 0.38, 0.34))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu.add_child(foot)


func _build_settings() -> void:
	_settings_layer = CenterContainer.new()
	_settings_layer.name = "BuildingServicesModal"
	_settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_layer.hide()
	add_child(_settings_layer)
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "BuildingServices"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.029, 0.034, 0.97)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.50, 0.38, 0.22, 0.72)
	_settings_panel.add_theme_stylebox_override("panel", style)
	_settings_panel.theme = _settings_theme()
	_settings_layer.add_child(_settings_panel)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 0)
	_settings_panel.add_child(sheet)
	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "BuildingServicesScroll"
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.follow_focus = true
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(_settings_scroll)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	_settings_scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var heading := _label("BUILDING SERVICES", 24,
			Color(0.86, 0.80, 0.66))
	heading.add_theme_font_override("font", _serif_font())
	box.add_child(heading)
	box.add_child(_label("LIGHT AND SHADOW QUALITY", 14,
			Color(0.61, 0.60, 0.55)))
	_quality = OptionButton.new()
	_quality.add_item("Cinematic — maximum (default)", 0)
	_quality.add_item("Balanced — debug-tested", 1)
	box.add_child(_quality)
	_cel_shading = CheckBox.new()
	_cel_shading.name = "CelShading"
	_cel_shading.text = "CEL SHADING"
	box.add_child(_cel_shading)
	_fullscreen = CheckBox.new()
	_fullscreen.text = "EXCLUSIVE FULLSCREEN"
	box.add_child(_fullscreen)
	_always_warn = CheckBox.new()
	_always_warn.name = "AlwaysWarnBeforeSleep"
	_always_warn.text = AccessibilityCopyText.SLEEP_WARNING_LABEL
	_always_warn.tooltip_text = AccessibilityCopyText.SLEEP_WARNING_HELP
	box.add_child(_always_warn)
	_dream_assist = CheckBox.new()
	_dream_assist.name = "DreamAssist"
	_dream_assist.text = AccessibilityCopyText.DREAM_ASSIST_LABEL
	_dream_assist.tooltip_text = AccessibilityCopyText.DREAM_ASSIST_HELP
	box.add_child(_dream_assist)
	_sound_captions = CheckBox.new()
	_sound_captions.name = "GameplaySoundCaptions"
	_sound_captions.text = AccessibilityCopyText.SOUND_CAPTIONS_LABEL
	_sound_captions.tooltip_text = AccessibilityCopyText.SOUND_CAPTIONS_HELP
	box.add_child(_sound_captions)
	# Comfort settings live here too (accessibility audit gap G1), so a player
	# can set them before the prologue's first flash or roll. Same keys, same
	# copy and the same GameBoot authority as the pause sheet.
	_reduce_flashing = CheckBox.new()
	_reduce_flashing.name = "ReduceFlashing"
	_reduce_flashing.text = AccessibilityCopyText.REDUCE_FLASHING_LABEL
	_reduce_flashing.tooltip_text = AccessibilityCopyText.REDUCE_FLASHING_HELP
	box.add_child(_reduce_flashing)
	_reduce_roll = CheckBox.new()
	_reduce_roll.name = "ReduceCameraRoll"
	_reduce_roll.text = AccessibilityCopyText.REDUCE_ROLL_LABEL
	_reduce_roll.tooltip_text = AccessibilityCopyText.REDUCE_ROLL_HELP
	box.add_child(_reduce_roll)
	_run_toggle = CheckBox.new()
	_run_toggle.name = "RunToggle"
	_run_toggle.text = AccessibilityCopyText.RUN_TOGGLE_LABEL
	_run_toggle.tooltip_text = AccessibilityCopyText.RUN_TOGGLE_HELP
	box.add_child(_run_toggle)
	_call_timer = CheckBox.new()
	_call_timer.name = "StopCallTimer"
	_call_timer.text = AccessibilityCopyText.CALL_TIMER_LABEL
	_call_timer.tooltip_text = AccessibilityCopyText.CALL_TIMER_HELP
	box.add_child(_call_timer)
	# Text and subtitle size (text-scale stage 2): same keys and copy as the
	# pause sheet; applied to every open label when the sheet is saved.
	var sizes := GridContainer.new()
	sizes.name = "TextSizes"
	sizes.columns = 2
	sizes.add_theme_constant_override("h_separation", 18)
	sizes.add_theme_constant_override("v_separation", 6)
	box.add_child(sizes)
	_text_size = _add_controller_slider(sizes, AccessibilityCopyText.TEXT_SIZE_LABEL,
			"text_scale", TextScale.MINIMUM, TextScale.MAXIMUM, TextScale.STEP)
	_text_size.tooltip_text = AccessibilityCopyText.TEXT_SIZE_HELP
	_subtitle_size = _add_controller_slider(sizes, AccessibilityCopyText.SUBTITLE_SIZE_LABEL,
			"subtitle_scale", TextScale.MINIMUM, TextScale.MAXIMUM, TextScale.STEP)
	_subtitle_size.tooltip_text = AccessibilityCopyText.SUBTITLE_SIZE_HELP
	# Subtitle Options (Lily, access_subtitle_options_20261205): the same keys
	# and copy as the pause sheet.
	_subtitle_background = _add_controller_slider(sizes, AccessibilityCopyText.SUBTITLE_BACKGROUND_LABEL,
			SubtitleStyle.BACKGROUND_KEY, 0.0, 1.0, 0.05)
	_subtitle_background.tooltip_text = AccessibilityCopyText.SUBTITLE_BACKGROUND_HELP
	var place := VBoxContainer.new()
	place.custom_minimum_size.x = 245.0
	place.add_theme_constant_override("separation", 2)
	sizes.add_child(place)
	place.add_child(_label(AccessibilityCopyText.SUBTITLE_POSITION_LABEL, 13, Color(0.56, 0.55, 0.51)))
	_subtitle_position = OptionButton.new()
	_subtitle_position.name = "SubtitlePosition"
	_subtitle_position.tooltip_text = AccessibilityCopyText.SUBTITLE_POSITION_HELP
	for key: String in SubtitleStyle.POSITIONS:
		_subtitle_position.add_item(str(AccessibilityCopyText.SUBTITLE_POSITIONS[key]))
	TextScale.size(_subtitle_position, 13)
	place.add_child(_subtitle_position)
	for pair in [[_text_size, AccessibilityCopyText.TEXT_SIZE_LABEL], [_subtitle_size, AccessibilityCopyText.SUBTITLE_SIZE_LABEL],
			[_subtitle_background, AccessibilityCopyText.SUBTITLE_BACKGROUND_LABEL]]:
		var slider: HSlider = pair[0]
		var words: Label = slider.get_parent().get_child(0)
		var head: String = pair[1]
		slider.value_changed.connect(func(value: float): words.text = "%s  %d%%" % [head, roundi(value * 100.0)])
	_weather_network_enabled = CheckBox.new()
	_weather_network_enabled.name = "WeatherNetworkEnabled"
	_weather_network_enabled.text = "FETCH LIVE WEATHER FROM OPEN-METEO"
	_weather_network_enabled.tooltip_text = \
			"Makes an internet request and exposes your IP address to Open-Meteo. Off uses the authored Queens weather."
	box.add_child(_weather_network_enabled)
	_live_local_weather = CheckBox.new()
	_live_local_weather.name = "LiveLocalWeather"
	_live_local_weather.text = "MATCH WEATHER TO MY LOCATION"
	_live_local_weather.tooltip_text = \
			"Opt in by entering a city or postal code. Otherwise the Orison uses Queens, New York."
	box.add_child(_live_local_weather)
	_weather_location = LineEdit.new()
	_weather_location.name = "WeatherLocation"
	_weather_location.placeholder_text = "CITY OR POSTAL CODE  ·  blank uses Queens"
	_weather_network_enabled.toggled.connect(func(enabled: bool):
		_live_local_weather.disabled = not enabled
		_weather_location.editable = enabled and _live_local_weather.button_pressed)
	_live_local_weather.toggled.connect(func(enabled: bool):
		_weather_location.editable = _weather_network_enabled.button_pressed and enabled)
	box.add_child(_weather_location)
	box.add_child(_label("MASTER VOLUME", 14, Color(0.61, 0.60, 0.55)))
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.01
	box.add_child(_volume)
	box.add_child(_label("MIX CATEGORIES", 14, Color(0.61, 0.60, 0.55)))
	var mix := GridContainer.new()
	mix.columns = 2
	mix.add_theme_constant_override("h_separation", 18)
	mix.add_theme_constant_override("v_separation", 6)
	box.add_child(mix)
	_gameplay_volume = _add_volume_control(mix, "GAMEPLAY",
			"gameplay_volume")
	_voice_volume = _add_volume_control(mix, "VOICE / TELEPHONE",
			"voice_volume")
	_world_volume = _add_volume_control(mix, "WORLD / WEATHER", "world_volume")
	_music_volume = _add_volume_control(mix, "MUSIC", "music_volume")
	_ui_volume = _add_volume_control(mix, "INTERFACE", "ui_volume")
	box.add_child(_label("MOUSE LOOK", 14, Color(0.61, 0.60, 0.55)))
	var mouse_grid := GridContainer.new()
	mouse_grid.columns = 2
	mouse_grid.add_theme_constant_override("h_separation", 18)
	mouse_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(mouse_grid)
	_look_sensitivity = _add_controller_slider(mouse_grid,
			"SENSITIVITY", "look_sensitivity", 0.25, 2.0, 0.05)
	_mouse_invert_y = CheckBox.new()
	_mouse_invert_y.name = "MouseInvertY"
	_mouse_invert_y.text = "INVERT Y"
	mouse_grid.add_child(_mouse_invert_y)
	box.add_child(_label("CONTROLLER LOOK", 14, Color(0.61, 0.60, 0.55)))
	var controller_grid := GridContainer.new()
	controller_grid.columns = 2
	controller_grid.add_theme_constant_override("h_separation", 18)
	controller_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(controller_grid)
	_controller_look_sensitivity = _add_controller_slider(controller_grid,
			"SENSITIVITY", "controller_look_sensitivity", 0.25, 2.0, 0.05)
	_controller_look_deadzone = _add_controller_slider(controller_grid,
			"DEAD ZONE", "controller_look_deadzone", 0.05, 0.40, 0.01)
	_controller_look_curve = _add_controller_slider(controller_grid,
			"RESPONSE CURVE", "controller_look_curve", 1.0, 3.0, 0.05)
	_controller_invert_y = CheckBox.new()
	_controller_invert_y.name = "ControllerInvertY"
	_controller_invert_y.text = "INVERT Y"
	controller_grid.add_child(_controller_invert_y)
	_controls_button = _add_button(box, "CONTROLS", _open_controls, true)
	_controls_button.name = "OpenControls"
	var footer := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		footer.add_theme_constant_override("margin_" + side, 12)
	sheet.add_child(footer)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	footer.add_child(actions)
	var apply := _add_button(actions, "APPLY", _save_settings)
	apply.name = "ApplyTitleSettings"
	var back := _add_button(actions, "BACK", _close_settings)
	back.name = "CancelTitleSettings"
	for button: Button in [apply, back]:
		button.custom_minimum_size.x = 0.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_settings_controls()


static func _settings_theme() -> Theme:
	var theme := Theme.new()
	var icon := ThemeDB.get_default_theme().get_icon("unchecked", "CheckBox")
	var size := Vector2i(icon.get_size())
	var outline := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	outline.fill(Color.TRANSPARENT)
	var edge := Color(0.72, 0.68, 0.57)
	var inner_size := size - Vector2i(2, 2)
	outline.fill_rect(Rect2i(Vector2i.ONE, inner_size), edge)
	outline.fill_rect(Rect2i(Vector2i(3, 3), inner_size - Vector2i(4, 4)), Color.TRANSPARENT)
	theme.set_icon("unchecked", "CheckBox", ImageTexture.create_from_image(outline))
	return theme


func _size_settings() -> void:
	var available := get_viewport_rect().size - Vector2(32, 32)
	_settings_panel.custom_minimum_size = Vector2(minf(600.0, available.x), minf(640.0, available.y))


func _reset_settings_controls() -> void:
	var values := GameBoot.settings
	_quality.select(int(values.quality))
	_cel_shading.set_pressed_no_signal(bool(values.cel_shading))
	_fullscreen.set_pressed_no_signal(bool(values.fullscreen))
	_always_warn.set_pressed_no_signal(bool(values.always_warn_before_sleep))
	_dream_assist.set_pressed_no_signal(bool(values.get("dream_assist", false)))
	_sound_captions.set_pressed_no_signal(bool(values.gameplay_sound_captions)
			or bool(values.dream_directional_captions))
	_weather_network_enabled.set_pressed_no_signal(bool(values.weather_network_enabled))
	_live_local_weather.set_pressed_no_signal(bool(values.live_local_weather))
	_weather_location.text = str(values.weather_location_query)
	_live_local_weather.disabled = not _weather_network_enabled.button_pressed
	_weather_location.editable = _weather_network_enabled.button_pressed \
			and _live_local_weather.button_pressed
	_controller_invert_y.set_pressed_no_signal(bool(values.controller_invert_y))
	_reduce_flashing.set_pressed_no_signal(bool(values.reduce_flashing))
	_reduce_roll.set_pressed_no_signal(bool(values.reduce_camera_roll))
	_run_toggle.set_pressed_no_signal(bool(values.run_toggle))
	_call_timer.set_pressed_no_signal(bool(values.stop_call_timer))
	_mouse_invert_y.set_pressed_no_signal(bool(values.mouse_invert_y))
	_look_sensitivity.set_value_no_signal(float(values.look_sensitivity))
	_text_size.set_value_no_signal(float(values.text_scale))
	_subtitle_size.set_value_no_signal(float(values.subtitle_scale))
	_subtitle_background.set_value_no_signal(float(values.subtitle_background))
	_subtitle_position.select(maxi(0, SubtitleStyle.POSITIONS.find(str(values.subtitle_position))))
	for slider: HSlider in [_text_size, _subtitle_size, _subtitle_background]:
		slider.value_changed.emit(slider.value)
	_volume.set_value_no_signal(float(values.master_volume))
	_gameplay_volume.set_value_no_signal(float(values.gameplay_volume))
	_voice_volume.set_value_no_signal(float(values.voice_volume))
	_world_volume.set_value_no_signal(float(values.world_volume))
	_music_volume.set_value_no_signal(float(values.music_volume))
	_ui_volume.set_value_no_signal(float(values.ui_volume))
	_controller_look_sensitivity.set_value_no_signal(float(values.controller_look_sensitivity))
	_controller_look_deadzone.set_value_no_signal(float(values.controller_look_deadzone))
	_controller_look_curve.set_value_no_signal(float(values.controller_look_curve))


func _open_settings() -> void:
	if _leaving or _replacement_layer.visible or _settings_layer.visible:
		return
	_reset_settings_controls()
	_settings_scroll.scroll_vertical = 0
	_set_main_buttons_disabled(true)
	_menu_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_settings_layer.show()
	_quality.grab_focus()


func _close_settings() -> void:
	if not _settings_layer.visible:
		return
	_settings_layer.hide()
	GameBoot.apply_audio_settings()
	_menu_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_set_main_buttons_disabled(false)
	_services_button.grab_focus()


## The remap screen sits over the services sheet; BACK or SAVE returns here.
func _open_controls() -> void:
	if not is_instance_valid(_controls):
		_controls = preload("res://scripts/ui/controls_remap_panel.gd").new()
		_controls.name = "ControlsRemapLayer"
		add_child(_controls)
		_controls.connect(&"closed", func(_saved: bool): _controls_button.grab_focus())
	_controls.call(&"open")


func _build_music() -> void:
	for i in _tracks.size():
		var player := AudioStreamPlayer.new()
		player.bus = "Nondiegetic"
		player.name = "TitleRecord%d" % (i + 1)
		player.stream = _tracks[i]
		player.volume_db = -60.0
		player.finished.connect(_on_track_finished.bind(i))
		add_child(player)
		_players.append(player)
	if _volume:
		for slider in [_volume, _gameplay_volume, _voice_volume, _world_volume,
				_music_volume, _ui_volume]:
			slider.value_changed.connect(func(_v): _preview_audio_settings())
	_start_track(TRACK_CHAIR, true)


func _add_volume_control(parent: Control, words: String,
		setting_key: String) -> HSlider:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = 245.0
	cell.add_theme_constant_override("separation", 2)
	parent.add_child(cell)
	cell.add_child(_label(words, 13, Color(0.56, 0.55, 0.51)))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = float(GameBoot.settings.get(setting_key, 1.0))
	cell.add_child(slider)
	return slider


func _add_controller_slider(parent: Control, words: String, setting_key: String,
		minimum: float, maximum: float, increment: float) -> HSlider:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = 245.0
	cell.add_theme_constant_override("separation", 2)
	parent.add_child(cell)
	cell.add_child(_label(words, 13, Color(0.56, 0.55, 0.51)))
	var slider := HSlider.new()
	slider.name = setting_key.to_pascal_case()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = increment
	slider.value = float(GameBoot.settings.get(setting_key, 1.0))
	cell.add_child(slider)
	return slider


func _preview_audio_settings() -> void:
	var levels := {
		"Master":_volume.value, "Gameplay":_gameplay_volume.value,
		"Voice":_voice_volume.value, "World":_world_volume.value,
		"Music":_music_volume.value, "UI":_ui_volume.value,
	}
	for bus_name in levels:
		GameBoot.apply_bus_level(AudioServer.get_bus_index(bus_name), float(levels[bus_name]))


func _start_track(index: int, immediate := false) -> void:
	if index < 0 or index >= _players.size():
		return
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	for player in _players:
		player.stop()
		player.volume_db = -60.0
	_current_track = index
	var player := _players[index]
	if OS.get_environment("TITLE_SCREEN_SILENT") != "1":
		player.play(0.0)
	_music_fade = create_tween()
	_music_fade.tween_property(player, "volume_db", _music_db(index),
			0.01 if immediate else 0.8)
	_set_record_presentation(index)


func _set_record_presentation(index: int) -> void:
	_record_label.text = _track_names[index]
	_record_note.text = _track_notes[index]
	_record_button.text = _track_offers[index]
	_record_progress.value = 0.0
	var duration := _tracks[index].get_length()
	_record_time.text = "00:00 / %s" % _format_time(duration)


func _toggle_record() -> void:
	if _leaving or _replacement_layer.visible:
		return
	_start_track(TRACK_NEXT[_current_track])


func _on_track_finished(index: int) -> void:
	if _leaving or index != _current_track:
		return
	# The just-finished stream has played its complete file. Alternate instead
	# of setting an import loop, so a patient title-screen listener hears both.
	_start_track(TRACK_NEXT[index])


func _music_db(index: int) -> float:
	return float(TRACK_TRIM_DB[index])


func _leave(go: Callable, return_focus: Control = null) -> void:
	if _leaving:
		return
	_leaving = true
	_return_focus = return_focus if return_focus != null else get_viewport().gui_get_focus_owner()
	_launch_modulate = modulate
	_launch_music_position = _players[_current_track].get_playback_position()
	_set_main_buttons_disabled(true)
	_mark_chosen(_return_focus as Button, true)
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	_leave_tween = create_tween()
	for player in _players:
		_leave_tween.parallel().tween_property(player, "volume_db", -60.0, 0.7)
	# The chosen button stays lit while the title goes down to the veil's black
	# with the record, so the click answers at once and the veil is no cut.
	_leave_tween.parallel().tween_property(self, "modulate", Color.BLACK, 0.7) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_leave_tween.tween_callback(func():
		if not bool(go.call()):
			_restore_failed_launch())


## The button that launched the night keeps its pressed look while it is
## disabled for the leave, instead of greying out with the rest of the menu.
func _mark_chosen(button: Button, chosen: bool) -> void:
	if button == null or not is_instance_valid(button):
		return
	if chosen:
		button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("pressed"))
		button.add_theme_color_override("font_disabled_color", Color(0.95, 0.78, 0.43))
	else:
		button.remove_theme_stylebox_override("disabled")
		button.remove_theme_color_override("font_disabled_color")


func _restore_failed_launch() -> void:
	_leaving = false
	modulate = _launch_modulate
	_mark_chosen(_return_focus as Button, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_main_buttons_disabled(false)
	_refresh_save_actions()
	var result := GameBoot.last_launch_result()
	_show_save_notice(str(result.get("message",
			"The night could not open. Your save has been kept.")))
	var player := _players[_current_track]
	if not player.playing and OS.get_environment("TITLE_SCREEN_SILENT") != "1":
		# A record may have ended during the leave fade. Resume the selected
		# record near its prior position, without resetting both title records.
		player.play(minf(_launch_music_position, maxf(0.0,
				_tracks[_current_track].get_length() - 0.1)))
	_music_fade = create_tween()
	_music_fade.tween_property(player, "volume_db", _music_db(_current_track), 0.25)
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree() \
			and not (_return_focus is BaseButton and _return_focus.disabled):
		_return_focus.grab_focus()
	else:
		_first_menu_button.grab_focus()


func _label(copy: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	TextScale.size(label, size)
	label.add_theme_color_override("font_color", color)
	return label


func _serif_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Garamond", "Georgia", "Times New Roman"])
	font.font_weight = 500
	return font


func _add_button(parent: Control, copy: String, callback: Callable,
		quiet := false) -> Button:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size = Vector2(360, 38 if quiet else 44)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	TextScale.size(button, 14 if quiet else 16)
	button.add_theme_color_override("font_color",
			Color(0.56, 0.55, 0.51) if quiet else Color(0.78, 0.75, 0.67))
	button.add_theme_color_override("font_hover_color", Color(0.95, 0.78, 0.43))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _refresh_save_actions() -> void:
	if RealityState.demo_ended():
		# After the demo's end only a fresh night is offered (demo_after_end_20261130).
		_primary_button.visible = true
		_primary_button.text = "BEGIN THE NIGHT"
		_new_campaign_button.visible = false
		_first_menu_button = _primary_button
		_save_notice.hide()
		return
	var status := RealityState.load_status()
	var resumable := RealityState.can_continue()
	var missing := str(status.get("status", "protected")) == "missing" \
			and not bool(status.get("has_saved_campaign", true))
	_primary_button.visible = resumable or missing
	_primary_button.text = "CONTINUE" if resumable else "BEGIN THE NIGHT"
	_new_campaign_button.visible = not missing
	_first_menu_button = _primary_button if _primary_button.visible else _services_button
	_save_notice.hide()
	if str(status.get("status", "")) == "recovered" and resumable:
		_show_save_notice("A previous save was recovered. Continue from that saved point.")
	elif not missing and not resumable:
		var notice := RealityState.player_notice()
		_show_save_notice(str(notice.get("message",
				"This saved night cannot be continued. Your save is protected.")))


func _show_save_notice(message: String) -> void:
	_save_notice.text = message
	_save_notice.visible = not message.is_empty()


func _on_save_notice_changed(_notice: Dictionary) -> void:
	_refresh_save_actions()


func _exit_tree() -> void:
	var notice_layer := get_node_or_null("/root/SaveStatusNotice")
	if notice_layer != null:
		notice_layer.clear_title_presenter(self)


func _primary_game() -> void:
	if _leaving or _replacement_layer.visible:
		return
	if RealityState.demo_ended():
		# A fresh night; the ended save is kept as the usual archive.
		_leave(func(): return GameBoot.begin_game(GameBoot.LaunchMode.CINEMATIC, true, true))
		return
	if RealityState.can_continue():
		_leave(func(): return GameBoot.begin_game(GameBoot.LaunchMode.CINEMATIC, false))
		return
	var status := RealityState.load_status()
	if str(status.get("status", "protected")) == "missing" \
			and not bool(status.get("has_saved_campaign", true)):
		_leave(func(): return GameBoot.begin_game(GameBoot.LaunchMode.CINEMATIC, true))
		return
	_refresh_save_actions()
	_show_save_notice("This saved night cannot be continued. Your save has been kept.")
	_first_menu_button.grab_focus()


func _new_game() -> void:
	if _leaving or _replacement_layer.visible or _settings_layer.visible:
		return
	var status := RealityState.load_status()
	if str(status.get("status", "protected")) == "missing" \
			and not bool(status.get("has_saved_campaign", true)):
		_primary_game()
		return
	_replacement_copy.text = (
			"Start a new night at the Orison?\n\n"
			+ "Your current progress will be replaced. The existing save will be kept as an archive, "
			+ "but it cannot be resumed from this menu.\n\n"
			+ "The new night opens only after it has been saved. If saving fails, your existing files will be preserved and you will return here.")
	if not RealityState.can_continue():
		_replacement_copy.text = (
				"Start a new night at the Orison?\n\n"
				+ "This saved night cannot be continued. Starting over will replace it with a new campaign. "
				+ "The original files will be kept as an archive, but this menu cannot restore them.\n\n"
				+ "The new night opens only after it has been saved. If saving fails, the original files will remain preserved and protected.")
	_set_main_buttons_disabled(true)
	_replacement_layer.show()
	_replacement_cancel.grab_focus()


func _cancel_new_campaign() -> void:
	if _leaving:
		return
	_replacement_layer.hide()
	_set_main_buttons_disabled(false)
	_refresh_save_actions()
	if _new_campaign_button.visible:
		_new_campaign_button.grab_focus()
	else:
		_first_menu_button.grab_focus()


func _confirm_new_campaign() -> void:
	if _leaving or not _replacement_layer.visible:
		return
	_replacement_layer.hide()
	_leave(func(): return GameBoot.begin_game(GameBoot.LaunchMode.CINEMATIC, true, true),
			_new_campaign_button)


func _debug_game() -> void:
	if _leaving or _replacement_layer.visible:
		return
	_leave(func(): return GameBoot.begin_game(GameBoot.LaunchMode.DEBUG, false))


func _set_main_buttons_disabled(disabled: bool) -> void:
	for button in [_primary_button, _new_campaign_button, _debug_button,
			_services_button, _record_button]:
		button.disabled = disabled


func _build_replacement_choice() -> void:
	_replacement_layer = CanvasLayer.new()
	_replacement_layer.name = "CampaignReplacementChoice"
	# Above the global save notice, so it cannot conceal this explicit choice.
	_replacement_layer.layer = 250
	add_child(_replacement_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.008, 0.012, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_replacement_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replacement_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "CampaignReplacementPanel"
	panel.custom_minimum_size = Vector2(550, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.029, 0.034, 0.99)
	style.border_color = Color(0.64, 0.43, 0.18, 0.9)
	style.set_border_width_all(1)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var heading := _label("A NEW NIGHT", 26, Color(0.90, 0.84, 0.70))
	heading.add_theme_font_override("font", _serif_font())
	box.add_child(heading)
	_replacement_copy = _label("", 16, Color(0.78, 0.75, 0.67))
	_replacement_copy.name = "CampaignReplacementCopy"
	_replacement_copy.custom_minimum_size.x = 498
	_replacement_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_replacement_copy)
	_replacement_cancel = _add_button(box, "KEEP THIS SAVE", _cancel_new_campaign)
	_replacement_cancel.name = "CancelCampaignReplacement"
	_replacement_confirm = _add_button(box, "REPLACE AND BEGIN", _confirm_new_campaign, true)
	_replacement_confirm.name = "ConfirmCampaignReplacement"
	_replacement_cancel.focus_next = _replacement_cancel.get_path_to(_replacement_confirm)
	_replacement_cancel.focus_previous = _replacement_cancel.get_path_to(_replacement_confirm)
	_replacement_confirm.focus_next = _replacement_confirm.get_path_to(_replacement_cancel)
	_replacement_confirm.focus_previous = _replacement_confirm.get_path_to(_replacement_cancel)
	for direction in ["top", "bottom", "left", "right"]:
		_replacement_cancel.set("focus_neighbor_" + direction,
				_replacement_cancel.get_path_to(_replacement_confirm))
		_replacement_confirm.set("focus_neighbor_" + direction,
				_replacement_confirm.get_path_to(_replacement_cancel))
	_replacement_layer.hide()


func _save_settings() -> void:
	GameBoot.settings.quality = _quality.selected
	GameBoot.settings.cel_shading = _cel_shading.button_pressed
	GameBoot.settings.fullscreen = _fullscreen.button_pressed
	GameBoot.settings.always_warn_before_sleep = _always_warn.button_pressed
	GameBoot.settings.dream_assist = _dream_assist.button_pressed
	GameBoot.settings.gameplay_sound_captions = _sound_captions.button_pressed
	GameBoot.settings.dream_directional_captions = _sound_captions.button_pressed
	GameBoot.settings.weather_network_enabled = \
			_weather_network_enabled.button_pressed
	GameBoot.settings.live_local_weather = _live_local_weather.button_pressed
	GameBoot.settings.weather_location_query = \
			_weather_location.text.strip_edges()
	GameBoot.settings.master_volume = _volume.value
	GameBoot.settings.gameplay_volume = _gameplay_volume.value
	GameBoot.settings.voice_volume = _voice_volume.value
	GameBoot.settings.world_volume = _world_volume.value
	GameBoot.settings.music_volume = _music_volume.value
	GameBoot.settings.ui_volume = _ui_volume.value
	GameBoot.settings.controller_look_sensitivity = \
			_controller_look_sensitivity.value
	GameBoot.settings.controller_look_deadzone = _controller_look_deadzone.value
	GameBoot.settings.controller_look_curve = _controller_look_curve.value
	GameBoot.settings.controller_invert_y = _controller_invert_y.button_pressed
	GameBoot.settings.reduce_flashing = _reduce_flashing.button_pressed
	GameBoot.settings.reduce_camera_roll = _reduce_roll.button_pressed
	GameBoot.settings.run_toggle = _run_toggle.button_pressed
	GameBoot.settings.stop_call_timer = _call_timer.button_pressed
	GameBoot.settings.mouse_invert_y = _mouse_invert_y.button_pressed
	GameBoot.settings.look_sensitivity = _look_sensitivity.value
	GameBoot.settings.text_scale = _text_size.value
	GameBoot.settings.subtitle_scale = _subtitle_size.value
	GameBoot.settings.subtitle_background = _subtitle_background.value
	GameBoot.settings.subtitle_position = SubtitleStyle.POSITIONS[maxi(0, _subtitle_position.selected)]
	GameBoot.save_settings()
	_close_settings()


## Scrolls the menu to the focused button once the card is laid out, so a
## controller player sees where focus starts at any TEXT SIZE.
func _show_focus() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and _menu_scroll.is_ancestor_of(focus):
		_menu_scroll.ensure_control_visible(focus)


## The column the lyric captions keep to: the cover's side of the screen, up to
## the menu card (AudioCaptionLayer's "caption_lanes").
func caption_lane() -> Vector2:
	return Vector2(16.0, _menu_card.get_global_rect().position.x - 16.0)


## A sheet or choice stands over the menu: the record plays on, but its lyric
## captions wait, so they never lie over the sheet's own controls.
func _sheet_open() -> bool:
	return _settings_layer.visible or _replacement_layer.visible \
			or (is_instance_valid(_controls) and _controls.visible)


func _place_backdrop() -> void:
	var viewport_size := get_viewport_rect().size
	var margin := viewport_size.y * COVER_MARGIN
	var height := viewport_size.y - 2.0 * margin
	var art_size := HERO_ART.get_size()
	_hero_art.position = Vector2(margin, margin)
	_hero_art.size = Vector2(height * art_size.x / art_size.y, height)
	_hero_art.pivot_offset = _hero_art.size * 0.5


func _process(delta: float) -> void:
	_elapsed += delta
	_next_contact -= delta
	if _next_contact <= 0.0:
		_contact_left = 0.12
		_next_contact = 8.0 + fmod(_elapsed * 2.73, 11.0)
	_contact_left = maxf(0.0, _contact_left - delta)
	# Slow optical breathing follows neither the beat nor the waltz bar. The
	# single contact cough interrupts it at an irregular interval.
	var zoom := 1.018 + sin(_elapsed * 0.085) * 0.006
	_hero_art.scale = Vector2.ONE * (zoom + (0.002 if _contact_left > 0 else 0.0))
	if _players.is_empty():
		return
	var player := _players[_current_track]
	var duration := _tracks[_current_track].get_length()
	var position := player.get_playback_position() if player.playing else 0.0
	var sheet := _sheet_open() or _leaving
	if sheet and not _captions_waiting:
		var layer := _song_captions._layer()
		if layer != null and layer.has_method("clear"):
			layer.call("clear")
	_captions_waiting = sheet
	_song_captions.update(position, _current_track == TRACK_CHAIR and player.playing and not sheet)
	_record_progress.value = 100.0 * clampf(position / maxf(duration, 0.001), 0.0, 1.0)
	_record_time.text = "%s / %s" % [_format_time(position), _format_time(duration)]


func _format_time(seconds: float) -> String:
	var whole := maxi(0, int(floor(seconds)))
	return "%02d:%02d" % [whole / 60, whole % 60]


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _leaving:
		return
	if _replacement_layer.visible:
		_cancel_new_campaign()
		get_viewport().set_input_as_handled()
	elif _settings_layer.visible:
		_close_settings()
		get_viewport().set_input_as_handled()
