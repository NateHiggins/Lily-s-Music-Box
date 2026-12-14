extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Run against the isolated showcase with ORISON_SHOWCASE_QA set.
## Stage a close view of each copy, then use keyboard and simulated controller events.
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

func pad(btn):
	var event=InputEventJoypadButton.new()
	event.button_index=btn
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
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
		await create_timer(.36).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(.5).timeout
	var papers=demo.bar_scene.post.readables
	var eye=demo.player.camera
	var back=eye.global_transform
	var physics=demo.player.is_physics_processing()
	demo.player.set_physics_process(false)
	var list=papers.anchors.duplicate()
	if is_instance_valid(papers.dropped):list.append(papers.dropped)
	verify(list.size()==4,"three counter editions and the dropped booklet")
	for i in list.size():
		var page=list[i]
		var tag="copy"+str(i)
		eye.global_transform=page.global_transform*Transform3D(Basis.IDENTITY,Vector3.BACK*.52)
		await shot(tag+"-before")
		verify(papers._aim_index()==i,tag+" in sight")
		papers.interact()
		if not papers.is_open():
			verify(false,tag+" pickup")
			continue
		await create_timer(.36).timeout
		await shot(tag+"-grip")
		verify(papers.current==i and papers.page_art.texture!=null and papers._layer.visible and demo.gloves.gesture=="read",tag+" grip")
		var total=papers.page_count()
		print("EDITION ",papers.TITLES[i]," ",total)
		for n in range(1,total):
			await key(KEY_RIGHT)
			await create_timer(.1).timeout
			if n==1:await shot(tag+"-turn")
			verify(papers.page_index==n and papers.page_art.texture!=null,tag+" leaf "+str(n))
		await pad(JOY_BUTTON_DPAD_RIGHT)
		verify(papers.page_index==total-1,tag+" final page holds")
		if total>1:
			await pad(JOY_BUTTON_DPAD_LEFT)
			verify(papers.page_index==total-2,tag+" pad reverse")
			await key(KEY_HOME)
		for repeat in 4:await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await create_timer(.36).timeout
		await shot(tag+"-zoom")
		verify(papers.zoom>4. and papers.page_index==0,tag+" zoom")
		for side in [-1.,1.]:
			Input.action_press("move_left" if side<0. else "move_right")
			var was=papers._pan
			await create_timer(.32).timeout
			Input.action_release("move_left" if side<0. else "move_right")
			verify((papers._pan.x-was.x)*side<0.,tag+" pan "+str(side))
		await pad(JOY_BUTTON_Y)
		await shot(tag+"-fit")
		verify(papers.zoom==1. and papers._pan.length()<.01,tag+" fit")
		await pad(JOY_BUTTON_B)
		await create_timer(.28).timeout
		verify(not papers.is_open() and not papers._layer.visible and demo.gloves.gesture!="read",tag+" release")
		eye.global_transform=page.global_transform*Transform3D(Basis.IDENTITY,Vector3.BACK*.52)
		papers.interact()
		verify(papers.current==i and papers.zoom==1. and papers.page_index==0,tag+" immediate reuse")
		await key(KEY_ESCAPE)
		if papers.is_open():papers._close()
	eye.global_transform=back
	demo.player.set_physics_process(physics)
	var report=FileAccess.open(folder+"/papers.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(checks,"  "))
	report.close()
	quit(failures)

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
