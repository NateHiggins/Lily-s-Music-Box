extends Node
## Lily's accessibility rulings of 2026-12-01, exercised through their owners:
## access_call_timer_20261201 (a call can wait, silence stays an answer),
## access_vantry_subtitles_20261201 (his spoken words shown as residents' are)
## and access_dream_warning_20261201 (a sudden-only dream begins gradually for
## a player who asked to be warned). Settings changed here are restored.

const DialoguePanel := preload("res://scripts/ui/case_dialogue_panel.gd")
const Session := preload("res://scripts/device/companion_session.gd")
const Copy := preload("res://scripts/ui/accessibility_copy.gd")

var failures := 0
var _saved: Dictionary


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	_saved = GameBoot.settings.duplicate(true)
	get_tree().create_timer(90).timeout.connect(func():
		push_error("access rulings test exceeded its time"); _finish())
	await _call_timer()
	await _vantry_subtitles()
	_dream_warning()
	await _surfaces()
	_finish()


func _finish() -> void:
	GameBoot.settings = _saved
	print("ACCESS RULINGS: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)


func _call_timer() -> void:
	for stopped in [false, true]:
		GameBoot.settings.stop_call_timer = stopped
		var calls := CallInterface.new()
		add_child(calls)
		await get_tree().process_frame
		calls._load_case()
		# The response window opens from TRANSMISSION, as the routed signal leaves it.
		calls.stage = CallInterface.Stage.TRANSMISSION
		calls._open_response("")
		var say_nothing := calls.find_child("SayNothing", true, false) as Button
		if stopped:
			check(calls._silence_left < 0.0, "STOP THE CALL TIMER: the reply window does not count down")
			check(say_nothing != null and say_nothing.visible, "STOP THE CALL TIMER: SAY NOTHING is offered")
			await get_tree().create_timer(0.3).timeout
			check(calls.outcome == "", "STOP THE CALL TIMER: the call waits")
			say_nothing.pressed.emit()
			check(calls.outcome == str(calls._case.timeout),
					"SAY NOTHING answers as silence does: outcome '%s'" % calls.outcome)
		else:
			check(calls._silence_left > 0.0, "by default the reply window counts down as before")
			check(say_nothing != null and not say_nothing.visible, "by default no SAY NOTHING reply is shown")
			calls._silence_left = 0.01
			await get_tree().create_timer(0.1).timeout
			check(calls.outcome == str(calls._case.timeout), "by default silence still answers when the window runs out")
		calls.queue_free()
		await get_tree().process_frame
	GameBoot.settings.stop_call_timer = bool(_saved.get("stop_call_timer", false))


func _vantry_subtitles() -> void:
	check(VantrySubtitle.words_for_caption("Vantry: I can help.") == "I can help.",
			"Vantry's words are his cue's authored caption without its source tag")
	check(VantrySubtitle.words_for_caption("Companion: rounded answering babble") == "",
			"his wordless babble is not subtitled as speech")
	var session := Session.new()
	# No carrier here: retired keeps its world-bound process idle; show_spoken
	# is the production path from _say() to the subtitle.
	session.retired = true
	session.subtitle = VantrySubtitle.new()
	add_child(session)
	session.add_child(session.subtitle)
	await get_tree().process_frame
	session.show_spoken(&"companion_say_offer")
	var sub: VantrySubtitle = session.subtitle
	check(sub.visible and sub.shown_text() == "I can help.", "a spoken cue shows his words: " + sub.shown_text())
	var speaker := sub.find_child("Speaker", true, false) as Label
	var line := sub.find_child("Line", true, false) as Label
	check(speaker.text == "Vantry"
			and speaker.get_theme_font_size("font_size") == DialoguePanel.SPEAKER_SIZE
			and line.get_theme_font_size("font_size") == DialoguePanel.LINE_SIZE
			and speaker.get_theme_color("font_color") == DialoguePanel.SPEAKER
			and line.get_theme_color("font_color") == DialoguePanel.INK,
			"the subtitle uses the residents' speaker and line faces, sizes and ink")
	check(GameBoot.settings.get("vantry_subtitles", null) == null, "the subtitle is always on: there is no switch")
	await get_tree().create_timer(VantrySubtitle.MIN_SECONDS + 0.4).timeout
	check(not sub.visible, "the subtitle clears after its reading time")
	session.show_spoken(&"companion_babble_acknowledgement")
	check(not sub.visible, "a babble cue shows no subtitle")
	session.queue_free()
	await get_tree().process_frame


func _dream_warning() -> void:
	var director := SleepPressureDirector.new()
	check(director.choose_onset_form(["sudden"], "a1b2", true) == "gradual",
			"ALWAYS WARN: a sudden-only dream begins gradually")
	check(director.choose_onset_form(["gradual", "sudden"], "a1b2", true) == "gradual",
			"ALWAYS WARN: a dream allowing both begins gradually")
	check(director.choose_onset_form(["sudden"], "a1b2", false) == "sudden",
			"without the warning a sudden-only dream stays sudden")
	check(director.choose_onset_form([], "a1b2", true) == "",
			"a profile with no onset still arms nothing")
	check(is_equal_approx(SleepPressureDirector.GRADUAL_FALLBACK_SECONDS, 2.6),
			"a profile naming no gradual length uses the 2.6 s teaching onset")
	director.free()


func _surfaces() -> void:
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	check(screen._call_timer.text == Copy.CALL_TIMER_LABEL, "the title offers STOP THE CALL TIMER")
	screen.queue_free()
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Node = player.pause_services
	menu.open()
	await get_tree().process_frame
	check(menu.call_timer.text == Copy.CALL_TIMER_LABEL, "the pause sheet offers STOP THE CALL TIMER")
	menu.close(false)
	player.queue_free()
	await get_tree().process_frame
