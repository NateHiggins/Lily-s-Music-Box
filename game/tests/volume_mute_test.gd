extends Node
## Custom Volume Controls (Steam accessibility audit, gap G15): each of the six
## category sliders mutes its bus outright at zero and brings it back when
## raised, both through the saved settings (GameBoot.apply_audio_settings) and
## through the pause sheet's live preview. Above zero the -60 dB curve is kept.
## Settings and bus state are restored at the end; nothing is saved to disk.

const CATEGORIES := [
	["Master", "master_volume"],
	["Gameplay", "gameplay_volume"],
	["Voice", "voice_volume"],
	["World", "world_volume"],
	["Music", "music_volume"],
	["UI", "ui_volume"],
]
const SECTIONS := ["buses", "settings", "floor", "foreign", "preview", "ui_back", "routes"]

var failures := 0
var _reached: Array[String] = []
var _saved: Dictionary
var _finished := false


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	_saved = GameBoot.settings.duplicate(true)
	get_tree().create_timer(60.0).timeout.connect(func():
		push_error("volume mute test exceeded its time"); _finish())
	_buses()
	_settings_path()
	_floor()
	_foreign_mute()
	await _preview_path()
	await _ui_back()
	_routes()
	_finish()


func _bus(name: String) -> int:
	return AudioServer.get_bus_index(name)


func _set_level(key: String, level: float) -> void:
	GameBoot.settings[key] = level


## Only the named category is muted; the other five are not.
func _only_muted(name: String) -> bool:
	for record in CATEGORIES:
		if AudioServer.is_bus_mute(_bus(record[0])) != (record[0] == name):
			return false
	return true


func _none_muted() -> bool:
	for record in CATEGORIES:
		if AudioServer.is_bus_mute(_bus(record[0])):
			return false
	return true


func _buses() -> void:
	var policy := get_node_or_null("/root/AudioPolicy")
	if policy != null and policy.has_method("ensure_bus_tree"):
		policy.call("ensure_bus_tree")
	var present := true
	for record in CATEGORIES:
		present = present and _bus(record[0]) >= 0
	check(present, "all six category buses exist")
	for record in CATEGORIES:
		_set_level(record[1], 1.0)
	GameBoot.apply_audio_settings()
	check(_none_muted(), "at full volume no category is muted")
	_reached.append("buses")


func _settings_path() -> void:
	for record in CATEGORIES:
		var name: String = record[0]
		var key: String = record[1]
		_set_level(key, 0.0)
		GameBoot.apply_audio_settings()
		check(_only_muted(name), "%s at zero mutes %s and nothing else" % [key, name])
		_set_level(key, 0.5)
		GameBoot.apply_audio_settings(false)
		check(not AudioServer.is_bus_mute(_bus(name))
				and absf(AudioServer.get_bus_volume_db(_bus(name)) - linear_to_db(0.5)) < 0.01,
				"%s raised to 50%% unmutes %s at %.2f dB" % [key, name, AudioServer.get_bus_volume_db(_bus(name))])
		_set_level(key, 1.0)
		GameBoot.apply_audio_settings()
		check(_none_muted(), "%s back at full leaves nothing muted" % key)
	_reached.append("settings")


func _floor() -> void:
	# Above zero the curve keeps its -60 dB floor and never mutes.
	_set_level("music_volume", 0.0005)
	GameBoot.apply_audio_settings(false)
	var music := _bus("Music")
	check(not AudioServer.is_bus_mute(music)
			and absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.001)) < 0.01,
			"a level just above zero is the -60 dB floor, not a mute (%.2f dB)" % AudioServer.get_bus_volume_db(music))
	_set_level("music_volume", 0.01)
	GameBoot.apply_audio_settings(false)
	check(not AudioServer.is_bus_mute(music)
			and absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.01)) < 0.01,
			"1%% plays at %.2f dB, unmuted" % AudioServer.get_bus_volume_db(music))
	_set_level("music_volume", 1.0)
	GameBoot.apply_audio_settings()
	_reached.append("floor")


## A mute the sliders did not make (the debug panel's Master toggle) is never
## lifted by the settings: not by applying unrelated levels, and not when a
## slider goes to zero and back.
func _foreign_mute() -> void:
	var master := _bus("Master")
	AudioServer.set_bus_mute(master, true)
	_set_level("music_volume", 0.6)
	GameBoot.apply_audio_settings()
	check(AudioServer.is_bus_mute(master), "applying an unrelated level keeps an outside Master mute")
	_set_level("master_volume", 0.0)
	GameBoot.apply_audio_settings()
	check(AudioServer.is_bus_mute(master), "Master at zero is muted")
	_set_level("master_volume", 0.7)
	GameBoot.apply_audio_settings()
	check(AudioServer.is_bus_mute(master), "raising Master again hands back the outside mute, not an unmute")
	GameBoot.apply_bus_level(master, 0.0)
	GameBoot.apply_bus_level(master, 0.4)
	check(AudioServer.is_bus_mute(master), "a preview through zero and back keeps it too")
	AudioServer.set_bus_mute(master, false)
	_set_level("music_volume", 1.0)
	_set_level("master_volume", 1.0)
	GameBoot.apply_audio_settings()
	check(_none_muted(), "once the outside mute is lifted, nothing stays muted")
	_reached.append("foreign")


func _preview_path() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().process_frame
	var menu := player.pause_services as PauseServices
	check(menu != null and menu.sliders.size() == CATEGORIES.size(),
			"the pause sheet has a slider for each of the six categories")
	if menu != null:
		# The real path: open() seeds each slider from the committed levels
		# (all at 100% here) without a signal, as a player finds it.
		check(menu.open(), "the pause sheet opens")
		await get_tree().process_frame
		for record in CATEGORIES:
			var name: String = record[0]
			var slider: HSlider = menu.sliders.get(record[1])
			if slider == null:
				check(false, "pause slider for %s" % record[1])
				continue
			check(is_equal_approx(slider.value, 1.0), "opening seeds %s at its committed 100%%" % record[1])
			slider.value = 0.0
			check(AudioServer.is_bus_mute(_bus(name)), "dragging %s to zero in the pause sheet mutes %s" % [record[1], name])
			slider.value = 0.4
			check(not AudioServer.is_bus_mute(_bus(name))
					and absf(AudioServer.get_bus_volume_db(_bus(name)) - linear_to_db(0.4)) < 0.01,
					"dragging it back to 40%% unmutes %s at %.2f dB" % [name, AudioServer.get_bus_volume_db(_bus(name))])
		# Cancelling a preview left at zero: leaving without saving reapplies
		# the committed levels (PauseServices.close), and that lifts the mute.
		var music: HSlider = menu.sliders.get("music_volume")
		if music != null:
			music.value = 0.0
			check(AudioServer.is_bus_mute(_bus("Music")), "a preview left at zero mutes Music")
		menu.close(false)
		await get_tree().process_frame
		check(not menu.is_open and _none_muted(), "closing without saving restores the committed levels with nothing muted")
	player.queue_free()
	await get_tree().process_frame
	_reached.append("preview")


## The real UI route: each sheet's own Back / Return-without-saving button,
## pressed after a preview through zero. A committed level above zero comes
## back unmuted at its dB; a committed zero stays muted after a preview above it.
func _ui_back() -> void:
	var music := _bus("Music")
	# Pause sheet.
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().process_frame
	var menu := player.pause_services as PauseServices
	var back := menu.find_child("ReturnWithoutSaving", true, false) as Button if menu != null else null
	check(menu != null and back != null, "the pause sheet and its Return-without-saving button exist")
	if menu != null and back != null:
		for committed: float in [0.8, 0.0]:
			_set_level("music_volume", committed)
			GameBoot.apply_audio_settings()
			check(menu.open(), "pause opens (committed Music %.1f)" % committed)
			await get_tree().process_frame
			var slider: HSlider = menu.sliders.get("music_volume")
			slider.value = 0.5 if committed == 0.0 else 0.0
			check(AudioServer.is_bus_mute(music) == (committed != 0.0),
					"pause preview at %.1f is %s" % [slider.value, "muted" if committed != 0.0 else "unmuted"])
			back.pressed.emit()
			await get_tree().process_frame
			check(not menu.is_open, "Return without saving closes the pause sheet")
			_expect_committed(music, committed, "pause Return")
	player.queue_free()
	await get_tree().process_frame
	# Title sheet.
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var title_back := screen.find_child("CancelTitleSettings", true, false) as Button
	check(title_back != null, "the title sheet's BACK button exists")
	if title_back != null:
		for committed: float in [0.8, 0.0]:
			_set_level("music_volume", committed)
			GameBoot.apply_audio_settings()
			screen._open_settings()
			await get_tree().process_frame
			var slider: HSlider = screen._music_volume
			slider.value = 0.5 if committed == 0.0 else 0.0
			check(AudioServer.is_bus_mute(music) == (committed != 0.0),
					"title preview at %.1f is %s" % [slider.value, "muted" if committed != 0.0 else "unmuted"])
			title_back.pressed.emit()
			await get_tree().process_frame
			check(not screen._settings_layer.visible, "BACK closes the title sheet")
			_expect_committed(music, committed, "title BACK")
	screen.queue_free()
	await get_tree().process_frame
	_set_level("music_volume", 1.0)
	GameBoot.apply_audio_settings()
	check(_none_muted(), "after both sheets nothing is left muted")
	_reached.append("ui_back")


func _expect_committed(bus: int, committed: float, route: String) -> void:
	if committed <= 0.0:
		check(AudioServer.is_bus_mute(bus), "%s keeps a committed zero muted" % route)
	else:
		check(not AudioServer.is_bus_mute(bus)
				and absf(AudioServer.get_bus_volume_db(bus) - GameBoot.audio_bus_db("Music")) < 0.01,
				"%s restores committed %.1f unmuted (%.2f dB)" % [route, committed, AudioServer.get_bus_volume_db(bus)])


## The sounds that used to bypass the category sliders now sit under them:
## the songbook's PA and the phonautogram reader under Music, thunder under
## World, and the mirror motor under Gameplay.
func _routes() -> void:
	var pa := BarPA.ensure_bus()
	check(AudioServer.get_bus_send(pa) == &"Diegetic", "the songbook PA sends to Diegetic, under MUSIC")
	var reader := PhonautogramReader.ensure_bus()
	check(AudioServer.get_bus_send(reader) == &"Diegetic", "the phonautogram reader sends to Diegetic, under MUSIC")
	var mic := BarPA.ensure_mic_bus()
	check(mic != null and AudioServer.is_bus_mute(AudioServer.get_bus_index(BarPA.MIC_BUS)), "MicRecord stays muted")
	var lightning := FileAccess.get_file_as_string("res://scripts/building/deterministic_lightning_manager.gd")
	check(lightning.contains('voice.bus="Weather"') and not lightning.contains('"SFX"'), "thunder plays on Weather, under WORLD")
	var mirror := FileAccess.get_file_as_string("res://scripts/game/prologue_mirror_crossing.gd")
	check(mirror.contains('_motor.bus="Interaction"') and not mirror.contains('"SFX"'), "the mirror motor plays on Interaction, under GAMEPLAY")
	_reached.append("routes")


func _finish() -> void:
	if _finished:
		return
	_finished = true
	for section in SECTIONS:
		check(section in _reached, "section %s ran to its end" % section)
	GameBoot.settings = _saved
	GameBoot.apply_audio_settings()
	print("VOLUME MUTE: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
