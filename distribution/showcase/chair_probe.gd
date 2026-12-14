extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run with a fresh profile. Stage approaches, then turn through each hold and release.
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
	verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN,"full screen by default")
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.5).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(1.65).timeout
	var hall=demo.orchestra.hall
	var g=demo.gloves
	var eye=demo.player.camera
	for attempt in 3:
		var target=Vector3(11.86,.73,46.34)
		stage(hall,Vector3(13.57,.04,[45.67,47.05,46.34][attempt]),target)
		await create_timer(1.12).timeout
		aim(hall,target)
		var ready=await until(func():return hall.offered() and hall.chair_out>.30,10.)
		verify(ready and hall.chair_out<.5,"invitation "+str(attempt))
		await shot("wait"+str(attempt))
		if attempt==0:await key(KEY_E)
		else:
			var click=InputEventMouseButton.new() if attempt==1 else InputEventJoypadButton.new()
			if attempt==1: click.button_index=MOUSE_BUTTON_LEFT
			else: click.button_index=JOY_BUTTON_A
			click.pressed=true
			Input.parse_input_event(click)
			await process_frame
			click=click.duplicate()
			click.pressed=false
			Input.parse_input_event(click)
		var count=0
		var max_err=0.
		var worst=Vector2.ZERO
		var stop=Time.get_ticks_msec()+2100
		while hall.age-hall.requested<.85 and Time.get_ticks_msec()<stop:
			await RenderingServer.frame_post_draw
			if hall.pull>.99 and g.gesture=="chair":
				var contact=eye.unproject_position(hall.chair_back.global_position)/root.get_visible_rect().size
				var palm=g.camera.unproject_position(g.arms[1].palm_position())/Vector2(g.view.size)
				var delta=palm-contact
				if delta.length()>max_err:
					worst=delta
					max_err=delta.length()
				count+=1
				if count==1 or count==5:await shot("catch"+str(attempt)+"-"+str(count))
				if attempt==2 and count>=2:
					demo.player.global_rotation.y+=PI
					break
		print("CHAIR ",attempt," count ",count," drift ",max_err," worst ",worst)
		verify(count>0 and max_err<.045 and hall.counter.mode<0,"handle grip "+str(attempt))
		if attempt==0:
			Input.action_press("move_back")
			await create_timer(.3).timeout
			Input.action_release("move_back")
			verify(hall.chair_out>.8,"backstep keeps invitation")
		await create_timer(.38).timeout
		await shot("free"+str(attempt))
		verify(g.gesture!="chair" and hall.pull<.01,"release "+str(attempt))
		verify(await until(func():return hall.chair_out<.36,5.),"fold "+str(attempt))
	quit(failures)

func stage(parent,at,target):
	demo.player.global_position=parent.to_global(at)
	demo.player.velocity=Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent,target)

func aim(parent,target):
	var body=demo.player
	var dir=parent.to_global(target)-body.camera.global_position
	body.global_rotation.y=atan2(-dir.x,-dir.z)
	body.camera.rotation=Vector3(atan2(dir.y,Vector2(dir.x,dir.z).length()),0,0)

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
