extends Node
## Subtitle Options (Lily, access_subtitle_options_20261205; audit gap G8).
## SUBTITLE BACKGROUND (a 0-100% dark band behind dialogue, call lines, Vantry's
## line and captions; default 0%) and SUBTITLE POSITION (bottom or top, for
## captions, call lines and Vantry; the dialogue panel stays put), set through
## each settings sheet's own controls and APPLY, then read off the real
## surfaces: the sound and dream caption layers, Vantry's subtitle, the call
## desk's line and the dialogue panel. The longest real caption, cue or sung
## lyric, is then shown at the largest text and subtitle sizes with a full
## band, at the top and the bottom. Fails unless every section finishes.
## The player's settings are restored and saved back at the end.

const DialoguePanel := preload("res://scripts/ui/case_dialogue_panel.gd")
const Copy := preload("res://scripts/ui/accessibility_copy.gd")
const SECTIONS := ["defaults", "pause_top", "surfaces_top", "dialogue_stays", "dream_alone", "title_bottom", "surfaces_bottom", "longest_at_max", "zero", "restore"]

var failures := 0
var _reached: Array[String] = []
var _saved: Dictionary
var _captions: AudioCaptionLayer
var _dream: DreamCaptionLayer
var _vantry: VantrySubtitle
var _calls: CallInterface
var _dialogue: CaseDialoguePanel
var _dialogue_rect_bottom := Rect2()


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	_saved = GameBoot.settings.duplicate(true)
	get_tree().create_timer(90.0).timeout.connect(func():
		push_error("subtitle options test exceeded its time"); _finish())
	await _defaults()
	if _captions == null:
		_finish()
		return
	await _pause_top()
	await _surfaces_top()
	await _dialogue_stays()
	await _dream_alone()
	await _title_bottom()
	await _surfaces_bottom()
	await _longest_at_max()
	await _zero()
	_restore()
	_finish()


func _frames(count := 2) -> void:
	for _i in count:
		await get_tree().process_frame


## The alpha of the band behind a label, or 0 with none.
func _band(label: Label) -> float:
	if not label.has_theme_stylebox_override("normal"):
		return 0.0
	var box := label.get_theme_stylebox("normal") as StyleBoxFlat
	return box.bg_color.a if box != null else 0.0


## A photo for review when run windowed with SHOT_DIR; none headless.
func _shot(name: String) -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(directory)
	get_viewport().get_texture().get_image().save_png(directory.path_join(name + ".png"))


func _half() -> float:
	return get_viewport().get_visible_rect().size.y * 0.5


func _defaults() -> void:
	check(GameBoot.settings.has("subtitle_background") and GameBoot.settings.has("subtitle_position"),
			"both settings persist with the others")
	GameBoot.settings.subtitle_background = 0.0
	GameBoot.settings.subtitle_position = "bottom"
	# The game's own caption layer, the one the call strip and Vantry stack against.
	_captions = AudioPolicy.caption_layer() as AudioCaptionLayer
	if _captions == null:
		check(false, "the AudioPolicy caption layer exists")
		return
	_vantry = VantrySubtitle.new()
	_vantry.caption_layer = _captions
	add_child(_vantry)
	_calls = CallInterface.new()
	add_child(_calls)
	_dialogue = DialoguePanel.new()
	add_child(_dialogue)
	await _frames()
	_dialogue.present("Mina", "The kettle has been on since four.", [{"text": "Go on.", "action": Callable()}])
	_captions.speak("door closes, left")
	_vantry.show_words("Hello. I am here.")
	_calls._panel.visible = true
	_calls._subtitle.text = "[CALLER]  Is anyone on the line?"
	await _frames(3)
	var row: Label = _captions._live.back().label
	check(_band(row) == 0.0 and _band(_vantry._line) == 0.0 and _band(_calls._subtitle) == 0.0
			and _band(_dialogue._line) == 0.0, "by default (0%) no subtitle has a band: today's look")
	check(row.get_global_rect().position.y > 190.0,
			"by default captions sit below the top strip (row at %.0f)" % row.get_global_rect().position.y)
	_clear_of_desk("by default")
	_dialogue_rect_bottom = _dialogue._line.get_global_rect()
	_reached.append("defaults")


func _pause_top() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await _frames()
	var menu := player.pause_services as PauseServices
	if menu == null or not menu.open():
		check(false, "the pause sheet opens")
		return
	await _frames()
	check(menu.subtitle_background != null and menu.subtitle_position != null
			and menu.subtitle_background.tooltip_text == Copy.SUBTITLE_BACKGROUND_HELP
			and menu.subtitle_position.tooltip_text == Copy.SUBTITLE_POSITION_HELP
			and menu.subtitle_position.get_item_text(0) == "BOTTOM" and menu.subtitle_position.get_item_text(1) == "TOP",
			"the pause sheet offers SUBTITLE BACKGROUND and SUBTITLE POSITION (BOTTOM, TOP) with the shared copy")
	check(is_zero_approx(menu.subtitle_background.value) and menu.subtitle_position.selected == 0,
			"it opens on the defaults, 0% and BOTTOM")
	menu.subtitle_background.value = 0.6
	menu.subtitle_position.select(1)
	menu.apply_button.pressed.emit()
	await _frames()
	check(not menu.is_open and is_equal_approx(float(GameBoot.settings.subtitle_background), 0.6)
			and str(GameBoot.settings.subtitle_position) == "top", "APPLY stores 60% and TOP")
	player.queue_free()
	await _frames()
	_reached.append("pause_top")


func _surfaces_top() -> void:
	_captions.speak("water running, ahead")
	_vantry.show_words("I can help.")
	await _frames(3)
	var row: Label = _captions._live.back().label
	check(is_equal_approx(_band(row), 0.6) and is_equal_approx(_band(_captions._live.front().label), 0.6),
			"caption rows, new and already showing, carry the 60% band")
	check(is_equal_approx(_band(_vantry._line), 0.6) and is_equal_approx(_band(_vantry._speaker), 0.6),
			"Vantry's name and line carry it")
	check(is_equal_approx(_band(_calls._subtitle), 0.6), "the call line carries it")
	check(row.get_global_rect().end.y < _half(),
			"at TOP the caption rows sit in the top half (%s)" % row.get_global_rect())
	var line_rect := _vantry._line.get_global_rect()
	check(line_rect.end.y < _half() and line_rect.position.y >= _captions.occupied_bottom(),
			"Vantry's line sits at the top, below the caption rows (%.0f below %.0f)" % [line_rect.position.y, _captions.occupied_bottom()])
	check(_calls._subtitle.get_parent() == _calls._subtitle_top and _calls._subtitle_top.visible
			and _calls._subtitle.get_global_rect().end.y < _half(),
			"the call line moves out of the desk to the top of the screen")
	var call_rect := _calls._subtitle.get_global_rect()
	check(call_rect.position.y >= _captions.occupied_bottom() and line_rect.position.y >= call_rect.end.y,
			"at the top they stack without overprinting: captions, then the call line, then Vantry (%.0f, %.0f-%.0f, %.0f)"
			% [_captions.occupied_bottom(), call_rect.position.y, call_rect.end.y, line_rect.position.y])
	await _shot("top_60")
	_reached.append("surfaces_top")


## With the call desk open at the bottom, caption rows and Vantry's line sit
## above it instead of printing over its controls.
func _clear_of_desk(when: String) -> void:
	var desk := _calls._panel.get_global_rect()
	var clear := true
	for row: Dictionary in _captions._live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible and label.get_global_rect().intersects(desk):
			clear = false
	clear = clear and not _vantry._line.get_global_rect().intersects(desk) and not _vantry._speaker.get_global_rect().intersects(desk)
	check(clear, "%s nothing prints over the open call desk (desk %s)" % [when, desk])


## Dream captions shown alone, as they are in a dream: the band and the top.
func _dream_alone() -> void:
	_calls._panel.visible = false
	_vantry.clear()
	for row: Dictionary in _captions._live.duplicate():
		_captions._retire(row.label)
	_captions._live.clear()
	_dream = DreamCaptionLayer.new()
	add_child(_dream)
	await _frames()
	_dream.speak("steam vents, ahead")
	await _frames(3)
	var dream_row: Label = _dream._live.back().label
	check(is_equal_approx(_band(dream_row), 0.6) and dream_row.get_global_rect().end.y < _half(),
			"dream captions carry the band and sit at the top")
	await _shot("dream_top_60")
	_dream.queue_free()
	_calls._panel.visible = true
	await _frames()
	_reached.append("dream_alone")


func _dialogue_stays() -> void:
	_dialogue.present("Mina", "The kettle has been on since four.", [{"text": "Go on.", "action": Callable()}])
	await _frames(3)
	check(is_equal_approx(_band(_dialogue._line), 0.6) and is_equal_approx(_band(_dialogue._speaker), 0.6),
			"the dialogue line and speaker carry the band")
	check(_dialogue._line.get_global_rect().position.is_equal_approx(_dialogue_rect_bottom.position),
			"the dialogue panel stays put at TOP (%s, was %s)" % [_dialogue._line.get_global_rect().position, _dialogue_rect_bottom.position])
	_reached.append("dialogue_stays")


func _title_bottom() -> void:
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await _frames()
	screen._open_settings()
	await _frames()
	var background: HSlider = screen._subtitle_background
	var place: OptionButton = screen._subtitle_position
	check(background != null and place != null and is_equal_approx(background.value, 0.6) and place.selected == 1,
			"the title sheet offers the same two options and opens on the saved 60% and TOP")
	var words: Label = background.get_parent().get_child(0)
	check(words.text == Copy.SUBTITLE_BACKGROUND_LABEL + "  60%", "its slider reads its strength: '%s'" % words.text)
	background.value = 0.3
	place.select(0)
	(screen.find_child("ApplyTitleSettings", true, false) as Button).pressed.emit()
	await _frames()
	check(is_equal_approx(float(GameBoot.settings.subtitle_background), 0.3) and str(GameBoot.settings.subtitle_position) == "bottom",
			"the title's APPLY stores 30% and BOTTOM")
	screen.queue_free()
	await _frames()
	_reached.append("title_bottom")


func _surfaces_bottom() -> void:
	_captions.speak("tram bell, behind")
	_vantry.show_words("Oh no. I am okay.")
	await _frames(3)
	var row: Label = _captions._live.back().label
	check(is_equal_approx(_band(row), 0.3) and is_equal_approx(_band(_vantry._line), 0.3) and is_equal_approx(_band(_calls._subtitle), 0.3),
			"captions, Vantry and the call line follow the band down to 30%")
	check(row.get_global_rect().position.y > 190.0,
			"at BOTTOM captions are back below the top strip (row at %.0f)" % row.get_global_rect().position.y)
	check(_vantry._line.get_global_rect().end.y <= _captions.occupied_top() + 0.5,
			"and Vantry stacks above the caption rows again")
	_clear_of_desk("at BOTTOM 30%")
	check(_calls._subtitle.get_parent() == _calls._subtitle_home
			and _calls._subtitle.get_index() == _calls._hint.get_index() + 1 and not _calls._subtitle_top.visible,
			"the call line is back in its place in the desk, below the hint")
	await _shot("bottom_30")
	_reached.append("surfaces_bottom")


## The longest caption the game can print: a cue's caption with the longest
## sector, or a row of the title song's lyrics.
func _longest_caption() -> String:
	var longest := ""
	for cue: Dictionary in AudioPolicy.cues.values():
		var words := "%s — BEHIND RIGHT" % str(cue.get("caption", "")).strip_edges()
		if words.length() > longest.length():
			longest = words
	var song := SongCaptions.new()
	for index in song.cues.size():
		for row: String in song.rows_for(index):
			if row.length() > longest.length():
				longest = row
	return longest


## The longest caption, a short neighbour, a long call line and a long Vantry
## line with the call desk open and a full band, at 100% and at TEXT and
## SUBTITLE SIZE 200%, at the top and the bottom (Lily,
## g8_desk_room_200_20261205): nothing leaves the screen, nothing overprints
## anything else, nothing covers the desk's controls; at 100% nothing covers
## the desk at all. The newest caption always shows; older rows may give way.
func _longest_at_max() -> void:
	var longest := _longest_caption()
	check(longest.length() >= 60, "the longest caption is found (%d characters: '%s')" % [longest.length(), longest])
	var screen := get_viewport().get_visible_rect()
	# The dialogue panel's own place is checked above (dialogue_stays); a
	# resident's dialogue and an open call desk do not share the screen.
	_dialogue.close()
	await _frames()
	for size: float in [1.0, 2.0]:
		for place: String in ["top", "bottom"]:
			var when := "at %s %d%%" % [place.to_upper(), roundi(size * 100.0)]
			GameBoot.settings.text_scale = size
			GameBoot.settings.subtitle_scale = size
			GameBoot.settings.subtitle_background = 1.0
			GameBoot.settings.subtitle_position = place
			GameBoot.apply_text_scale()
			for row: Dictionary in _captions._live.duplicate():
				_captions._retire(row.label)
			_captions._live.clear()
			_captions.speak("door closes — LEFT")
			_captions.speak(longest)
			_vantry.show_words("I am here, and I will stay on the line with you for as long as it takes to find the way out.")
			_calls._subtitle.text = "[CALLER]  Is anyone on the line? I have been ringing since the lamps were lit and nobody answers."
			await _frames(6)
			var shown: Array[Dictionary] = []
			for row: Dictionary in _captions._live:
				shown.append({"name": "caption '%s'" % (row.label as Label).text.left(24), "rect": (row.label as Label).get_global_rect()})
			check(not _captions._live.is_empty() and (_captions._live.back().label as Label).text == longest
					and is_equal_approx(_band(_captions._live.back().label), 1.0),
					"%s the longest caption shows, newest, with its band" % when)
			shown.append({"name": "Vantry's name", "rect": _vantry._speaker.get_global_rect()})
			shown.append({"name": "Vantry's line", "rect": _vantry._line.get_global_rect()})
			shown.append({"name": "the call line", "rect": _calls._subtitle.get_global_rect()})
			if place == "bottom":
				check(_calls._subtitle.get_parent() == _calls._subtitle_home, "%s the call line stays in the desk" % when)
			var desk := _calls._panel.get_global_rect()
			var tools_top := (_calls._tools as Control).get_global_rect().position.y
			var controls := Rect2(desk.position.x, tools_top, desk.size.x, desk.end.y - tools_top)
			var off := []
			var over := []
			var crossed := []
			for a in shown.size():
				var rect: Rect2 = shown[a].rect
				if not screen.encloses(rect):
					off.append("%s %s" % [shown[a].name, rect])
				# At the bottom the call line is the desk's own line, inside it by design.
				var desk_line: bool = place == "bottom" and shown[a].name == "the call line"
				if not desk_line and rect.intersects(controls if size > 1.0 else desk):
					over.append("%s %s" % [shown[a].name, rect])
				for b in range(a + 1, shown.size()):
					if rect.intersects(shown[b].rect):
						crossed.append("%s / %s" % [shown[a].name, shown[b].name])
			check(off.is_empty(), "%s nothing leaves the screen %s" % [when, off])
			check(crossed.is_empty(), "%s nothing overprints anything else %s" % [when, crossed])
			check(over.is_empty(), "%s nothing covers the desk%s (desk %s, controls from %.0f) %s"
					% [when, "'s controls" if size > 1.0 else "", desk, tools_top, over])
			await _shot("longest_%s_%d" % [place, roundi(size * 100.0)])
	_reached.append("longest_at_max")


func _zero() -> void:
	GameBoot.settings.subtitle_background = 0.0
	_captions.speak("radiator knocks, left")
	await _frames(3)
	check(_band(_captions._live.back().label) == 0.0 and _band(_vantry._line) == 0.0 and _band(_calls._subtitle) == 0.0,
			"at 0% every band is taken away again")
	_reached.append("zero")


func _restore() -> void:
	GameBoot.settings = _saved
	GameBoot.apply_text_scale()
	GameBoot.save_settings()
	_reached.append("restore")


func _finish() -> void:
	for section: String in SECTIONS:
		check(section in _reached, "section %s ran to its end" % section)
	print("SUBTITLE OPTIONS: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
