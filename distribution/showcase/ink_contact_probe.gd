extends SceneTree
## Run on the QA desktop against a portable pack with ORISON_SHOWCASE_QA set.
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	var music=demo.orchestra
	if music==null:quit(5);return
	await create_timer(.85).timeout
	for stop in demo._stops.size():
		if demo._stops[stop].title=="Rain":
			demo._visit_stop(stop,true)
			break
	await create_timer(4.5).timeout
	verify(music.road!=null and music.deck.rain,"weather input")
	shot("weather")
	var deck=music.deck
	var body=demo.player
	var cups=deck.lead
	stage(cups,Vector3(1.705,.04,2.1),Vector3(1.705,.54,0))
	await create_timer(.45).timeout
	shot("A0")
	await move("move_forward",.36)
	aim(cups,Vector3(1.705,.54,0))
	await create_timer(.91).timeout
	shot("A1")
	verify(deck.cover>.9,"umbrella shelters cup")
	print("CROSS A ",cups.to_local(body.global_position),deck.get("cover"))
	await move("move_right",.48)
	await create_timer(.24).timeout
	shot("A-splash")
	await create_timer(.29).timeout
	shot("A2")
	verify(deck.cover<.05 and deck.release_at>0.,"sidestep restores flow")
	demo._finish_roof(false)
	await create_timer(5.).timeout
	var road=music.road
	stage(road,Vector3(10.39,.07,25.60),Vector3(10.39,1.3,27.2))
	await create_timer(.48).timeout
	shot("B0")
	body.camera.rotation.x=-.59
	await move("move_right",.32)
	shot("B-flight")
	await create_timer(.11).timeout
	shot("B-contact")
	aim(road,Vector3(8.85,1.26,27.2))
	await create_timer(.35).timeout
	shot("B1")
	await create_timer(.18).timeout
	var first=road.answers
	verify(first>0,"organ answers stride")
	await create_timer(1.65).timeout
	await move("move_back",.38)
	await move("move_forward",.41)
	await create_timer(.4).timeout
	shot("B2")
	await create_timer(.21).timeout
	verify(road.answers>first,"crossing back starts another answer")
	print("CROSS B ",road.to_local(body.global_position),road.struck,road.get("answers"))
	demo.player.global_position=demo.street_scene.bar.to_global(demo.street_scene.gateway+Vector3(0,.19,-.41))
	demo.street_scene._enter()
	if not await until(func():return is_instance_valid(music.hall),90):quit(4);return
	await create_timer(1.).timeout
	print("TOWN hall ",music.room,music.player.playing)
	shot("entry")
	verify(music.room==3 and music.player.playing and not demo.street_scene.hud.visible,"arcade")
	var hall=music.hall
	stage(hall,Vector3(13.41,.04,45.67),Vector3(11.86,.64,46.34))
	await create_timer(.42).timeout
	shot("C0")
	await create_timer(2.7).timeout
	shot("C1")
	verify(hall.chair_out<.5,"chair waits for contact")
	verify(hall.offered(),"chair in reach")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	Input.parse_input_event(click)
	await process_frame
	click=click.duplicate()
	click.pressed=false
	Input.parse_input_event(click)
	await create_timer(.39).timeout
	shot("C2")
	verify(hall.pull>.4 and hall.counter.mode<0,"glove pulls chair without opening game")
	print("CROSS C ",hall.to_local(body.global_position),hall.get("pull"),hall.counter.mode)
	await move("move_back",.38)
	await create_timer(.27).timeout
	shot("C3")
	verify(hall.chair_out>.8,"invitation lasts while backing away")
	# The invitation holds for 3.25 s, then the seat closes over several frames.
	var folded=await until(func():return hall.pull==0. and hall.chair_out<=.35,4.5)
	await RenderingServer.frame_post_draw
	shot("C4")
	verify(folded,"chair returns to rest")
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

func move(action,seconds):
	Input.action_press(action)
	await create_timer(seconds).timeout
	Input.action_release(action)
	await physics_frame

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
