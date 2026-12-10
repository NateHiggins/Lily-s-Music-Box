extends Node
## Autoload "GameBoot": registers input actions in code so the project file
## stays free of hand-serialized InputEvent blobs.

## Input actions are a view of the one registry (design/INPUT_SYSTEM_2026-11-29.md,
## section 4; step M2): every default a row names for a family whose handler reads
## InputMap is registered here, then the player's saved overrides replace them.
## Keys go in by physical keycode, so they follow key position, not layout.
## Families a row marks `fixed` stay out: their handlers still read literals.
const InputActions := preload("res://scripts/input/input_actions.gd")
const InputBindings := preload("res://scripts/input/input_bindings.gd")

## The engine's own menu actions are not registry rows. Controller B backs out
## of menus as Escape does, and A confirms the focused control as Enter does
## (accessibility audit gap G2): without it a pad cannot press a title-screen
## button or skip a prologue scene. A focused Button takes ui_accept in its
## own gui input, so the world's interact (also A) never sees that press.
const ENGINE_UI_EXTRAS := {
	"ui_accept": ["pad:a"],
	"ui_cancel": ["pad:b"],
}

## Which input layer is on top, and whose a press is (step M2).
var input_context: InputContext

const SETTINGS_PATH := "user://orison_settings.cfg"
const BuildingSelector := preload("res://scripts/building/building_root_selector.gd")
var BUILDING_SCENE: String = BuildingSelector.scene_path()
const GAME_SCENE := "res://scenes/campaign/CampaignShell.tscn"

enum LaunchMode { CINEMATIC, DEBUG }

var launch_mode := LaunchMode.CINEMATIC
var _last_launch_result: Dictionary = {}
## True once a night has opened through begin_game. Scenes run on their own
## (tests, tools, benches) keep the look they had before the comic world.
var game_launched := false
## A look an owner stages for a while ("neon" for the finale), or "".
var look_override := ""
# Only the scene operation is replaceable in the button-handler fixture;
# campaign validation, archival, persistence and launch gates remain real.
var _scene_change_for_tests := Callable()
## The text and subtitle sizes last applied; a save that changes either emits
## text_scale_changed after every remembered label is re-sized.
signal text_scale_changed
var _text_sizes_applied: Array = [1.0, 1.0]
## The mute each category bus had before its volume slider reached zero,
## keyed by bus index; only the sliders' own mutes are ever lifted.
var _volume_mute_restore: Dictionary = {}
var settings := {
	"quality": 0, # 0 cinematic, 1 balanced
	"cel_shading": true,
	# The world look in a launched game (Lily 2026-11-28): "comic" draws the
	# world as ink on manila, lamp-only shadows, real round Adela; "cel" is the
	# soft palette. CEL SHADING off draws the stock render under either.
	"world_look": "comic",
	"fullscreen": false,
	"master_volume": 0.82,
	"gameplay_volume": 1.0,
	"voice_volume": 1.0,
	"world_volume": 1.0,
	"music_volume": 1.0,
	"ui_volume": 1.0,
	"look_sensitivity": 1.0,
	"controller_look_sensitivity": 1.0,
	"controller_invert_y": false,
	"controller_look_deadzone": 0.18,
	"controller_look_curve": 1.65,
	"reduce_camera_roll": false,
	"reduce_flashing": false,
	# Accessibility: inverts the mouse's vertical look (the controller has
	# controller_invert_y), and makes run a tap-to-latch toggle. Both off:
	# hold-to-run and the uninverted mouse stay the defaults.
	"mouse_invert_y": false,
	"run_toggle": false,
	# Accessibility (Lily, access_call_timer_20261201): a call's reply window
	# never runs out; saying nothing stays an answer, as an explicit reply.
	"stop_call_timer": false,
	# Privacy: network weather is a separate, explicit opt-in. When it is off,
	# no request is made. Local weather additionally sends player-authored city
	# or postal text to Open-Meteo; no IP geolocation or device sensor is used.
	"weather_network_enabled": false,
	"live_local_weather": false,
	"weather_location_query": "",
	# Accessibility: later case profiles may allow a sudden sleep attack, but
	# this forces the same legible gradual warning Mina teaches first.
	"always_warn_before_sleep": false,
	# Accessibility (access_dream_assist_20261201): one switch for a slower Tenant, a longer floor grace and
	# earlier hazard tells in dreams. Off leaves every dream exactly as authored. See scripts/dream/dream_assist.gd.
	"dream_assist": false,
	# Accessibility: writes each hazard tell on screen as its cue and one of
	# eight sectors relative to the player's facing. Never a distance or a
	# room name -- a caption player must get what the ear gets and no more,
	# or the light decision the dream is built on stops costing anything.
	# Off by default: the mix already carries this, and the dream's grammar
	# is listening.
	"dream_directional_captions": false,
	# Captions semantic gameplay cues with only the source class and relative
	# sector already available to a listener. No distance, room or case owner.
	"gameplay_sound_captions": false,
	# Accessibility (text-scale stage 2; Lily, text_scale_small_labels_20261202
	# and text_scale_subtitle_size_20261202): the interface's text size and,
	# separately, the size of dialogue, call subtitles, captions and overheard
	# lines. 1.0 to 2.0; TextScale is the one reader.
	"text_scale": 1.0,
	"subtitle_scale": 1.0,
	# Accessibility (Lily, access_subtitle_options_20261205): a 0-100% dark band
	# behind subtitles and captions (0 is today's look), and whether captions,
	# call lines and Vantry sit at the bottom or the top. SubtitleStyle reads both.
	"subtitle_background": 0.0,
	"subtitle_position": "bottom",
	# Measured once by the Songbook's clap check and kept for good.
	# _load_settings only reads keys that already exist here, so a
	# setting absent from this dict is a setting that never persists.
	"songbook_latency_ms": 0.0,
}


## Diagnostics must be deliberately requested. Debug engine builds are also
## used for production captures, so OS.is_debug_build() is not a presentation
## boundary and must never make labels leak into evidence or store media.
static func developer_overlays_enabled() -> bool:
	return OS.get_environment("ORISON_DEVELOPER_OVERLAYS") == "1"


## The developer switch for developer keys (F screenshot, H hide the device;
## Lily's ruling input_capture_keys_20261129): a debug launch or the overlay
## environment, the same gate as the F8 inspection camera.
func developer_keys_enabled() -> bool:
	return launch_mode == LaunchMode.DEBUG or developer_overlays_enabled()


func _ready() -> void:
	_load_settings()
	apply_user_settings()
	TextScale.apply_default(get_tree())
	for entry: Dictionary in InputActions.ACTIONS:
		for family: String in InputActions.FAMILIES:
			if family in entry.get("fixed", []):
				continue
			for binding: String in entry.get(family, []):
				_ensure_binding(entry.id, binding)
	for action: String in ENGINE_UI_EXTRAS:
		for binding: String in ENGINE_UI_EXTRAS[action]:
			_ensure_binding(action, binding)
	_apply_saved_bindings()
	input_context = InputContext.new()
	input_context.name = "InputContext"
	add_child(input_context)


## The player's remapped controls (design/INPUT_SYSTEM_2026-11-29.md). Only a
## saved override touches InputMap; with no file the registry defaults stand.
func _apply_saved_bindings() -> void:
	var bindings := InputBindings.new()
	if bindings.load_file() and not bindings.overrides.is_empty():
		bindings.apply_to_input_map()
	for warning: String in bindings.warnings:
		push_warning("controls: " + warning)


func _ensure_binding(action: String, binding: String) -> void:
	var event := InputBindings.binding_to_event(binding)
	if event == null:
		push_error("controls: registry default %s for %s names no event" % [binding, action])
		return
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	_ensure_action_event(action, event)


func _ensure_action_event(action: StringName, event: InputEvent) -> void:
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func begin_game(mode: LaunchMode, new_campaign := false,
		replace_existing := false) -> bool:
	_last_launch_result = {}
	if new_campaign:
		var status := RealityState.load_status()
		# Begin is only a fresh-profile action. The explicit title replacement
		# choice is the sole normal caller that sets replace_existing.
		if (bool(status.get("has_saved_campaign", true))
				or str(status.get("status", "protected")) != "missing") \
				and not replace_existing:
			return _refuse_launch("replacement_choice_required",
					"A saved night is already here. Choose New Campaign to start over.")
		if not RealityState.start_new_campaign():
			var save_result := RealityState.last_save_result()
			_last_launch_result = {
				"ok": false, "code": "new_campaign_failed",
				"message": ("The new night could not be saved. Your save files are protected; recovery is needed before continuing."
						if bool(save_result.get("protection_required", false)) else
						"The new night could not be saved. No campaign has been opened."),
				"save_result": save_result,
			}
			return false
	elif mode == LaunchMode.CINEMATIC and not RealityState.can_continue():
		return _refuse_launch("continue_unavailable",
				"This saved night cannot be continued. Your save has been kept.")
	# Debug never creates a new campaign implicitly. The storage/clock guards
	# still protect unsupported or invalid data; presentation mode is no bypass.
	var clock := CampaignClock.new()
	if not clock.bind_state():
		return _refuse_launch("invalid_calendar",
				"The saved night has an unreadable date. Your save has been kept.")
	var previous_mode := launch_mode
	launch_mode = mode
	apply_render_profile()
	var changed: Error = _scene_change_for_tests.call(GAME_SCENE) \
			if _scene_change_for_tests.is_valid() else get_tree().change_scene_to_file(GAME_SCENE)
	if changed != OK:
		launch_mode = previous_mode
		apply_render_profile()
		return _refuse_launch("scene_change_failed",
				"The night could not open. Your save is available; please try again.")
	_last_launch_result = {"ok": true, "code": "launched"}
	game_launched = true
	return true


func _refuse_launch(code: String, message: String) -> bool:
	_last_launch_result = {"ok": false, "code": code, "message": message}
	return false


func last_launch_result() -> Dictionary:
	return _last_launch_result.duplicate(true)


func set_scene_change_for_tests(operation: Callable) -> void:
	_scene_change_for_tests = operation


func apply_render_profile() -> void:
	var cinematic := launch_mode == LaunchMode.CINEMATIC \
			and int(settings.get("quality", 0)) == 0
	var atlas_size := 8192 if cinematic else 4096
	ProjectSettings.set_setting(
			"rendering/lights_and_shadows/positional_shadow/atlas_size", atlas_size)
	ProjectSettings.set_setting(
			"rendering/lights_and_shadows/directional_shadow/size", atlas_size)
	ProjectSettings.set_setting(
			"rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality",
			3 if cinematic else 2)
	ProjectSettings.set_setting(
			"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality",
			3 if cinematic else 2)
	var viewport := get_tree().root
	viewport.positional_shadow_atlas_size = atlas_size
	RenderingServer.directional_shadow_atlas_set_size(atlas_size, true)


## The world look the presentation draws: "stock", "cel", "comic" or the
## finale's "neon". ORISON_WORLD_LOOK pins it for captures and tests; an owner
## that stages a look for a while (the finale) sets look_override.
func world_look() -> String:
	var pinned := OS.get_environment("ORISON_WORLD_LOOK").strip_edges().to_lower()
	if not pinned.is_empty():
		return pinned
	if not look_override.is_empty():
		return look_override
	if not bool(settings.get("cel_shading", true)):
		return "stock"
	if not game_launched:
		return "cel"
	return str(settings.get("world_look", "comic"))


func apply_user_settings() -> void:
	var fullscreen := bool(settings.get("fullscreen", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
			if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	apply_audio_settings()


func apply_audio_settings(reapply_policy := true) -> void:
	for record in [
		["Master", "master_volume", 0.82],
		["Gameplay", "gameplay_volume", 1.0],
		["Voice", "voice_volume", 1.0],
		["World", "world_volume", 1.0],
		["Music", "music_volume", 1.0],
		["UI", "ui_volume", 1.0],
	]:
		var bus := AudioServer.get_bus_index(str(record[0]))
		if bus >= 0:
			# The -60 dB curve above zero, and a true mute at zero (Steam's
			# Custom Volume Controls, audit gap G15).
			apply_bus_level(bus, float(settings.get(record[1], record[2])))
	if reapply_policy:
		var policy := get_node_or_null("/root/AudioPolicy")
		if policy != null and policy.has_method("reapply_mix"):
			policy.call("reapply_mix")


func audio_bus_db(bus_name: String) -> float:
	var keys := {
		"Master":"master_volume", "Gameplay":"gameplay_volume",
		"Voice":"voice_volume", "World":"world_volume",
		"Music":"music_volume", "UI":"ui_volume",
	}
	var defaults := {"Master":0.82, "Gameplay":1.0, "Voice":1.0,
		"World":1.0, "Music":1.0, "UI":1.0}
	if not keys.has(bus_name):
		return 0.0
	return linear_to_db(maxf(0.001, float(settings.get(
			keys[bus_name], defaults[bus_name]))))


## Sets one category bus to a slider level from 0 to 1. Used by the saved
## settings and by both sheets' live previews. Above zero the bus keeps the
## -60 dB floor; at zero it is truly muted. The sliders own only the mutes
## they make: the bus's earlier mute state (the debug Master toggle, say) is
## remembered when zero mutes it and handed back when the level rises, and a
## level above zero never clears a mute the sliders did not set.
func apply_bus_level(bus: int, level: float) -> void:
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, level)))
	if level <= 0.0:
		if not _volume_mute_restore.has(bus):
			_volume_mute_restore[bus] = AudioServer.is_bus_mute(bus)
		AudioServer.set_bus_mute(bus, true)
	elif _volume_mute_restore.has(bus):
		AudioServer.set_bus_mute(bus, bool(_volume_mute_restore[bus]))
		_volume_mute_restore.erase(bus)


func save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("display", key, settings[key])
	config.save(SETTINGS_PATH)
	apply_user_settings()
	apply_text_scale()


## Re-sizes every remembered label to the saved text and subtitle sizes, and
## tells panels that fit their own text to fit it again.
func apply_text_scale() -> void:
	var sizes := [TextScale.factor(TextScale.TEXT), TextScale.factor(TextScale.SUBTITLE)]
	if sizes == _text_sizes_applied:
		return
	_text_sizes_applied = sizes
	TextScale.refresh(get_tree())
	text_scale_changed.emit()


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for key in settings:
		settings[key] = config.get_value("display", key, settings[key])
	# Labels built from here on read the loaded sizes; only a later change
	# needs the refresh.
	_text_sizes_applied = [clampf(float(settings.text_scale), TextScale.MINIMUM, TextScale.MAXIMUM),
			clampf(float(settings.subtitle_scale), TextScale.MINIMUM, TextScale.MAXIMUM)]


## Blender (Z-up, Y-north) -> Godot (Y-up, -Z north) via the glTF convention.
static func b2g(p: Array) -> Vector3:
	return Vector3(p[0], p[2], -p[1])
