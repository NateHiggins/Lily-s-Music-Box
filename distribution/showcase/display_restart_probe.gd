extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run twice with the same disposable profile, second QA directory
# containing "return". Do not pass window mode flags on launch.
func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	var returning="return" in folder
	var card=demo.pause_card
	var mode=DisplayServer.window_get_mode()
	print("START MODE ",mode," settings ",OS.get_user_data_dir())
	verify(mode==(DisplayServer.WINDOW_MODE_WINDOWED if returning else DisplayServer.WINDOW_MODE_FULLSCREEN),"stored mode on launch")
	await shot("start")
	demo._finish_roof(true)
	await create_timer(1.6).timeout
	await pad(JOY_BUTTON_START)
	await create_timer(.25).timeout
	verify(paused and card.visible and card.resume_button.has_focus(),"start opens intermission")
	if not paused:quit(5);return
	if not await reach(card.settings_button):quit(6);return
	await pad(JOY_BUTTON_A)
	await create_timer(.25).timeout
	verify(card.controls.visible and card.volume.has_focus(),"settings open")
	if not await reach(card.display_button):quit(7);return
	await shot("before")
	await pad(JOY_BUTTON_A)
	await create_timer(.66).timeout
	await shot("after")
	var wanted=DisplayServer.WINDOW_MODE_FULLSCREEN if returning else DisplayServer.WINDOW_MODE_WINDOWED
	verify(DisplayServer.window_get_mode()==wanted and card.display_button.has_focus(),"switch without losing focus")
	await key(KEY_F11)
	await create_timer(.5).timeout
	verify(DisplayServer.window_get_mode()==mode,"F11 restores prior mode")
	await key(KEY_F11)
	await create_timer(.5).timeout
	verify(DisplayServer.window_get_mode()==wanted,"F11 round trip")
	await pad(JOY_BUTTON_B)
	await create_timer(.16).timeout
	verify(card.settings_button.has_focus(),"back to settings button")
	await pad(JOY_BUTTON_B)
	await create_timer(.25).timeout
	verify(not paused and not card.visible and demo.player.is_physics_processing(),"resume walk")
	var cfg=ConfigFile.new()
	verify(cfg.load("user://showcase_controls.cfg")==OK and cfg.get_value("display","fullscreen",null)==returning,"saved choice")
	await shot("walk")
	quit(failures)

func reach(control):
	for i in 6:
		print("FOCUS ",root.gui_get_focus_owner())
		if control.has_focus():
			verify(true,"reach "+control.text)
			return true
		await pad(JOY_BUTTON_DPAD_DOWN)
		await create_timer(.16).timeout
	await shot("focus-failed")
	verify(false,"reach "+control.text)
	return false

func pad(button):
	var event=InputEventJoypadButton.new()
	event.button_index=button
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	await process_frame

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
