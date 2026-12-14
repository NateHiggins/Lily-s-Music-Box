extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Include "arc" in the QA directory name for a mid-flight jump.
# Interrupt Vantry before contact, in flight, during the tour and at the rail.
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
	var p=demo.player
	var rain=-1
	var snow=-1
	for i in demo._stops.size():
		if demo._stops[i].title=="Rain":rain=i
		if demo._stops[i].title=="Snow":snow=i
	if mini(rain,snow)<0:quit(4);return
	await key(KEY_ESCAPE)
	verify(demo._roof_panel.visible,"menu")
	demo._view_weather(rain)
	await key(KEY_ESCAPE)
	await create_timer(.6).timeout
	verify(demo._roof_panel.visible and clear(),"cancel before press")
	demo._view_weather(snow)
	verify(await until(func():return demo._travel_age>.28,4.),"departed")
	await pad(JOY_BUTTON_START)
	await create_timer(.45).timeout
	verify(demo._roof_panel.visible and clear(),"cancel in flight")
	for stop in [rain,snow,rain,snow]:
		demo._view_weather(stop)
		await create_timer(.08).timeout
		await key(KEY_ESCAPE)
		verify(demo._roof_panel.visible and clear(),"replace "+str(stop))
	demo._view_weather(rain)
	verify(await until(func():return demo._sky_index==rain and clear(),7.),"last choice wins")
	await shot("rain")
	await key(KEY_ESCAPE)
	demo._begin_tour()
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await create_timer(.22).timeout
	await pad(JOY_BUTTON_B)
	await create_timer(.46).timeout
	verify(clear() and not demo._touring and p.is_physics_processing() and absf(p.camera.fov-78.)<.1,"tour backs out")
	var before_lens=p.camera.cull_mask
	p.camera.set_cull_mask_value(19,false)
	demo._set_scope(true)
	await create_timer(.24).timeout
	demo._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await create_timer(.24).timeout
	verify(not p.camera.get_cull_mask_value(19),"focus loss preserves dry lens layer")
	p.camera.cull_mask=before_lens
	verify(demo._roof_panel.visible and not demo._scoping,"focus loss closes scope")
	await key(KEY_ESCAPE)
	verify(p.is_physics_processing() and not demo._roof_panel.visible,"walk again")
	var deck=demo.world.adapter.root
	p.global_position=deck.to_global(Vector3(3,19.43,-11.38))
	p.global_basis=deck.global_basis.orthonormalized()
	p.velocity=Vector3.ZERO
	await create_timer(.44).timeout
	await key(KEY_ESCAPE)
	demo._view_weather(snow)
	if "arc" in folder:
		await until(func():return demo._travel_age>.3,4.)
	verify(demo._travel_age>.25 if "arc" in folder else demo._travel_waiting,"jump timing")
	print("LEAP ",demo._travel_waiting," ",demo._travel_age," ",deck.to_local(p.global_position))
	var action=InputEventAction.new()
	action.action="jump"
	action.pressed=true
	Input.parse_input_event(action)
	await process_frame
	action.pressed=false
	Input.parse_input_event(action)
	verify(await until(func():return is_instance_valid(demo.street_scene),2.),"jump commits")
	print("LANDING ",demo._travel_waiting," ",demo._travel_age)
	verify(clear() and not demo.roof_active,"no travel or callback after drop")
	if demo.street_scene:
		verify(await until(func():return demo.street_scene.phase==3,10.),"rebound completes")
		verify(p.is_physics_processing() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"street walk")
		verify(clear() and demo.gloves.gesture!="wind","roof gesture cleared")
		await shot("landed")
	quit(failures)

func clear():
	return demo._travel_age<0. and not demo._travel_waiting and not demo._vantry.activation.is_valid() and not demo._vantry.queued_press.is_valid()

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
