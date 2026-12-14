extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Isolated QA player, staged approaches. Simulated pad and keyboard.
## Enter both challenges from Akane and inject their win flags only
## after returning. Verify her collision capsule never pins the glove.
var pad_mode := false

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
	pad_mode="window" in folder
	if pad_mode:
		await key(KEY_F11)
		await create_timer(.5).timeout
	verify((DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED)==pad_mode,"screen mode")
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(1.).timeout
	var guest=bar.guest
	var room=bar.room
	var post=bar.post
	var player=bar.player
	var games=post.games
	var mark=guest.position+Vector3.UP*1.43
	var approach=guest.position+Vector3(-.77,.04,1.24)
	stage(room,approach,mark)
	await create_timer(.44).timeout
	await shot("greet")
	verify(guest.in_sight,"Akane in sight")
	await key(KEY_E)
	await create_timer(.38).timeout
	verify(games.held and games.talking,"conversation")
	await shot("invitation")
	await key(KEY_3)
	verify(games.talking and not games.unlocked(),"third game locked")
	await key(KEY_1)
	await create_timer(.65).timeout
	verify(post.pool.is_open(),"choose pool")
	await shot("pool")
	await key(KEY_ESCAPE)
	await create_timer(.53).timeout
	verify(post._open_exhibit()==null and player.is_physics_processing(),"leave pool")
	stage(room,approach,mark)
	await create_timer(.63).timeout
	await pad(JOY_BUTTON_A)
	await create_timer(.36).timeout
	verify(games.held and games.talking,"controller talk")
	if games.selected!=1:await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await create_timer(.64).timeout
	verify(post.darts.is_open(),"choose darts")
	await shot("darts")
	await pad(JOY_BUTTON_B)
	await create_timer(.48).timeout
	verify(post._open_exhibit()==null and player.is_physics_processing(),"leave darts")
	games.record_win("darts")
	games.record_win("pool")
	stage(room,approach,mark)
	await create_timer(.45).timeout
	await pad(JOY_BUTTON_A)
	await create_timer(.38).timeout
	await shot("winner")
	verify(games.selected==2 and games.unlocked(),"qualified invitation")
	await pad(JOY_BUTTON_A)
	await create_timer(.3).timeout
	Input.action_press("look_up")
	await create_timer(.22).timeout
	Input.action_release("look_up")
	var event=InputEventJoypadButton.new()
	event.button_index=JOY_BUTTON_A
	event.pressed=true
	Input.parse_input_event(event)
	await create_timer(.22).timeout
	verify(games.carried and games.choice==0,"pad penny pinch")
	await shot("pinch")
	Input.action_press("look_left")
	await create_timer(.18).timeout
	Input.action_release("look_left")
	await shot("travel")
	var choice=games.choice
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	await create_timer(.1).timeout
	verify(choice!=0 and games.board.has(choice) and not games.carried,"pad drop")
	await shot("drop")
	await create_timer(1.15).timeout
	await shot("answer")
	await pad(JOY_BUTTON_B)
	await create_timer(.42).timeout
	verify(not games.held and player.is_physics_processing() and player.camera.current,"floor control")
	stage(room,guest.position+Vector3(0,.03,.72),mark)
	await create_timer(1.45).timeout
	player.global_rotation.y+=.394
	await create_timer(.56).timeout
	await shot("side")
	print("GLOVE ",demo.gloves.gesture," PIN ",demo.gloves.pin," SIGHT ",guest.in_sight)
	var eye=player.camera
	var ray=eye.project_ray_normal(eye.get_viewport().get_visible_rect().size*Vector2(.64,.61))
	var hit=room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position+ray*.92,1,[player.get_rid()]))
	verify(hit.get("collider")==guest,"same brace ray hits Akane")
	verify(demo.gloves.gesture!="brace" and not demo.gloves.pin.is_finite(),"no brace on Akane")
	var found=false
	for at in [Vector3(-11.14,-2.75,33.56),Vector3(3.33,-2.75,35.92),Vector3(-11.16,-2.75,30.5),Vector3(3.33,-2.75,34.47),Vector3(-11.19,-2.75,36.38)]:
		stage(room,at,at+Vector3(signf(at.x),1.48,0.))
		await create_timer(.64).timeout
		ray=eye.project_ray_normal(eye.get_viewport().get_visible_rect().size*Vector2(.64,.61))
		hit=room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position+ray*.92,1,[player.get_rid()]))
		print("SURFACE ",room.to_local(player.global_position)," ",hit.collider.name if hit else "empty"," ",demo.gloves.gesture)
		if demo.gloves.gesture!="brace":continue
		var pin=demo.gloves.pin
		print("WALL ",at," surface ",room.to_local(pin))
		await shot("wall")
		player.global_rotation.y+=.09
		await create_timer(.26).timeout
		await shot("turn")
		verify(demo.gloves.pin.distance_to(pin)<.001,"world point held on turn")
		found=true
		break
	verify(found,"wall still reachable")
	stage(room,Vector3(1.92,-2.7,32.1),Vector3(-2.,-1.4,35.9))
	await create_timer(.56).timeout
	await shot("free")
	verify(not demo.gloves.pin.is_finite() and demo.gloves.gesture!="brace","wall released")
	var output=FileAccess.open(folder+"/opponent.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(checks,"  "))
	output.close()
	quit(failures)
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
