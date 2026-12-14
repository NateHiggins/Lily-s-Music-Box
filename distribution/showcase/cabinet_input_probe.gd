extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Exercise cabinet ownership from the aisle through input events.
# Entry positions are staged. No physical controller is required.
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
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.5).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(1.5).timeout
	var hall=demo.bar_scene.post.encore
	var p=demo.player
	var c=hall.counter
	c.postcard_folder=folder
	for lap in 2:
		for slot in hall.MARKS.size():
			var mark=hall.MARKS[slot]
			var start=Vector3(14.,.04,mark.z)
			var end=mark+Vector3.UP*1.31
			stage(hall,start,end)
			await create_timer(.34).timeout
			aim(hall,end)
			await create_timer(.18).timeout
			var tag=str(lap)+"-"+str(slot)
			var home=p.camera.transform
			var lens=p.camera.fov
			print("AIM ",tag," ",hall.post.hint.text," ",hall.to_local(p.global_position))
			verify(hall.target==slot and hall.sign_index<0,"aim "+tag)
			if lap:await pad(JOY_BUTTON_A)
			else:await key(KEY_E)
			await create_timer(.56).timeout
			verify(c.mode==slot and c.controls.visible and not p.is_physics_processing(),"seated "+tag)
			if c.mode!=slot:
				await shot("miss"+tag)
				if c.mode>=0:c.close()
				continue
			var bounds=c.guide.get_rect()
			print("GUIDE ",tag," ",bounds," ",root.get_visible_rect())
			verify(root.get_visible_rect().encloses(bounds) and bounds.size.y>10.,"hint visible "+tag)
			if not lap:await shot("seated"+tag)
			if slot==2 and not lap:
				await key(KEY_ENTER)
				await create_timer(.42).timeout
				var prints=0
				for file in DirAccess.get_files_at(folder):
					if file.begins_with("Postcard-") and file.ends_with(".png"):prints+=1
				verify(prints==1 and c.guide.visible and not c.printing,"postcard saved and guide returns")
			if slot==3:
				verify(c.hush.shell!=null,"organ boots "+tag)
				if lap:await pad(JOY_BUTTON_BACK)
				else:await key(KEY_E)
			else:
				if lap:
					await pad(JOY_BUTTON_START)
					await create_timer(.21).timeout
					verify(paused and c.mode==slot,"pause "+tag)
					if paused:await key(KEY_ESCAPE)
					await create_timer(.19).timeout
					verify(not paused and c.mode==slot,"resume "+tag)
					if paused:quit(5);return
					await pad(JOY_BUTTON_B)
				else:await key(KEY_ESCAPE)
			await create_timer(.33).timeout
			print("EXIT ",tag," ",c.mode," ",p.camera.fov," ",p.camera.transform.origin," ",Input.mouse_mode)
			verify(c.mode<0 and not paused and p.is_physics_processing() and not c.controls.visible,"walking "+tag)
			verify(absf(lens-p.camera.fov)<.1 and p.camera.transform.basis.is_equal_approx(home.basis) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"restore "+tag)
			if c.mode>=0:c.close()
	quit(failures)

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
