extends Node
## Text scale stage 2 (design/ACCESSIBILITY_TEXT_SCALE_PLAN_2026-12-02.md; Lily's
## rulings text_scale_small_labels_20261202 and text_scale_subtitle_size_20261202).
## One authority sizes 2D text: TEXT SIZE for the interface, a separate SUBTITLE
## SIZE for dialogue and captions, a 13 px floor, and a change re-sizes what is
## already on screen. Both settings sheets offer them. At 200% the call panel and
## the caption band stay on the canvas. Settings are changed in memory and
## restored; nothing is written to the player's settings file.

const Copy := preload("res://scripts/ui/accessibility_copy.gd")
const DialoguePanel := preload("res://scripts/ui/case_dialogue_panel.gd")

var failures := 0
const SECTIONS: Array[StringName] = [&"authority", &"refresh", &"sheets", &"subtitles", &"call_at_double"]
var _reached: Array[StringName] = []
var _finished := false
var _saved: Dictionary


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	_saved = GameBoot.settings.duplicate(true)
	# A script error aborts the section it happens in, and the run would
	# otherwise end green on the checks already made: every section must be
	# seen to finish, and the guard reports any that did not.
	get_tree().create_timer(25).timeout.connect(func():
		push_error("text scale test exceeded its time"); _finish())
	_authority()
	_reached.append(&"authority")
	await _refresh()
	_reached.append(&"refresh")
	await _sheets()
	_reached.append(&"sheets")
	await _subtitles()
	_reached.append(&"subtitles")
	await _call_at_double()
	_reached.append(&"call_at_double")
	_finish()


## Windowed runs photograph each surface at 200% for review.
func _shot(label: String) -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(label + ".png"))


func _set_sizes(text: float, subtitle: float) -> void:
	GameBoot.settings.text_scale = text
	GameBoot.settings.subtitle_scale = subtitle
	GameBoot.apply_text_scale()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	for section: StringName in SECTIONS:
		check(_reached.has(section), "the %s section ran to its end" % section)
	GameBoot.settings = _saved
	GameBoot.apply_text_scale()
	print("TEXT SCALE: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)


func _authority() -> void:
	_set_sizes(1.0, 1.0)
	check(TextScale.factor() == 1.0 and TextScale.px(16) == 16, "at 100% a 16 px label stays 16 px")
	check(TextScale.px(10) == 13 and TextScale.px(11) == 13, "nothing is drawn below 13 px (ruling: raise 10-11 px)")
	_set_sizes(2.0, 1.0)
	check(TextScale.px(16) == 32 and TextScale.px(16, TextScale.SUBTITLE) == 16,
			"TEXT SIZE doubles the interface and leaves subtitles alone")
	_set_sizes(1.0, 1.5)
	check(TextScale.px(16) == 16 and TextScale.px(16, TextScale.SUBTITLE) == 24,
			"SUBTITLE SIZE is its own setting")
	GameBoot.settings.text_scale = 9.0
	check(TextScale.factor() == TextScale.MAXIMUM, "the size is held to 100-200%")
	_set_sizes(1.0, 1.0)


func _refresh() -> void:
	var label := Label.new()
	label.text = "SAMPLE"
	add_child(label)
	TextScale.size(label, 15)
	var caption := Label.new()
	add_child(caption)
	TextScale.apply(caption, TextScale.SUBTITLE)
	var plain := CheckBox.new()
	plain.text = "PLAIN"
	add_child(plain)
	await get_tree().process_frame
	check(plain.get_theme_font_size("font_size") == 16, "a checkbox that sets no size starts at 16 px")
	var heard := []
	GameBoot.text_scale_changed.connect(func(): heard.append(true))
	check(label.get_theme_font_size("font_size") == 15 and caption.get_theme_font_size("font_size") == 16,
			"labels start at their base sizes")
	_set_sizes(1.5, 2.0)
	await get_tree().process_frame
	check(label.get_theme_font_size("font_size") == 23, "a change re-sizes a label already on screen (15 -> 23)")
	check(caption.get_theme_font_size("font_size") == 32, "and a default-size caption by the subtitle size (16 -> 32)")
	check(plain.get_theme_font_size("font_size") == 24,
			"a checkbox that sets no size follows to 24 px at 150%% (%d)" % plain.get_theme_font_size("font_size"))
	check(heard.size() == 1, "panels that fit their own text are told once")
	GameBoot.apply_text_scale()
	check(heard.size() == 1, "saving again unchanged tells no one")
	_set_sizes(1.0, 1.0)
	check(label.get_theme_font_size("font_size") == 15 and ThemeDB.get_default_theme().default_font_size == 16,
			"back at 100% everything is its old size")
	check(plain.get_theme_font_size("font_size") == 16, "and the checkbox is back to 16 px")
	label.queue_free()
	caption.queue_free()
	plain.queue_free()


func _sheets() -> void:
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var text_slider: HSlider = screen._text_size
	var subtitle_slider: HSlider = screen._subtitle_size
	check(text_slider != null and subtitle_slider != null and text_slider.min_value == 1.0 and text_slider.max_value == 2.0,
			"the title sheet offers TEXT SIZE and SUBTITLE SIZE, 100-200%")
	screen._reset_settings_controls()
	var words: Label = text_slider.get_parent().get_child(0)
	check(words.text == Copy.TEXT_SIZE_LABEL + "  100%", "the title's slider reads its size: '%s'" % words.text)
	text_slider.value = 1.4
	check(words.text == Copy.TEXT_SIZE_LABEL + "  140%", "and follows it")
	_set_sizes(2.0, 2.0)
	screen._open_settings()
	await _shot("title_settings_200")
	_set_sizes(1.0, 1.0)
	screen.queue_free()
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Node = player.pause_services
	menu.open()
	await get_tree().process_frame
	check(menu.text_size != null and menu.subtitle_size != null
			and menu.text_size.tooltip_text == Copy.TEXT_SIZE_HELP and menu.subtitle_size.tooltip_text == Copy.SUBTITLE_SIZE_HELP,
			"the pause sheet offers the same two sizes with the same copy")
	_set_sizes(2.0, 2.0)
	await _shot("pause_sheet_200")
	_set_sizes(1.0, 1.0)
	menu.subtitle_size.value = 1.7
	GameBoot.settings.subtitle_scale = menu.subtitle_size.value
	GameBoot.apply_text_scale()
	check(is_equal_approx(TextScale.factor(TextScale.SUBTITLE), 1.7), "the pause sheet's value is the one the game reads")
	menu.close(false)
	player.queue_free()
	_set_sizes(1.0, 1.0)
	await get_tree().process_frame


func _subtitles() -> void:
	_set_sizes(1.0, 2.0)
	var panel := DialoguePanel.new()
	add_child(panel)
	await get_tree().process_frame
	panel.present("Mina", "The kettle has been on since four.", [{"text": "Go on.", "action": Callable()}])
	await get_tree().process_frame
	await get_tree().process_frame
	check(panel._speaker.get_theme_font_size("font_size") == DialoguePanel.SPEAKER_SIZE * 2,
			"at 200% subtitles the speaker's name is twice its size")
	check(panel._line.get_theme_font_size("font_size") >= DialoguePanel.REPLY_SIZE * 2
			and panel._line.get_theme_font_size("font_size") <= DialoguePanel.LINE_SIZE * 2,
			"the spoken line fits between twice the reply and twice the line size (%d)" % panel._line.get_theme_font_size("font_size"))
	var replies: Array = panel._choices.find_children("*", "Button", true, false)
	check(replies.size() == 1 and (replies[0] as Button).get_theme_font_size("font_size") == DialoguePanel.REPLY_SIZE * 2
			and (replies[0] as Button).is_visible_in_tree() and (replies[0] as Button).size.y >= DialoguePanel.REPLY_SIZE * 2,
			"the reply renders at twice its size (%s)" % [str((replies[0] as Button).get_theme_font_size("font_size")) if not replies.is_empty() else "none"])
	await _shot("dialogue_subtitles_200")
	_set_sizes(1.0, 1.0)
	await get_tree().process_frame
	check(panel._line.get_theme_font_size("font_size") <= DialoguePanel.LINE_SIZE,
			"a smaller subtitle size re-fits the open line")
	panel.queue_free()
	var captions := preload("res://scripts/ui/audio_caption_layer.gd").new()
	add_child(captions)
	await get_tree().process_frame
	_set_sizes(1.0, 2.0)
	if captions.has_method("speak"):
		captions.speak("[A door shuts, behind you]")
	await get_tree().process_frame
	await get_tree().process_frame
	var band := captions._margin as Control
	check(band != null and band.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y + 0.5,
			"at 200% the caption band grows upward and stays on the canvas")
	await _shot("captions_200")
	captions.queue_free()
	_set_sizes(1.0, 1.0)


func _call_at_double() -> void:
	_set_sizes(2.0, 2.0)
	var calls := CallInterface.new()
	add_child(calls)
	await get_tree().process_frame
	calls._panel.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	var view := get_viewport().get_visible_rect()
	var rect := calls._panel.get_global_rect()
	calls._header.text = "VANTRY REMOTE SERVICE · NIGHT CIRCUIT — CASE #12 · 4B · \"A LONG CASE TITLE FOR THE WIDTH\""
	calls._hint.text = "The line is quiet. It has not been quiet before, and it will not be quiet again tonight."
	await get_tree().process_frame
	await get_tree().process_frame
	rect = calls._panel.get_global_rect()
	check(rect.position.x >= 0.0 and rect.end.x <= view.end.x + 0.5 and rect.position.y >= 0.0 and rect.end.y <= view.end.y + 0.5,
			"at 200%% the desk panel stays on the canvas (%s in %s)" % [rect, view.size])
	await _shot("call_desk_200")
	check(calls._subtitle.get_theme_font_size("font_size") == 26, "the call subtitle follows the subtitle size (13 -> 26)")
	calls.queue_free()
	_set_sizes(1.0, 1.0)
