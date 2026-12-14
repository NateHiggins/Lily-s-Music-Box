extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run with a fresh profile. Walk the pavement keyboard in both directions and interrupt a phrase with zoom.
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
	for direction in [1,-1]:
		var start=road.answers
		var hit=road.struck_at
		var notes=[]
		var called=false
		var replied=false
		var bent=[false,false]
		var stop=Time.get_ticks_msec()+9000
		var to=13.98 if direction==1 else 5.23
		aim(room,Vector3(to,.12,25.62))
		eye.rotation.x=-.49
		Input.action_press("move_forward")
		while (to-room.to_local(body.global_position).x)*direction>.18 and Time.get_ticks_msec()<stop:
			await RenderingServer.frame_post_draw
			if road.struck_at!=hit:
				notes.append(road.struck)
				hit=road.struck_at
			if g.gesture=="duet":
				for hand in 2:
					var note=road.struck if hand==0 else road.reply_key
					var elapsed=road.age-(hit if hand==0 else road.last_answer)
					if note<0 or elapsed>.12:continue
					var arm=g.arms[hand]
					var rig=arm.skeleton
					var digit=arm._fingers[(note%3)*2]
					var adjacent=arm._fingers[((note+1)%3)*2]
					var strike=rig.get_bone_pose_rotation(digit).angle_to(rig.get_bone_rest(digit).basis.get_rotation_quaternion())
					var rest=rig.get_bone_pose_rotation(adjacent).angle_to(rig.get_bone_rest(adjacent).basis.get_rotation_quaternion())
					if strike>rest+.23:bent[hand]=true
				if not called and road.age-hit<.21:
					called=true
					await shot("step"+str(direction))
				if not replied and road.reply_key>=0:
					replied=true
					await shot("answer"+str(direction))
		Input.action_release("move_forward")
		print("KEYS ",direction," notes ",notes," end ",room.to_local(body.global_position))
		verify(bent[0] and bent[1],"independent digit on call and reply "+str(direction))
		verify(notes.size()>=4 and called and replied,"walk and reply "+str(direction))
		verify(road.chase_dir==direction and road.age-road.chase_at<3.,"marquee follows "+str(direction))
		await create_timer(.98).timeout
		verify(road.answers-start==notes.size() and road.calls.is_empty(),"all notes answered "+str(direction))
		verify(g.gesture!="duet","return to rest "+str(direction))
	aim(room,Vector3(8.85,1.52,27.2))
	await create_timer(.3).timeout
	for pad_zoom in [false,true]:
		# Force one extra note at the boundary of the two gestures.
		road.strike(room.to_global(Vector3(5.68,.1,25.62)))
		await create_timer(.08).timeout
		verify(g.gesture=="duet","duet before lens")
		zoom(pad_zoom,true)
		await create_timer(.12).timeout
		verify(g.gesture=="inspect" and street.zoom,"inspection preempts the phrase")
		await create_timer(.46).timeout
		await shot("lens"+str(int(pad_zoom)))
		var anchor=g.camera.unproject_position(g.arms[1].palm_position())*root.get_visible_rect().size/Vector2(g.view.size)
		print("LENS ",g.gesture," drift ",anchor.distance_to(g.prop_anchor)," fov ",eye.fov)
		verify(g.gesture=="inspect" and g.prop_action=="inspect" and anchor.distance_to(g.prop_anchor)<2. and eye.fov<38.,"lens held "+str(pad_zoom))
		zoom(pad_zoom,false)
		await create_timer(.62).timeout
		verify(not street.zoom and g.prop_action=="" and eye.fov>66.,"lens released "+str(pad_zoom))
	var file=FileAccess.open(folder+"/street.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(checks,"  "))
	file.close()
	quit(failures)

func zoom(gamepad,down):
	if gamepad:
		var trigger=InputEventJoypadMotion.new()
		trigger.axis=JOY_AXIS_TRIGGER_RIGHT
		trigger.axis_value=1. if down else 0.
		Input.parse_input_event(trigger)
	else:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_RIGHT
		click.pressed=down
		Input.parse_input_event(click)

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
