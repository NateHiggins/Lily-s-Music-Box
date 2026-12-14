extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run with a fresh profile. A fresh dry bill with "dry" in the folder name, otherwise a scripted rain stop.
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
	var wet="dry" not in folder
	if wet:
		for i in demo._stops.size():
			if demo._stops[i].title=="Rain":
				demo._visit_stop(i,true)
				break
		await create_timer(4.6).timeout
	demo._finish_roof(false)
	await create_timer(5.6).timeout
	var street=demo.street_scene
	var room=street.bar
	var body=demo.player
	var road=demo.orchestra.road
	var g=demo.gloves
	var eye=body.camera
	stage(room,Vector3(5.32,.11,25.62),Vector3(8.8,.25,25.62))
	await create_timer(.56).timeout
	verify(road.rain==wet,"expected weather "+str(wet))
	eye.rotation.x=-1.19
	await shot("before")
	var draw=road.get_node_or_null("SeamWater")
	if not draw:verify(false,"missing water");quit(4);return
	var idle=[]
	for i in 32:
		await RenderingServer.frame_post_draw
		if i>5:idle.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	idle.sort()
	print("IDLE median draws ",idle[idle.size()/2])
	if draw:verify(not draw.visible,"idle dry draw disabled")
	for direction in [1,-1]:
		var start=road.answers
		var hit=road.struck_at
		var notes=[]
		var stop=Time.get_ticks_msec()+9000
		var to=13.98 if direction==1 else 5.23
		aim(room,Vector3(to,.12,25.62))
		eye.rotation.x=-1.18
		var peak=0
		var taken=0
		Input.action_press("move_forward")
		while (to-room.to_local(body.global_position).x)*direction>.18 and Time.get_ticks_msec()<stop:
			await RenderingServer.frame_post_draw
			if road.struck_at!=hit:
				notes.append(road.struck)
				hit=road.struck_at
			if draw and draw.visible:peak=maxi(peak,draw.multimesh.visible_instance_count)
			if notes.size()>=2 and taken<3 and road.age-hit>.045+.032*taken:
				capture("walk"+str(direction)+"-"+str(taken))
				taken+=1
		Input.action_release("move_forward")
		await create_timer(1.05).timeout
		print("NOTES ",direction," count ",notes.size()," peak ",peak," wet ",road.rain)
		verify(notes.size()>=4 and road.answers-start==notes.size(),"organ answers")
		if draw:
			verify((peak>0)==wet,"spray follows rain")
			verify(not draw.visible and draw.multimesh.visible_instance_count==0,"spray settles")
	# Frame the edge from outside the row. Stage a single resolved sole.
	stage(room,Vector3(7.18,.06,24.39),Vector3(7.18,.16,25.62))
	await create_timer(.64).timeout
	var prior=road.answers
	demo.orchestra.tread.step(road.to_global(Vector3(7.18,.1,25.62)),&"impulse",1.,Vector3.ZERO,1.,&"floor")
	for i in 5:
		await create_timer(.081).timeout
		await shot("profile"+str(i))
	await create_timer(.9).timeout
	verify(road.answers==prior+1,"isolated note")
	if draw:verify(not draw.visible,"no stale spray")
	await shot("rest")
	if draw:
		var then=Time.get_ticks_usec()
		for i in 10000:road._water_tick()
		print("Idle microseconds per direct tick ",(Time.get_ticks_usec()-then)/10000.)
		verify(draw.multimesh.instance_count==21 and draw.multimesh.visible_instance_count==0 and road.sprays.is_empty(),"fixed capacity, no idle particles")
	if wet and draw:
		var cover=StaticBody3D.new()
		road.add_child(cover)
		var box=BoxShape3D.new()
		box.size=Vector3(1.2,.2,1.2)
		var shape=CollisionShape3D.new()
		shape.shape=box
		cover.add_child(shape)
		cover.position=Vector3(7.18,3.8,25.62)
		await physics_frame
		await physics_frame
		var sole=road.to_global(Vector3(7.18,.1,25.62))
		var t=demo.orchestra.tread
		verify(t._sheltered(body,sole),"fixture covers key")
		var previous=road.struck_at
		t.step(sole,&"impulse",1.,Vector3.ZERO,1.,&"floor")
		await create_timer(.115).timeout
		verify(road.struck_at>previous and not draw.visible and road.sprays.is_empty(),"covered key plays dry")
		cover.queue_free()
		await physics_frame
		await physics_frame
		verify(not t._sheltered(body,sole),"fixture removed")
		for i in 6:t.step(sole,&"impulse",1.,Vector3.ZERO,1.,&"floor")
		await create_timer(.105).timeout
		verify(road.sprays.size()==3 and draw.visible and draw.multimesh.visible_instance_count==21,"bounded at six rapid strikes")
		await key(KEY_ESCAPE)
		verify(paused and demo.pause_card.visible,"street pause menu")
		var clock=road.age
		await create_timer(.28).timeout
		verify(paused and road.age==clock,"paused water freezes")
		if paused:demo.pause_card.dismiss()
		await create_timer(.55).timeout
		verify(not draw.visible and not paused,"resume drains")
		t.step(sole,&"impulse",1.,Vector3.ZERO,1.,&"floor")
		await create_timer(.09).timeout
		verify(draw.visible,"next wet step")
		road.hide()
		verify(not draw.visible and road.sprays.is_empty(),"hiding street clears water")
		road.show()
		await create_timer(.08).timeout
		verify(not draw.visible,"no spray on return")
	quit(failures)

func capture(label):
	root.get_texture().get_image().save_jpg(folder+"/"+label+".jpg",.91)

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
